# NeoMink roadmap

NeoMink is designed for desktop software and 2D games. The medium-term target is to create and distribute substantial desktop applications. Planned platform work includes a stable interface to C modules and a reproducible Android APK pipeline.

Each release should include a runtime capability, an application that uses it, documentation, and an acceptance check against the installed bundle. Record each new version in `docs/releases/` with its changes, API or compatibility impact, and verification status. The current runtime executes trusted Nim projects using SDL3 and an embedded Nim 2.2.4 VM on Linux.

| Milestone | Deliverable | Acceptance |
|---|---|---|
| 0.0.13–0.0.15 | Application identity and state, Unicode text and text input, and desktop launch integration | Create and reopen a form using a directory and a package. Recover state and check independent application IDs. |
| 0.0.16 | Reusable fields and buttons, focus, text selection, geometry, and clipping | Reuse controls in two applications. Correct text with keyboard and mouse. |
| 0.0.17 | NeoMink, `.mink`, English launcher, vertical layout, multiple views in Note Desk, and plain-text clipboard APIs | Install the runtime and VS Code extension. Edit and preview a note, copy and paste text through an input event, and verify packages from previous releases. |
| 0.0.18 | Per-frame mouse wheel and touchpad input, opt-in window resizing, and scrollable Field Log with keyboard navigation | Install the bundle, verify wheel deltas and pointer coordinates after resize, and exercise Field Log with the wheel, arrow keys, Home and End. |
| 0.0.19 | Reusable multiline text control and a scrollable Note Desk preview | Split and join Unicode lines, preview and save a note with the keyboard, then reopen its installed package and recover the note. |
| 0.0.20 | Native open-text dialog and keyboard import in Note Desk | Exercise selection, cancellation and failure while keeping the note intact on unsuccessful imports. |
| 0.0.21 | Native save dialog and keyboard export in Note Desk | Export Unicode text, reopen it, and verify that cancellation, errors and name collisions preserve existing files. |
| 0.0.22 | Keyboard focus for Note Desk file actions and Page Up/Page Down input | Use Tab, Enter and Space to access file dialogs, and navigate the preview by page. |
| 0.0.23 | PNG textures with alpha, alongside BMP | Render a transparent PNG over contrasting backgrounds and exercise malformed PNG handling. |
| 0.0.24 | WAV sound effects, independent playback handles, per-voice volume, and Sound Desk | Load and overlap samples, change or stop an individual voice, and verify WAV validation and packaged execution on Linux. |
| 0.0.25 | Canonical `mink` and `mink_ui` modules, compatibility aliases, and separate VM API registration | Check both namespaces in one packaged project and generate a new project with `import mink`. |
| 0.0.26 | JPEG textures and a crop preview example | Load a JPEG in a packaged app, draw the full image and a region, and reject corrupt input. |
| 0.0.27 | MP3 clips, per-voice pause and resume, and a bounded playback queue | Play overlapping WAV and MP3 clips, pause one independently, and verify decoder errors. |
| 0.0.28 | Read-only binary resources and bounded integer reads | Inspect a packaged trail profile and verify truncated reads, invalid paths and the asset size limit. |
| 0.0.29 | JSON resources with typed queries and Workshop Board | Edit packaged configuration, query arrays and escaped keys, and exercise invalid input and stale handles. |
| 0.0.30 | CSV tables with quoted fields, JSON-configured Observatory Log and a full development report | Parse multiline and escaped fields and verify paging and filtering in a packaged example. |
| 0.0.31 | Four-player gamepad snapshots, normalized axes and Pad Lab | Attach virtual pads, exercise independent buttons, focus loss and hot-plugging, then check physical controllers. |
| 0.0.32 | Redesigned project launcher with recent projects and creation, plus static WebP textures | Verify project selection, creation, recent history, keyboard navigation and packaged WebP rendering. |
| 0.0.33 | Ogg Vorbis audio, configurable Sound Desk pads, and launcher branding based on the app icon | Package and play a Vorbis clip while retaining WAV and MP3 behavior. |
| 0.0.34 | Native FLAC clips with bounded decoding and when present MD5 verification | Play 16-bit and 24-bit FLAC samples in Sound Desk and reject invalid inputs. |
| 0.0.35 | SVG rasterization at a requested resolution and Vector Plate | Render one vector source at two sizes, preserving alpha, and exercise limits and invalid input. |
| 0.0.36 | Project preflight for directory and package layout, CRC and runtime manifest rules | Validate projects without loading guest code, including malformed manifests and damaged packages. |
| 0.0.37 | Portable Linux ZIP export using an installed runtime | Export through the normal launcher, verify deterministic output, and open the project from the extracted bundle. |
| 0.0.38 | Installed version selection, stable desktop launcher, and manual rollback | Switch to an earlier installation and back while preserving version directories and application state. |
| Media formats (next) | Investigate audio streaming and font support where needed. | Render transparent sprites and photos, verify playback in packaged projects, and verify older BMP assets in packaged applications. |
| 0.0.39 | Supervised project execution with optional wall-time and address-space limits | Exercise cancellation, timeout, normal statuses, and a packaged project. |
| 0.0.40 | Installation and project diagnostics, headless Bubblewrap smoke test, and sandbox startup probe | Diagnose valid or damaged packages and check headless startup without loading guest code. |
| 0.0.41 | Linux verification runner and corrected version fixture | Collect suite logs and verify the installed-version switch. |
| 0.0.42 | Installer validation and desktop integration warnings | Keep the active version when bundle files are missing and tolerate optional cache failures. |
| 0.0.43 | Installed-version recovery | Report incomplete installations and select a usable release. |
| 0.0.44 | Portable ZIP verification | Verify a valid export, detect corruption, and check a legacy project package. |
| 0.0.45 | Verified extraction of portable Linux exports | Extract to a new directory with executable permissions and reject corrupt archives or occupied destinations. |
| 0.0.46 | Shared project template catalog with two interactive starters | Create each starter from the CLI and launcher, package the bundled resources and check the generated projects on Linux. |
| 0.0.47 | Sprite sheet and animation helpers plus Beacon Workshop | Verify row-major frames, loop wrap, one-shot completion, replay and drawing from a packaged atlas. |
| 0.0.48 | CSV tile maps, visible-cell drawing and rectangle collision | Package Tile Garden and check movement, empty tiles, boundary contact and solid overlap. |
| 0.0.49 | Tile worlds with layered drawing, combined collision and a following camera | Scroll a packaged map, draw foliage above the explorer, and check collision and camera bounds across layers. |
| 0.0.50 | Swept rectangle movement across tile layers | Verify large steps, both directions, edge contact, sliding and world bounds in the bundled example. |
| 0.0.51 | CSV trigger zones, actor tracking and ordered checkpoints | Test entry, exit, exact edge contact, actor independence and route reset in the packaged example. |
| 0.0.52 | Configurable keyboard and gamepad actions with analog deadzones | Verify packaged controls, digital and analog movement, and reset on a physical controller. |
| 0.0.53 | Game state opt-in and timed runs | Finish and reset a timed route, relaunch to recover the record, and check existing app state compatibility. |
| 0.0.54 | Position-based ghost replays with legacy time-record compatibility | Reload a saved ghost, verify interpolation and retain previous time-only records. |
| 0.0.55 | Selectable timed courses and independent records | Complete both courses, switch between them, and reload the two saved ghosts. |
| 0.0.56 | Reusable tile minimaps and a toggleable Tile Garden overlay | Verify aspect ratio, clipping, projected markers and the camera viewport. |
| 0.0.57 | Reusable menus and an interactive Tile Garden pause screen | Check focus wrapping, mouse activation, clock freeze, restart and course switching. |
| 0.0.58 | Saved display settings and dynamic menu captions | Change minimap and ghost visibility, then reopen the game and recover both settings and course records. |
| 0.0.59 | Tile Garden checkpoint split times and personal-best comparisons | Compare checkpoint pace and reload the splits for both courses. |
| 0.0.60 | Linux validation and binary reader compatibility | Rerun the launcher, runtime, apps and distribution suites on GitHub-hosted Ubuntu. |
| 0.0.61 | Embedded VM compatibility and individual SDK checks | Load shipped modules independently and recheck the installed runtime on Ubuntu. |
| 0.0.62 | Automated X11 and Wayland launcher and runtime checks | Verify the launcher and render a project on both backends in Linux CI. |
| Runtime isolation | Worker process, resource limits, and explicit access to host services | A blocked or failed project leaves the host responsive. Verify the actual worker restrictions. |
| Distribution | Versioned manifests, resources, application upgrades, and a virtual package filesystem | Install, update, and remove a utility in a clean Linux environment while preserving state across upgrades. |
| Native integration | Versioned C ABI with buffer ownership, errors, and an optional auxiliary process | Load a small module, test incompatible versions and recover from module errors. |
| Android | SDL and NDK backend, lifecycle and touch events, private state, reproducible packaging and signing | Build a development APK and validate launch, touch input and state on an ARM64 emulator. |

