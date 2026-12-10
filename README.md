# NeoMink

NeoMink is a Nim development environment for Linux desktop applications and 2D games. **NeoMink 1.1.4** includes the responsive Minkify editor, a 2× smooth graphics pipeline, an integrated Mink terminal, portable ZIP export, and 45 offline examples. The Ubuntu 24.04 amd64 bundle includes the Mink runtime, Nim, SDL3, private codecs and a fallback font.

[Download NeoMink](https://cuelorubik.github.io/NeoMink/download/) · [Documentation](https://cuelorubik.github.io/NeoMink/docs/) · [Version history](https://cuelorubik.github.io/NeoMink/history/)

Open **NeoMink** from the application menu and choose **New** or open a folder containing `main.nim`. Save with Ctrl+S, start a trusted run with Ctrl+Enter, and stop it with Shift+Esc. Press F1 for offline help.


## Priority engineering specification: standalone NeoMink and manifest-free projects

**Status: staged implementation.** Alpha 3 implements direct `main.nim` resolution and a manifest-free default template. See its release notes for the scope. This plan supersedes the ordering of future feature work in the roadmap where they conflict. Keep the existing Alpha 2 commands and compatibility until their replacements pass acceptance tests. 

### 1. Product goal and supported baseline

Install NeoMink once, then create, open, validate, run, package and export projects entirely offline. A recipient of a standalone exported application must not need NeoMink installed. No separate Nim, C compiler, Python, Zenity, developer packages, package manager operation, privileged setup or network download may be required for the ordinary installed workflow. Build-time dependencies on the CI/developer machine are distinct from end-user dependencies.

First certify Ubuntu 24.04 amd64, then explicitly test additional Linux distributions and architectures before claiming support. The OS kernel, compatible ELF loader/glibc ABI, graphics drivers, desktop compositor/display server and OS audio/input services remain platform requirements. Do not bundle GPU drivers or glibc indiscriminately. Document the actual minimum ABI and supported environments; do not claim universal Linux compatibility.

### 2. Project model: main.nim is sufficient

The canonical minimal project is a directory containing only:

~~~nim
# main.nim
import mink

proc draw*() =
  mink.clear(25, 25, 35, 255)
  mink.drawText("Hello, NeoMink!", 20.0, 20.0, 2, 255, 255, 255, 255)
~~~

No JSON, Nimble file, build script or generated configuration is required. Alpha 2 already has a partial implementation: src/neomink/project/config.nim returns defaults if no manifest exists; packaging/linux/neomink_package.py also permits a root main.nim without a manifest. Audit all remaining entry points rather than assuming the requirement exists everywhere.

Proposed defaults: title from the normalized project folder or package basename (fallback NeoMink), 800 × 450 window, game/general mode, non-resizable window, no persistent state unless explicitly enabled. A bare .nim file named main.nim may be opened directly and its parent is the project root. Other .nim files are modules, not automatically entry points. Use deterministic root resolution; no recursive guessing and no dependence on the caller's working directory.

### 3. Optional configuration in Nim, not mandatory metadata

Alpha 4 supports a declarative `configure` callback that runs once before window creation and before `load`:

~~~nim
import mink

proc configure*() =
  mink.setTitle("My application")
  mink.setWindowSize(1000, 700)
  mink.setResizable(true)
  mink.setApplicationId("my-app")
  mink.setPersistentState(true)

proc draw*() =
  mink.clear(24, 24, 30, 255)
~~~

These functions are available from Alpha 4. Define their signatures, phase restrictions and error behavior in the API reference. The configuration phase must not expose graphics, audio, file dialogs, clipboard or other host side effects. Evaluate guest code only after trust confirmation, in the same supervised worker that will execute it. Refactor session initialization so configuration precedes window/audio creation without evaluating the script twice. Treat top-level Nim code as executable guest code; never run it in the launcher or during static package inspection.

Resolution order: defaults, optional existing legacy manifest, then explicit configure values. Validate the final title, dimensions and identifiers with existing bounds and consistent errors. Preserve existing application IDs and game state namespaces exactly. New persistent projects must supply a stable explicit ID; do not derive state identity from a temporary extraction path or silently share state between unrelated projects. When migrating legacy projects, preserve old IDs and provide a documented migration example. Existing neomink.json and neoferret.json remain supported; malformed present manifests must fail clearly, not silently fall back. New templates must not generate a mandatory manifest.

Static check, info, verify and pack must not evaluate guest code. They can report legacy metadata or defaults and label configure-derived metadata as runtime-only. Syntax validation that evaluates Nim compile-time code must be separately labeled and run only with explicit trust in a worker. Package and launcher labels may use safe filenames or optional passive metadata. Never execute code just to discover a title or icon.

### 4. One consistent project pipeline

Unify folder, main.nim, .mink, desktop file association, drag-and-drop, recent projects, CLI, templates and VS Code around a shared resolver and validation contract. Refactor src/neomink/project/config.nim, src/neomink/runtime/script.nim, src/neomink/runtime/session.nim, src/neomink.nim, packaging/linux/neomink, neomink_package.py, the portable archive modules, launcher and editor integration together.

Keep the NEOMINK1 package header and existing ZIP compatibility unless a demonstrated requirement warrants a versioned format change. Root main.nim remains sufficient; do not inject a JSON file during packing. Preserve path, size, file count, CRC, symlink, traversal, duplicate and collision protections. Package extraction uses a private temporary directory and cleans up on error. Existing packages must continue to run and verify.

Expected commands (new behavior where applicable):

~~~sh
mink new MyProject
mink check MyProject
mink run --trusted MyProject
mink run --trusted MyProject/main.nim
mink pack MyProject -o MyProject.mink
mink verify MyProject.mink
mink run --trusted MyProject.mink
mink export MyProject.mink -o MyProject-Linux.zip
mink build MyProject -o MyProject-Linux
mink build MyProject --id my-project --deb --version 1.0.0 -o MyProject.deb
~~~

Build outputs include a directory, a portable ZIP or a Debian package for Ubuntu 24.04 amd64. Check and verification stay passive. Opening a project in the desktop launcher asks for confirmation.

### 5. Self-contained runtime distribution

Inventory direct and transitive ELF dependencies for every shipped executable and library in CI. Bundle compatible versions of SDL3, libpng, TurboJPEG, mpg123, libwebp, libvorbis/libogg, libFLAC, librsvg, Cairo, Pango and their necessary non-platform dependencies. Audit fontconfig, FreeType, HarfBuzz, GLib, image codecs, compression libraries and data files as required by the actual build. Include a redistributable fallback font and correct font/config/resource lookup. Use static linking where appropriate and private shared libraries elsewhere; choose based on license, ABI, size, security updates and build reliability. Do not copy arbitrary host libraries blindly.

Use relative loader paths such as $ORIGIN/lib where appropriate; each shared object must resolve its own dependencies. Do not globally modify LD_LIBRARY_PATH or system library paths. Ensure any subprocess inherits only the necessary private runtime environment, and does not accidentally use bundled libraries for unrelated system programs. Test relocation, spaces, Unicode paths and offline startup.

Extend scripts/build.sh and scripts/bundle-linux.sh to construct a reproducible dependency closure, preserve SONAME links, include runtime data and licenses, and fail on missing/unapproved dependencies. Produce a versioned dependency inventory/SBOM, hashes, source/build provenance, copyright notices and required redistribution materials. Track security updates. Keep SDK and Nim VM modules bundled and version-matched; no external compiler is needed for interpreted execution.

### 6. Remove Python and Zenity as host requirements

Preferred direction: native Nim executables/modules for launcher/CLI orchestration, installer, dispatcher, package verification/extraction, export and worker supervision. Existing Python implementations are behavioral references. Migrate incrementally with parity tests rather than deleting working code prematurely. A privately bundled, pinned Python runtime is an acceptable transitional solution if fully offline, licensed and not resolved from PATH; final choice should be justified by maintainability and size.

Replace Zenity with a native desktop portal integration when available and an internal file picker fallback. Support open folder, open package, open text, save text, cancellation, keyboard accessibility, Unicode, paths with spaces and overwrite confirmation. Optional desktop integration utilities must not block installation or startup. Installer should operate without sudo for per-user installation; preserve version selection, rollback, state and desktop associations.

### 7. Standalone application builder

Distinguish three operations: run interprets Nim through the embedded VM; pack creates a project package; build produces a distributable application. First implement build as a self-contained runtime plus project bundle, not as a claim of native machine-code compilation. Reuse the existing portable export verifier and extraction logic. A built app launches directly into its project, has an application name/icon, uses stable state identity and does not require a separately installed NeoMink. Support directory and portable archive output, deterministic packaging, checksum verification and no accidental overwrite.

Then add an internally generated Debian package (architecture, version, dependencies limited to documented platform baseline, desktop entry, icon, correct permissions, install/uninstall without deleting user state). Generation must not require dpkg-deb on the developer's target computer; either ship a suitable private tool or use a tested native archive writer. Package installation itself may use the OS package manager.

Optional later milestone: true native compilation. This needs a bundled pinned Nim compiler, compatible C compiler/linker/sysroot and a native implementation of the mink API (the current guest stubs are VM bindings, not a native backend). Define supported language subset, target ABI, caching, diagnostics, licensing and parity tests. Do not advertise native compilation before it works. Do not make this a blocker for the standalone runtime or portable application builder.

### 8. Isolation, trust and reliability

Keep the existing trusted-project model and explicit isolated mode. Private dependencies do not themselves constitute a sandbox. Preserve worker limits, cancellation, cleanup, error propagation and isolation failure behavior. If Bubblewrap/Weston are needed for optional isolation, either bundle supported components with verified host prerequisites or report the mode unavailable; never silently downgrade an isolated request to an unrestricted run. Kernel namespace policy and display facilities remain host-dependent. Do not promise untrusted-code execution until independently validated. Never perform automatic package downloads or run project-supplied build hooks during passive inspection.

### 9. Implementation order and release gates

1. Manifest-free contract: shared resolver, defaults, templates, editor, compatibility tests; configure lifecycle and stable identity.
2. Dependency closure: private multimedia libraries, runtime data, licenses, relocatable loader paths and audited platform baseline.
3. Host-tool independence: native or bundled private orchestration and file chooser fallback, installer/dispatcher parity.
4. Standalone application builder and Debian output; offline verification and state preservation.
5. Clean-system validation, documentation and formal release artifacts. Native compilation is a separate optional follow-up.

Do not assign version numbers to incomplete work or add unrelated demo-game features to fill releases. Each implementation release must have a coherent change, regression tests, release notes and a successful Linux CI result. Preserve prior version branches and artifacts; synchronize the active development branch deliberately rather than rewriting history.

### 10. Mandatory acceptance matrix

- On a fresh supported Linux VM without Nim, GCC/Clang, Python, Zenity or development packages installed, install NeoMink offline as an ordinary user. A CI build host with preinstalled dependencies is not sufficient evidence.
- Run the minimal one-file project by CLI, folder drop, file picker and package association. Create a new project and confirm no manifest is generated or required.
- Verify configure defaults, window settings, invalid values, callback ordering and error handling. Confirm passive inspection never executes top-level guest code or configure.
- Package, verify, extract and run manifest-free and legacy packages; retain existing IDs and saved state across upgrades, relocation and rollback.
- Exercise Unicode input, fonts, clipboard, dialogs, every advertised image/audio format, keyboard, mouse and virtual controllers. Verify X11 and Wayland; record physical device checks separately.
- Run an exported standalone app on a second clean VM with neither NeoMink nor development tools. Verify no network use, no PATH-based interpreter/compiler dependency, correct state and desktop launch. Test Debian package install/remove separately.
- Audit ELF dependency closure and runtime subprocesses, including optional services, malformed packages, permission failures and missing library diagnostics. Test a relocated install in a path containing spaces and Unicode.
- Preserve existing security and package-validation tests; check size limits, failed isolation, worker timeout and temporary directory cleanup. Record exact platform dependencies, artifact hashes and license inventory.
- CI must publish only artifacts that passed these checks. Report any skipped test explicitly. Do not mark the standalone milestone complete until the clean-host tests pass.

### Definition of done

A user can install NeoMink once, write only main.nim, open it directly, run it, create a .mink package and distribute a standalone application without installing additional development tools or manually satisfying multimedia dependencies on the supported OS. Legacy projects remain usable. Any unavoidable OS prerequisites and optional features are documented precisely. Update the programming guide, API reference, extension and release notes alongside the eventual implementation.


## Open a project

Open **NeoMink** from the application menu. Use **New project**, **Open package**, **Open folder**, or an entry in **Recent projects**. You can also drop a project folder or `.mink` package onto the window. Tab and Shift+Tab move focus, Enter opens the focused action, and Escape closes the launcher. Creating a project uses SDL. Opening a project supports a built-in path prompt when Zenity is unavailable.

For a project you trust:

```sh
mink --version
mink new --list-templates
mink new MyApp
mink check MyApp
mink run --trusted MyApp/main.nim
mink pack MyApp -o MyApp.mink
mink verify MyApp.mink
mink export MyApp.mink -o MyApp-Linux.zip
mink verify-export MyApp-Linux.zip
mink extract-export MyApp-Linux.zip -o MyApp-Portable
mink build MyApp --id my-app --name "My App" -o MyApp-Standalone
```

NeoMink is the application and `mink` is its terminal command. The installer keeps `neomink` as an alias for existing scripts. Use `~/.local/bin/mink` if the command is outside your PATH. With multiple versions installed, `mink rollback` selects a usable older version and `mink use --latest` returns to the newest usable version. **Note Desk** demonstrates editing, preview, clipboard shortcuts, and local persistence. Open the [source example](examples/note-desk/) or package it with the same commands.

## Build and install

Development requires Nim 2.2.4 with compiler sources, a C compiler, Fontconfig development headers, libpng 1.6, TurboJPEG, mpg123, libwebp, libvorbis, libFLAC and librsvg development files, and SDL3 3.2+ development files. Place them under `.deps/nim-2.2.4` and `.deps/sdl3`, or set `NEOMINK_NIM_ROOT` and `NEOMINK_SDL_ROOT`. Building can also use SDL3 from pkg-config. The Ubuntu bundler also requires the SDL3 shared library and license, plus `patchelf` and the runtime packages listed in `scripts/bundle-linux.sh`, with their distribution notices. These are packaging-host requirements.

```sh
./scripts/build.sh
./tests/home.sh
./tests/integration.sh
./tests/app.sh
./tests/bundle.sh
./scripts/bundle-linux.sh "$PWD/build/NeoMink"
./build/NeoMink/Install-NeoMink
```

The prebuilt bundle includes SDL3, the embedded Nim environment, libpng, TurboJPEG, WebP, Ogg Vorbis, MP3 and FLAC libraries with third-party notices. Bundling also needs the matching Ubuntu mpg123 source package under `.deps/mpg123-source` or `NEOMINK_MPG123_SOURCE_ROOT`. The Linux workflow downloads it by installed source version. The Linux per-user installer is native and runs offline without Python or sudo. The installed desktop launcher opens projects, accepts drops and maintains a recent-project list through the native entry point. The installed version dispatcher is a separate native executable. It handles version listing, activation and rollback, and routes the current runtime's trusted commands directly to the native entry point. The bundle provides DejaVu Sans as a fallback without registering it on the desktop. The runtime uses host Fontconfig, Cairo, Pango, zlib and librsvg. See the [Linux dependency policy](docs/linux-runtime-dependencies.md). The native launcher uses the desktop file portal when available and an internal path prompt otherwise. The candidate bundle also contains `NeoMink-Desktop`, a Python-free entry for starting the desktop screen and opening source projects. The same entry can create all starter projects without Python through its SDL template menu or `new` command. The same entry opens and verifies `.mink` and previous package extensions without Python. The native `pack` command creates deterministic `.mink` packages without Python. The same entry supports `info` and `check [--json]` for packages and project directories without running guest code. Trusted projects can run under the native worker supervisor with optional time and memory limits. The native `export` command writes portable ZIP archives and uses the host's `sha256sum` from GNU coreutils for the project digest. Exported apps start through `NeoMink-Desktop`. The native `verify-export` and `extract-export` commands check archive integrity and project metadata without executing the project. The native `doctor` command reports missing runtime files, codecs, fallback fonts and notices and can inspect a project without executing guest code. Isolated execution, `doctor --sandbox` and `smoke` still use the Python CLI. The native reader builds with zlib development headers (`zlib1g-dev` on Ubuntu) and uses system zlib at runtime. Optional isolated execution uses Bubblewrap. The installed menu entry and `.mink` file association use the existing application and package artwork.

To collect the automated Pre-Alpha results from an existing Linux build, run `./tests/pre-alpha.sh "$PWD/build/pre-alpha-results"` with Bubblewrap available. See the [Alpha readiness checklist](docs/alpha-readiness.md) for desktop and media checks.

## Documentation

- [1.0.0 release notes](docs/releases/1.0.0.md)
- [1.0.0-rc.1 release notes](docs/releases/1.0.0-rc.1.md)
- [1.0.0-beta.2 development notes](docs/releases/1.0.0-beta.2.md)
- [1.0.0-beta.1 development notes](docs/releases/1.0.0-beta.1.md)
- [0.1.0-alpha.26 development notes](docs/releases/0.1.0-alpha.26.md)
- [0.1.0-alpha.25 development notes](docs/releases/0.1.0-alpha.25.md)
- [0.1.0-alpha.24 development notes](docs/releases/0.1.0-alpha.24.md)
- [0.1.0-alpha.23 development notes](docs/releases/0.1.0-alpha.23.md)
- [0.1.0-alpha.22 development notes](docs/releases/0.1.0-alpha.22.md)
- [0.1.0-alpha.21 development notes](docs/releases/0.1.0-alpha.21.md)
- [0.1.0-alpha.20 development notes](docs/releases/0.1.0-alpha.20.md)
- [0.1.0-alpha.19 development notes](docs/releases/0.1.0-alpha.19.md)
- [0.1.0-alpha.18 development notes](docs/releases/0.1.0-alpha.18.md)
- [0.1.0-alpha.17 development notes](docs/releases/0.1.0-alpha.17.md)
- [0.1.0-alpha.16 development notes](docs/releases/0.1.0-alpha.16.md)
- [0.1.0-alpha.15 development notes](docs/releases/0.1.0-alpha.15.md)
- [0.1.0-alpha.14 development notes](docs/releases/0.1.0-alpha.14.md)
- [0.1.0-alpha.13 development notes](docs/releases/0.1.0-alpha.13.md)
- [Repository and release policy](docs/release-process.md)
- [0.1.0-alpha.12 development notes](docs/releases/0.1.0-alpha.12.md)
- [0.1.0-alpha.11 release notes](docs/releases/0.1.0-alpha.11.md)
- [0.1.0-alpha.10 release notes](docs/releases/0.1.0-alpha.10.md)
- [0.1.0-alpha.9 release notes](docs/releases/0.1.0-alpha.9.md)
- [0.1.0-alpha.8 release notes](docs/releases/0.1.0-alpha.8.md)
- [0.1.0-alpha.7 release notes](docs/releases/0.1.0-alpha.7.md)
- [Punto de continuación y trabajo pendiente](docs/continuacion.md)
- [0.1.0-alpha.6 release notes](docs/releases/0.1.0-alpha.6.md)
- [0.1.0-alpha.5 release notes](docs/releases/0.1.0-alpha.5.md)

- [Development report 0.0.18–0.0.30](docs/status.md)
- [0.1.0-alpha.4 release notes](docs/releases/0.1.0-alpha.4.md)
- [0.1.0-alpha.3 release notes](docs/releases/0.1.0-alpha.3.md)
- [0.1.0-alpha.2 release notes](docs/releases/0.1.0-alpha.2.md)
- [0.1.0-alpha.1 release notes](docs/releases/0.1.0-alpha.1.md)
- [0.0.64 release notes](docs/releases/0.0.64.md)
- [0.0.63 release notes](docs/releases/0.0.63.md)
- [0.0.62 release notes](docs/releases/0.0.62.md)
- [0.0.61 release notes](docs/releases/0.0.61.md)
- [0.0.60 release notes](docs/releases/0.0.60.md)
- [0.0.59 release notes](docs/releases/0.0.59.md)
- [0.0.58 release notes](docs/releases/0.0.58.md)
- [0.0.57 release notes](docs/releases/0.0.57.md)
- [0.0.56 release notes](docs/releases/0.0.56.md)
- [0.0.55 release notes](docs/releases/0.0.55.md)
- [0.0.54 release notes](docs/releases/0.0.54.md)
- [0.0.53 release notes](docs/releases/0.0.53.md)
- [0.0.52 release notes](docs/releases/0.0.52.md)
- [0.0.51 release notes](docs/releases/0.0.51.md)
- [0.0.50 release notes](docs/releases/0.0.50.md)
- [0.0.49 release notes](docs/releases/0.0.49.md)
- [0.0.48 release notes](docs/releases/0.0.48.md)
- [0.0.47 release notes](docs/releases/0.0.47.md)
- [0.0.46 release notes](docs/releases/0.0.46.md)
- [0.0.45 release notes](docs/releases/0.0.45.md)
- [0.0.44 release notes](docs/releases/0.0.44.md)
- [0.0.43 release notes](docs/releases/0.0.43.md)
- [0.0.42 release notes](docs/releases/0.0.42.md)
- [0.0.41 release notes](docs/releases/0.0.41.md)
- [0.0.40 release notes](docs/releases/0.0.40.md)
- [0.0.39 release notes](docs/releases/0.0.39.md)
- [0.0.38 release notes](docs/releases/0.0.38.md)
- [0.0.37 release notes](docs/releases/0.0.37.md)
- [0.0.36 release notes](docs/releases/0.0.36.md)
- [0.0.35 release notes](docs/releases/0.0.35.md)
- [0.0.34 release notes](docs/releases/0.0.34.md)
- [0.0.33 release notes](docs/releases/0.0.33.md)
- [0.0.32 release notes](docs/releases/0.0.32.md)
- [0.0.31 release notes](docs/releases/0.0.31.md)
- [0.0.30 release notes](docs/releases/0.0.30.md)
- [0.0.29 release notes](docs/releases/0.0.29.md)
- [0.0.28 release notes](docs/releases/0.0.28.md)
- [0.0.27 release notes](docs/releases/0.0.27.md)
- [0.0.26 release notes](docs/releases/0.0.26.md)
- [0.0.25 release notes](docs/releases/0.0.25.md)
- [0.0.24 release notes](docs/releases/0.0.24.md)

- [Programming guide](docs/programming-guide.md) and [API reference](docs/api-reference.md)
- [Development roadmap](docs/roadmap.md), including desktop services, native C integration and Android
- [Draft 0.1 profile](docs/neomink-0.1.0.md) and [VM implementation notes](docs/vm-feasibility.md)
- [VS Code extension](extensions/vscode/README.md)

Existing project folders and packages from earlier versions can still run. New projects use `import mink` and `.mink` for packaging. The basic template uses only `main.nim`. Existing manifests remain supported. Verified package contents can be inspected without executing their code. Run code only from projects you trust.
