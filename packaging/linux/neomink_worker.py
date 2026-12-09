from contextlib import contextmanager
from pathlib import Path
import os
import resource
import signal
import stat
import subprocess
import sys
from time import monotonic, sleep
from typing import NamedTuple

MIB = 1024 * 1024
MIN_MEMORY_MIB = 128
MAX_MEMORY_MIB = 16384
MAX_TIMEOUT_SECONDS = 86400
POLL_INTERVAL = 0.1
STOP_GRACE = 0.5


class WorkerLimits(NamedTuple):
    timeout: int = 0
    memory_mib: int = 0


@contextmanager
def stop_signals():
    requested = []
    signals = (signal.SIGINT, signal.SIGTERM)
    previous = {number: signal.getsignal(number) for number in signals}

    def request_stop(number, _frame):
        if not requested:
            requested.append(number)

    try:
        for number in signals:
            signal.signal(number, request_stop)
        yield requested
    finally:
        for number, handler in previous.items():
            signal.signal(number, handler)


def send_group(pid, number):
    try:
        os.killpg(pid, number)
        return True
    except ProcessLookupError:
        return False


def stop_worker(process, first_signal):
    # Keep the leader unreaped through the grace period so its group ID
    # cannot be recycled before the final kill.
    if send_group(process.pid, first_signal):
        sleep(STOP_GRACE)
        send_group(process.pid, signal.SIGKILL)
    process.wait()


def supervise(command, limits, stderr=None, stdin=None, stdout=None):
    if limits.memory_mib:
        helper = Path(__file__).resolve()
        command = [sys.executable, str(helper), str(limits.memory_mib), *map(str, command)]
    with stop_signals() as requested:
        started = monotonic()
        try:
            process = subprocess.Popen(command, stderr=stderr, stdin=stdin, stdout=stdout,
                                       start_new_session=True)
        except OSError as error:
            return 6, f"Could not start the project worker: {error}"

        try:
            while True:
                if requested:
                    stop_worker(process, requested[0])
                    return 128 + requested[0], None
                elapsed = monotonic() - started
                if limits.timeout and elapsed >= limits.timeout:
                    stop_worker(process, signal.SIGTERM)
                    return 124, f"Project exceeded the {limits.timeout}s runtime limit."
                wait = min(POLL_INTERVAL, limits.timeout - elapsed) if limits.timeout else POLL_INTERVAL
                try:
                    status = process.wait(timeout=wait)
                except subprocess.TimeoutExpired:
                    continue
                return (128 - status if status < 0 else status), None
        except BaseException:
            stop_worker(process, signal.SIGTERM)
            raise


def headless_command(bwrap, engine_dir, project, engine_args=("--run-worker", "--trusted", "/project")):
    return sandbox_command(bwrap, engine_dir, project, engine_args=engine_args)


def sandbox_command(bwrap, engine_dir, project, *, display_socket=None,
                    engine_args=("--run-worker", "--trusted", "/project")):
    command = [
        str(bwrap), "--unshare-all", "--unshare-user", "--disable-userns",
        "--die-with-parent", "--clearenv", "--cap-drop", "ALL",
        "--ro-bind", "/usr", "/usr",
    ]
    for name in ("/bin", "/sbin", "/lib", "/lib64"):
        path = Path(name)
        if path.is_symlink():
            command += ["--symlink", os.readlink(path), name]
        elif path.is_dir():
            command += ["--ro-bind", name, name]

    command += [
        "--dir", "/etc",
        "--ro-bind-try", "/etc/fonts", "/etc/fonts",
        "--ro-bind-try", "/etc/ld.so.cache", "/etc/ld.so.cache",
        "--proc", "/proc", "--dev", "/dev",
        "--size", str(64 * MIB), "--tmpfs", "/tmp",
        "--dir", "/tmp/home", "--dir", "/tmp/data",
        "--dir", "/tmp/config", "--dir", "/tmp/cache",
        "--ro-bind", str(engine_dir), "/runtime",
        "--ro-bind", str(project), "/project",
        "--chdir", "/project",
        "--setenv", "HOME", "/tmp/home",
        "--setenv", "XDG_DATA_HOME", "/tmp/data",
        "--setenv", "XDG_CONFIG_HOME", "/tmp/config",
        "--setenv", "XDG_CACHE_HOME", "/tmp/cache",
        "--setenv", "PATH", "/usr/bin:/bin",
        "--setenv", "LANG", "C.UTF-8",
        "--setenv", "LD_LIBRARY_PATH", "/runtime/lib",
        "--setenv", "SDL_AUDIO_DRIVER", "dummy",
    ]
    if display_socket is None:
        command += ["--setenv", "SDL_VIDEODRIVER", "dummy",
                    "--setenv", "SDL_RENDER_DRIVER", "software"]
    else:
        command += [
            "--perms", "0700", "--dir", "/tmp/wayland",
            "--ro-bind", str(display_socket), "/tmp/wayland/neomink",
            "--tmpfs", "/dev/shm",
            "--setenv", "XDG_RUNTIME_DIR", "/tmp/wayland",
            "--setenv", "WAYLAND_DISPLAY", "neomink",
            "--setenv", "SDL_VIDEODRIVER", "wayland",
            "--setenv", "SDL_RENDER_DRIVER", "opengles2",
            "--setenv", "LIBGL_ALWAYS_SOFTWARE", "1",
            "--setenv", "LP_NUM_THREADS", "2",
        ]
    return command + ["--remount-ro", "/", "--", "/runtime/neomink", *engine_args]