The texture loader reads PNG, JPEG, still WebP and BMP. Future releases will add formats in stages. Project data supports CSV, JSON, UTF-8 text and binary resources. Each built-in decoder should document its limits and reject malformed input without taking down the launcher.

The [draft 0.1 profile](neomink-0.1.0.md) remains a separate language and distribution contract. New runtime features are documented in the [installed API reference](api-reference.md).

## Standalone distribution priority

Follow the [engineering specification](../README.md#priority-engineering-specification-standalone-neomink-and-manifest-free-projects). Alpha 3 introduces the shared resolver and one-file default project. Next are the guest configuration lifecycle, dependency closure and private host tools, followed by standalone application building and clean-host validation.

## Project fonts in 1.1.0

Add TrueType and OpenType font assets with a project-scoped font handle, drawing and text measurement. Check packaged fonts, missing glyph fallback, invalid files and resource limits. Preserve existing text rendering defaults.

## Desktop priorities after 1.0

| Area | Current capability | Follow-up and acceptance |
|---|---|---|
| Desktop performance | SDL3 rendering and an embedded Nim VM on Ubuntu. | Profile a document viewer, a resizable multi-view utility, and a list with many rows. Record startup, memory, median and 95th-percentile frame time with hardware and renderer details. Use the measurements to prioritize redraws, layout, texture reuse and text caching. A reproducible regression in a supported 1.0 workflow blocks promotion. |
| Text and data | `mink.readText` reads UTF-8 under `assets/` regardless of extension, including `.nim`, `.nims`, `.nimble`, `.cfg`, `.nim.cfg`, `.json`, `.toml`, `.yaml`, `.yml`, `.env`, `.ini`, `.csv`, `.xml`, `.html`, `.css`, `.js`, `.txt`, `.md` and `.sql` when the filename starts with a letter, digit or underscore. Use names such as `settings.env` and `app.nim.cfg`. A literal `.env` filename is rejected. Mink also reads bytes and provides structured JSON and CSV support. | Add structured readers when applications need them. Reading source or data does not execute scripts or SQL, render web pages, or load Nimble dependencies. Keep project secrets outside packaged assets. Project TTF and OTF rendering has its own 1.1.0 milestone. |
| AppImage | Linux exports provide standalone directories, portable ZIPs and Debian packages. | Add AppImage as a separate Linux format once a pinned toolchain produces a relocatable image. Exercise execution and extraction fallback on supported Ubuntu with no installed NeoMink. |
| In-app documentation and updates | Guides live in the repository. The local dispatcher can list, switch and roll back installed versions. | Design an offline Help entry first. Add an opt-in update check against stable GitHub Releases. Verify integrity, keep rollback available and require approval before activating an update. |
| Minkify | VS Code covers project editing, highlighting and completion. | Prototype a project terminal with shortcuts, discoverable commands and previews for project resources. Evaluate a dedicated editor once those workflows work in real projects. |
| Networking | Hosted network services are outside the guest SDK. | Design an explicit host capability with loopback by default and permission for external access. Test shutdown, port conflicts, multiple clients and clear failure handling. |
| Windows, macOS and Android | Ubuntu 24.04 amd64 is the first supported platform. | Qualify Windows and macOS separately for desktop launch, input, rendering, documents, audio and application packaging. Qualify Android APKs against touch input, lifecycle, storage and signing on the Android milestone. |

## Maintenance reviews

Review the runtime structure and public API after roughly three feature versions or before a new platform or breaking API change, whichever comes first.

- Review the guest interface, host bindings, examples and editor catalog together. Keep names, types, defaults and callback phases consistent.
- Check older imports and packages, failure handling, cleanup and the recommended syntax in new templates. Prioritize regressions found during the review.
- Consolidate repeated logic and separate responsibilities where it reduces coupling. Each release should complete one coherent change with compatibility checks, release notes and a recorded verification status.

## Planned releases through 1.0.0

The [1.0.0 release plan](plan-1.0.0.md) records the eight planned milestones after Alpha 22, including seven prerelease candidates and the stable release. The draft 0.1 profile remains a technical conformance reference. Promotion depends on the acceptance criteria and the Linux distribution checks.

Android and the expanded native C ABI retain their own milestones. Stable publication and the permanent branches follow the [release process](release-process.md).
