#define _GNU_SOURCE
#include <errno.h>
#include <fcntl.h>
#include <signal.h>
#include <sys/resource.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static volatile sig_atomic_t stop_signal;

static void request_stop(int number)
{
    if (stop_signal == 0) stop_signal = number;
}

static int apply_memory_limit(int mib)
{
    if (mib == 0) return 0;
    struct rlimit limits;
    if (getrlimit(RLIMIT_AS, &limits) != 0) return -1;
    rlim_t requested = (rlim_t)mib * 1024 * 1024;
    if (limits.rlim_cur < requested) requested = limits.rlim_cur;
    if (limits.rlim_max < requested) requested = limits.rlim_max;
    struct rlimit limited = {requested, requested};
    return setrlimit(RLIMIT_AS, &limited);
}

static void start_child(char *const args[], int memory, int report_fd,
                        const sigset_t *mask)
{
    struct sigaction standard = {.sa_handler = SIG_DFL};
    sigemptyset(&standard.sa_mask);
    if (setsid() >= 0 && apply_memory_limit(memory) == 0 &&
        sigaction(SIGINT, &standard, NULL) == 0 &&
        sigaction(SIGTERM, &standard, NULL) == 0 &&
        sigprocmask(SIG_SETMASK, mask, NULL) == 0)
        execv(args[0], args);

    int error = errno;
    (void)write(report_fd, &error, sizeof(error));
    _exit(6);
}

static long long monotonic_ms(void)
{
    struct timespec now;
    if (clock_gettime(CLOCK_MONOTONIC, &now) != 0) return -1;
    return (long long)now.tv_sec * 1000 + now.tv_nsec / 1000000;
}

static void pause_ms(int ms)
{
    struct timespec interval = {0, ms * 1000000L};
    while (nanosleep(&interval, &interval) != 0 && errno == EINTR) {}
}

static void stop_group(pid_t leader, int number)
{
    /* Keep the leader unreaped so the group ID remains reserved. */
    if (kill(-leader, number) == 0) {
        pause_ms(500);
        (void)kill(-leader, SIGKILL);
    }
}

static int reap(pid_t child, int *error)
{
    int status;
    while (waitpid(child, &status, 0) < 0) {
        if (errno == EINTR) continue;
        *error = errno;
        return 6;
    }
    if (WIFEXITED(status)) return WEXITSTATUS(status);
    if (WIFSIGNALED(status)) return 128 + WTERMSIG(status);
    *error = ECHILD;
    return 6;
}

static int observe(pid_t child, long long deadline, int *error)
{
    for (;;) {
        const int signal = stop_signal;
        if (signal != 0) {
            stop_group(child, signal);
            (void)reap(child, error);
            return 128 + signal;
        }

        /* WNOWAIT lets the parent clean up the group before releasing its ID. */
        siginfo_t info = {0};
        if (waitid(P_PID, (id_t)child, &info, WEXITED | WNOHANG | WNOWAIT) != 0) {
            if (errno == EINTR) continue;
            *error = errno;
            if (errno != ECHILD) {
                stop_group(child, SIGTERM);
                (void)reap(child, error);
            }
            return 6;
        }
        if (info.si_pid != 0) {
            (void)kill(-child, SIGKILL);
            return reap(child, error);
        }
        if (deadline >= 0) {
            const long long now = monotonic_ms();
            if (now < 0) {
                *error = errno;
                stop_group(child, SIGTERM);
                (void)reap(child, error);
                return 6;
            }
            if (now >= deadline) {
                stop_group(child, SIGTERM);
                (void)reap(child, error);
                return 124;
            }
        }
        pause_ms(25);
    }
}

int neomink_supervise(char *const args[], int timeout, int memory, int *error)
{
    int status = 6;
    *error = 0;
    long long start = timeout ? monotonic_ms() : 0;
    if (start < 0) { *error = errno; return status; }
    const long long deadline = timeout ? start + (long long)timeout * 1000 : -1;

    sigset_t blocked, previous_mask;
    sigemptyset(&blocked);
    sigaddset(&blocked, SIGINT);
    sigaddset(&blocked, SIGTERM);
    if (sigprocmask(SIG_BLOCK, &blocked, &previous_mask) != 0) {
        *error = errno;
        return status;
    }
    sigset_t active_mask = previous_mask;
    sigdelset(&active_mask, SIGINT);
    sigdelset(&active_mask, SIGTERM);
    stop_signal = 0;
    struct sigaction handler = {.sa_handler = request_stop};
    handler.sa_mask = blocked;
    struct sigaction old_int, old_term;
    if (sigaction(SIGINT, &handler, &old_int) != 0) {
        *error = errno;
        goto restore_mask;
    }
    if (sigaction(SIGTERM, &handler, &old_term) != 0) {
        *error = errno;
        goto restore_int;
    }

    int channel[2];
    if (pipe2(channel, O_CLOEXEC) != 0) {
        *error = errno;
        goto restore_signals;
    }
    pid_t child = fork();
    if (child < 0) {
        *error = errno;
        close(channel[0]);
        close(channel[1]);
        goto restore_signals;
    }
    if (child == 0) {
        close(channel[0]);
        start_child(args, memory, channel[1], &active_mask);
    }

    close(channel[1]);
    /* The pipe closes only after exec or an explicit startup failure. */
    int child_error = 0;
    ssize_t size;
    do {
        size = read(channel[0], &child_error, sizeof(child_error));
    } while (size < 0 && errno == EINTR);
    int read_error = errno;
    close(channel[0]);
    (void)sigprocmask(SIG_SETMASK, &active_mask, NULL);

    if (size == 0) {
        status = observe(child, deadline, error);
    } else {
        *error = size == sizeof(child_error) ? child_error : (size < 0 ? read_error : EIO);
        (void)kill(child, SIGKILL);
        int ignored = 0;
        (void)reap(child, &ignored);
        if (stop_signal != 0) {
            status = 128 + stop_signal;
            *error = 0;
        }
    }

restore_signals:
    (void)sigprocmask(SIG_BLOCK, &blocked, NULL);
    (void)sigaction(SIGTERM, &old_term, NULL);
restore_int:
    (void)sigaction(SIGINT, &old_int, NULL);
restore_mask:
    (void)sigprocmask(SIG_SETMASK, &previous_mask, NULL);
    return status;
}