class DisplayUnavailable(Exception):
    pass


@contextmanager
def nested_wayland(weston, directory):
    if "WAYLAND_SOCKET" in os.environ:
        raise DisplayUnavailable("A named host Wayland socket is required.")
    host = Path(os.environ.get("WAYLAND_DISPLAY") or "wayland-0")
    if not host.is_absolute():
        runtime = os.environ.get("XDG_RUNTIME_DIR")
        if not runtime or not Path(runtime).is_absolute():
            raise DisplayUnavailable("Windowed smoke tests require a Wayland session.")
        host = Path(runtime) / host
    try:
        valid = stat.S_ISSOCK(host.stat().st_mode)
    except OSError:
        valid = False
    if not valid:
        raise DisplayUnavailable("Windowed smoke tests could not find the host Wayland socket.")

    directory.mkdir(mode=0o700)
    socket = directory / "neomink"
    log = directory / "weston.log"
    env = os.environ | {"XDG_RUNTIME_DIR": str(directory), "WAYLAND_DISPLAY": str(host)}
    command = [weston, "--backend=wayland-backend.so", "--renderer=pixman",
               "--shell=kiosk-shell.so", "--no-config", "--socket=neomink", f"--log={log}"]
    try:
        process = subprocess.Popen(command, env=env, stdin=subprocess.DEVNULL,
                                   stdout=subprocess.DEVNULL, start_new_session=True)
    except OSError as error:
        raise DisplayUnavailable(f"Could not start Weston: {error}") from error

    try:
        deadline = monotonic() + 5
        while monotonic() < deadline and process.poll() is None:
            if socket.is_socket():
                break
            sleep(0.05)
        else:
            detail = ""
            if log.is_file():
                with log.open("rb") as stream:
                    stream.seek(max(0, log.stat().st_size - 4096))
                    detail = stream.read(4096).decode("utf-8", "replace").strip()
            raise DisplayUnavailable("The nested Wayland compositor did not start." +
                                     ("\n" + detail if detail else ""))
        yield socket
    finally:
        if process.poll() is None:
            stop_worker(process, signal.SIGTERM)


def exec_limited(args):
    if len(args) < 2:
        raise ValueError("Missing worker limit or entry point.")
    memory = int(args[0])
    if not MIN_MEMORY_MIB <= memory <= MAX_MEMORY_MIB:
        raise ValueError("Invalid worker memory limit.")
    effective = memory * MIB
    for inherited in resource.getrlimit(resource.RLIMIT_AS):
        if inherited != resource.RLIM_INFINITY:
            effective = min(effective, inherited)
    resource.setrlimit(resource.RLIMIT_AS, (effective, effective))
    os.execv(args[1], args[1:])


if __name__ == "__main__":
    try:
        exec_limited(sys.argv[1:])
    except (OSError, ValueError) as error:
        print(f"NF06 Could not apply the worker memory limit: {error}", file=sys.stderr)
        raise SystemExit(6) from None
