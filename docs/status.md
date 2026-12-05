# NeoMink development status

Snapshot through 0.0.29 Pre-Alpha. Development takes place in stacked pull requests. These changes are pending integration into `main`.

## Implemented

| Versions | Changes | Verification |
|---|---|---|
| 0.0.18–0.0.19 | Wheel and touchpad input, opt-in resizable windows, reusable multiline editing and scrolling previews | Ubuntu 24.04 suites passed for both versions. |
| 0.0.20–0.0.22 | Native text import and export, keyboard access to file actions, and preview paging | Ubuntu suites passed. The dialog tests simulated Zenity responses. |
| 0.0.23 | PNG textures with transparency alongside BMP | Ubuntu suites passed, including blending and a packaged example. |
| 0.0.24 | WAV clips, overlapping playback, per-playback volume and stop, and Sound Desk | Draft. Build and playback pending. |
| 0.0.25 | Canonical `mink` and `mink_ui` syntax, legacy imports, separated VM registration, updated templates and editor support | Draft. Static coverage checked. Runtime compatibility pending. |
| 0.0.26 | JPEG textures and Photo Study with full image and crop preview | Draft. Build, decoder tests and desktop verification pending. |
| 0.0.27 | MP3 clips with independent pause/resume and bounded queued audio | Draft. MP3 decoding, SDL stream behavior and desktop verification pending. |
| 0.0.28 | Binary project resources, bounded byte reader and Trail Profile | Draft. Binding and editor inventory reviewed statically. Binary round-trip and package execution pending. |

| 0.0.29 | Typed JSON resources and Workshop Board | Draft. JSON query fixtures and installed app execution pending. |

## When Linux is available

1. Build the latest branch and run the four suites. Confirm the audio and API changes from 0.0.24 and 0.0.25 as well as JPEG, MP3, binary resources and JSON.
2. Test Sound Desk on a real audio device. Check overlapping clips, per-voice volume, stop and cleanup after exit.
3. Test Zenity with actual selections and cancellation, and check keyboard focus, resizing and touchpad scrolling on a Linux desktop.
4. Launch older packages with legacy imports, generate a new `import mink` project, and verify the installer on a clean Linux setup before integrating the stack.

## Planned capabilities

- Media and resources. Verify WAV and MP3 playback, then add streaming for longer tracks and additional image, audio, font and data formats as needed.
- Runtime isolation. Move guest execution into a bounded worker process and define access to host services. Current projects run as trusted code.
- Distribution. Version manifests and resources, preserve application state across updates, and define package filesystem behavior.
- Native integration and Android. Design a stable C ABI and a reproducible Android build, then verify lifecycle and touch input on ARM64.

[Roadmap](roadmap.md) · [API reference](api-reference.md) · [0.0.29 release notes](releases/0.0.29.md)
