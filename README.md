# NeoMink

NeoMink is a Linux desktop runtime for applications and 2D games written in Nim. **0.1.0-alpha.2** verifies the downloadable Linux installer from extraction through project execution. Installed NeoMink runs local projects without a separate Nim installation.

## Open a project

Open **NeoMink** from the application menu. Use **New project**, **Open package**, **Open folder**, or an entry in **Recent projects**. You can also drop a project folder or `.mink` package onto the window. Tab and Shift+Tab move focus, Enter opens the focused action, and Escape closes the launcher. Creating and picking projects from the launcher uses Zenity.

For a project you trust:

```sh
neomink --version
neomink new --list-templates
neomink new --template pages MyApp
neomink check MyApp
neomink run --trusted MyApp
neomink pack MyApp -o MyApp.mink
neomink verify MyApp.mink
neomink export MyApp.mink -o MyApp-Linux.zip
neomink verify-export MyApp-Linux.zip
neomink extract-export MyApp-Linux.zip -o MyApp-Portable
```

Use `~/.local/bin/neomink` if the command is outside your PATH. With multiple versions installed, `neomink rollback` selects a usable older version and `neomink use --latest` returns to the newest usable version. **Note Desk** demonstrates editing, preview, clipboard shortcuts, and local persistence. Open the [source example](examples/note-desk/) or package it with the same commands.

## Build and install

Development requires Nim 2.2.4 with compiler sources, a C compiler, libpng 1.6, TurboJPEG, mpg123, libwebp, libvorbis, libFLAC and librsvg development files, and SDL3 3.2+ development files. Place them under `.deps/nim-2.2.4` and `.deps/sdl3`, or set `NEOMINK_NIM_ROOT` and `NEOMINK_SDL_ROOT`. Building can also use SDL3 from pkg-config. Bundling requires the SDL3 shared library and license.

```sh
./scripts/build.sh
./tests/home.sh
./tests/integration.sh
./tests/app.sh
./tests/bundle.sh
./scripts/bundle-linux.sh "$PWD/build/NeoMink"
./build/NeoMink/Install-NeoMink
```

The bundle includes the SDL3 shared library, Nim VM modules, guest APIs and third-party notices. Linux provides Python 3, Cairo, Pango, libpng 1.6, TurboJPEG, mpg123, libwebp, libvorbis, libFLAC and librsvg. Zenity provides the file picker. The installed menu entry and `.mink` file association use the existing application and package artwork.

To collect the automated Pre-Alpha results from an existing Linux build, run `./tests/pre-alpha.sh "$PWD/build/pre-alpha-results"` with Bubblewrap available. See the [Alpha readiness checklist](docs/alpha-readiness.md) for desktop and media checks.

## Documentation

- [Development report 0.0.18–0.0.30](docs/status.md)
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

Existing project folders and packages from earlier versions can still run. New projects use `import mink`, `neomink.json` and `.mink` for packaging. Verified package contents can be inspected without executing their code. Run code only from projects you trust.
