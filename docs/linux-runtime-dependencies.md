# Linux runtime dependencies

The supported release bundle targets Ubuntu 24.04 amd64. Use the release artifact's `dependencies.json` for the actual ELF closure. The inventory covers link-time resolution, while the desktop and container tests exercise selected runtime paths.

| Responsibility | Current provider |
| --- | --- |
| Guest execution and media formats | NeoMink ships its Nim environment, SDL3 and the PNG, JPEG, WebP, Vorbis, MP3 and FLAC codec libraries. |
| Text and SVG | NeoMink ships one fallback font, DejaVu Sans. Fontconfig registers it for the running engine process. The Ubuntu base supplies Fontconfig, Cairo, Pango, librsvg and their supporting libraries. Available host fonts can provide extra glyphs and styles. |
| Desktop and system ABI | Ubuntu supplies the Linux loader and libc, graphics drivers, display server or compositor, and input and audio services. |
| Installation and tools | The installer, version dispatcher, desktop entry and ordinary diagnostics are native. The launcher uses the XDG file chooser portal where available and an SDL path prompt elsewhere. Application text dialogs can use Zenity, the portal or the SDL prompt. Explicit isolation uses the Python helper and Bubblewrap. |

The Ubuntu text and SVG stack stays system-managed in the current Alpha series. It shares Fontconfig, Cairo, image loaders and GLib with the desktop. Moving the stack into a private runtime would require its own closure, font and module discovery tests, and a way to keep those copies updated. The font file ships with its upstream and Ubuntu notices under `motor/licenses/DejaVu.txt`.

Run `neomink doctor --json` for a local file inventory. It checks the packaged SDL3 and media libraries, guest runtime, icon, fallback font and runtime notices. Its report is a file-level check. Use the release artifact's ELF audit and clean-host acceptance results to confirm dependency resolution.

The offline container removes host fonts and checks that Fontconfig lists none before NeoMink starts. The installed runtime and an extracted export both check proportional text metrics, render a Unicode label, and load an SVG containing text. The container uses simulated video and audio. A clean graphical Ubuntu installation remains necessary for end-to-end desktop validation.

## Debian application packages

The `build --deb` option packages applications for Ubuntu 24.04 amd64. Declared host dependencies are `libc6 (>= 2.39)`, `zlib1g`, `libfontconfig1`, `libcairo2`, `libpango-1.0-0`, `libpangocairo-1.0-0`, `librsvg2-2` and `libglib2.0-0t64`. The runtime and private codecs retain their bundle layout under `/opt/neomink-<id>`. The installed launcher and desktop entry use system locations managed by the package manager. User state stays outside the package.
