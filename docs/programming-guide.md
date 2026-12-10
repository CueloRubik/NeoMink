# NeoMink programming guide

NeoMink uses the embedded **Nim 2.2.4** interpreter for trusted local code. Use ordinary Nim source in `.nim` files, and import `mink` to call the runtime. The [Nim 2.2.4 language manual](https://github.com/nim-lang/Nim/blob/v2.2.4/doc/manual.md) and [grammar](https://github.com/nim-lang/Nim/blob/v2.2.4/doc/grammar.txt) cover the underlying syntax. VM execution supports features that can run in the interpreter. The separate [0.1 profile](neomink-0.1.0.md) describes a future constrained language, with its own compatibility rules.

## Opening a workspace

Open **NeoMink** from the application menu, or pass a project folder, `main.nim` or a package to `mink --workspace`. The workspace opens `main.nim` in Minkify and lists recently opened projects. Use **Open source** to open another Nim file, or **New source** to create a file inside the project. **Examples** opens a separate library organized by category. Select a lesson to read its source and guide. To edit an example or use its assets in a project, choose **Save a copy…**.

Use Ctrl+S to save, Ctrl+F to find text, Ctrl+H to replace a match and Ctrl+W to close a tab. Use Ctrl+P to search file names and paths in the current project. Use the arrow keys to select a match and Enter to open it. Click the overview strip beside the editor to jump within long files. F6 switches between editing and toolbar navigation. When the toolbar has focus, Tab moves between controls and Enter activates the focused control. If an external program changes a file, use **Reload** after deciding what to do with your unsaved edits.

Use `mink check <project>` to validate the project layout or run `mink run --trusted <project>` when you are ready to execute your own or reviewed code.

Save any changes and select **Run**, or press Ctrl+Enter, to start a trusted project in a separate window. **Stop** and Shift+Esc stop the project. **Console** shows application output and the exit status. Use **Terminal** for Mink commands and **Problems** to open reported source locations inside the project. Ctrl+Space offers local completions.

Press F1 for offline help. **Files** lists project files and **Assets** narrows the list to resources. Drag the divider to change the sidebar width. Open **Settings** to change the desktop theme, toggle syntax highlighting or select the editor font. To export a saved project, choose **Export** and enter a path for a new ZIP. You can verify the result with `mink verify-export`.

## Resizable windows

Set `"resizable": true` in the project manifest to let users resize the window. The manifest's `width` and `height` stay the logical canvas size returned by the guest API. NeoMink scales the canvas proportionally, adds margins when needed, and maps pointer input back to canvas coordinates. The default is a fixed-size window.

## Smooth drawing

Mink renders eligible scenes to a canvas at up to 2× resolution and filters the result into the window. Shapes and sprites share the same logical coordinates, pointer positions and drawing order. The extra RGBA target uses at most 16 MiB. Large canvases use a smaller scale when possible, and renderers without render-target support draw directly.

Set `"graphics": "pixel"` in `neomink.json` to use direct rendering for pixel art. Texture sampling stays nearest-neighbor unless you call `mink.setTextureFilter(texture, true)` in `load` or `update`. Leave padding between atlas sprites that use linear sampling.

Use `mink.fillCircle(x, y, radius, r, g, b, a)` for filled circles and `mink.strokeLine(x, y, x2, y2, width, r, g, b, a)` for lines in `draw`. To compare modes interactively, open **Graphics Lab** on the welcome screen or in **View**. Press **P** to freeze the scene and **Space** to switch rendering modes. Use `mink.setSmoothGraphics(enabled)` in `load`, `update` or an input callback to make the same switch in your project.

## Naming and migration

Use `import mink` for the runtime and `import mink_ui` for controls. To migrate an existing project, change the import and qualifiers to `mink`. The migration is optional. The `neomink` executable, `neomink.json` manifest and `.mink` package extension keep their names.

## Gamepads

Read `mink.gamepadConnected`, `mink.gamepadAxis` and `mink.gamepadDown` in `update`. Use `mink.gamepadPressed` for actions that should happen once per press. Slots are numbered 1 to 4. Keep a keyboard path where appropriate and apply a small dead zone if your game needs to ignore stick drift. [Pad Lab](../examples/pad-lab/) displays sticks, triggers, and button transitions live.

## Configurable input

[Tile Garden](../examples/tile-garden/) loads six actions from `assets/controls.csv`. The same action queries drive movement for arrow keys, WASD, the D-pad and the analog stick. To change a control, edit the binding rows and keep the action names used by the game. Check required actions with `hasAction` during loading.

## CSV tables

Import `mink_csv` and call `parseCsv(mink.readBytes("observations.csv"))`. Check `table.ok()` before reading `rowCount`, `columnCount` or `cell`. For a semicolon-separated table, pass `';'` as the delimiter. [Observatory Log](../examples/observatory-log/) combines JSON configuration with a paged, filterable CSV table.

## JSON resources

Use `mink.loadJson` for project configuration or data stored in `assets/`. Read fields with typed calls such as `mink.jsonString(document, "/tasks/0/title", "Untitled")`. Use `mink.jsonKind` to distinguish missing values from null or the wrong type. Call `mink.freeJson(document)` once the app has read the values it needs. [Workshop Board](../examples/workshop-board/) is configured by one JSON file.

## Binary resources

Load a file relative to `assets/` with `mink.readBytes`. Use `mink_assets` for bounded integer reads and validate your format's magic, version and record counts before allocating or displaying data. [Trail Profile](../examples/trail-profile/) reads a compact elevation dataset and displays each sample.

## Sound effects

Put a 16-bit PCM WAV, MP3, Ogg Vorbis (`.ogg` or `.oga`) or native FLAC clip in `assets/`. Load it once with `loadSound`, then call `playSound` in a key callback or in `update`. Each call returns a separate voice so an effect can overlap itself. Use `stopVoice` to stop that particular playback. [Sound Desk](../examples/sound-desk/) contains three clips and demonstrates gain adjustment and pause/resume. Press P to pause the current voices or resume them together. Edit `assets/clips.json` to assign another clip to a pad.

## Testing a project without a desktop

Run `mink smoke --trusted MyApp.mink` on Linux with Bubblewrap 0.8 or later and user namespaces available. NeoMink stages a read-only copy and uses dummy video and audio with a temporary state directory. The default deadline is 15 seconds. Use a project that exits after checking its setup, or pass `--timeout SECONDS` to adjust the deadline. The command fails if Bubblewrap cannot start.

## Limiting a project run

Use `mink run --trusted --timeout 30 --memory-mib 768 MyApp.mink` for a bounded test run. The timer starts when the worker launches, after preparing the package. The memory limit applies to the Linux virtual address space of each process, including memory mappings. Without either option, the corresponding limit is unchanged. Ctrl+C and SIGTERM stop the worker's process group. This supervisor is for projects you trust and does not provide filesystem, network or host-service isolation.

## Managing installed versions

After installing NeoMink, run `mink versions` to see the active runtime and previous installations. Run `mink use 0.0.37`, for example, to switch to that version if it is installed. The change applies to future terminal launches and to the installed desktop entry. Running projects keep their current runtime. A portable export continues to use the runtime contained in its own archive.

Run `mink rollback` to switch to the newest usable installation older than the active version. Run `mink use --latest` to select the highest usable version. When an installation has missing required files, `mink versions --json` includes it under `unavailable` and reports the missing file. Installations created before the receipt was introduced can still be selected using their original launcher and engine checks.

The Linux installer checks the source bundle before changing the active version. It reuses an existing complete installation of the same version. A desktop cache warning indicates that the application menu or file association may need a refresh after the runtime is installed.

## Exporting a portable Linux project

Use `mink export MyApp -o MyApp-Linux.zip` from an installed NeoMink bundle. You can pass a previously packed `.mink` file instead of the directory. The exporter takes a package snapshot, checks its structure and manifest, and writes a ZIP with `Run-NeoMink`, the runtime and license files. After extracting the complete archive, open `Run-NeoMink`. It asks for confirmation before running the bundled project. The target Linux system needs the matching CPU architecture and the normal runtime libraries.

Run `mink verify-export MyApp-Linux.zip` before handing off a portable export. It verifies the archive layout, CRCs, project SHA-256 and package metadata. Use `--json` for a structured report. The verification runs with your installed NeoMink, and the reported runtime version comes from the archive's metadata. Keep the usual trust check before launching projects from another source.

Use `mink extract-export MyApp-Linux.zip -o MyApp-Portable` to verify and unpack an export to a new directory. The parent directory must exist. Extraction restores executable permissions for the portable launcher and engine and leaves existing destinations untouched. Open `MyApp-Portable/Run-NeoMink` when you are ready to launch the trusted project.

## Checking an installation and project

Run `mink doctor --project MyApp.mink` to check the installation and its project in one step. Use `--json` for a machine-readable report. Desktop session detection and Zenity availability are advisory. The project probe verifies structure, package integrity and configuration. It does not execute Nim source.

Use `mink doctor --sandbox --json` to check whether the headless Bubblewrap environment can start the installed engine. It runs the engine with `--version` in an empty temporary directory with a five-second deadline. The JSON report includes `sandbox.ok`, `sandbox.version` and `sandbox.diagnostic`. An unavailable sandbox returns exit status 6. You can combine this option with `--project`.

## Checking a project

Run `mink check MyApp` before packaging or `mink check MyApp.mink` before opening a package. Add `--json` immediately after `check` for scripts or an editor. The report includes the project type, effective window dimensions and which checks completed. It covers structure, package integrity and the manifest. Nim source compilation and runtime behavior still need separate testing.

## Project launcher

Use **New project** to start with a game or application template. Choose a name for a new folder and then confirm before running it. Existing folders and packages can be opened or dropped onto the window. The launcher remembers up to four successful graphical runs in the local NeoMink configuration directory.

## Image textures

Put a PNG in `assets/` and call `mink.loadTexture` with its relative name, just as for a BMP. Transparent PNG pixels blend with the scene. [PNG Gallery](../examples/png-gallery/) draws one texture over two backgrounds. For JPEG, use the same `mink.loadTexture` call. [Photo Study](../examples/photo-study/) renders a JPEG and uses texture regions to preview a crop. [WebP Swatch](../examples/webp-swatch/) loads a still WebP with transparency using the same API. For a vector asset, use `mink.loadSvgTexture("compass.svg", 200, 200)`. It rasterizes at the requested resolution and returns a normal texture. [Vector Plate](../examples/vector-plate/) renders the same source at two sizes.

## Sprite animation

Load a sprite atlas with `mink.loadTexture` or `mink.loadSvgTexture` in `load`, then create a grid using `initSpriteSheet` from `mink_sprites`. Create an animation from a range of cells, advance it in `update(dt)` and draw its current frame in `draw`. [Beacon Workshop](../examples/sprite-lab/) demonstrates looping, one-shot replay and pause with a shared texture.

## Building a tile map

[Tile Garden](../examples/tile-garden/) loads an editable CSV and draws it with a shared SVG sprite sheet. Pass the frame IDs of walls or water as solid frames when loading the map. Use `moveTileRect` to slide along walls and stop at the first obstacle even when a frame moves the player across several tiles. Use `blocked` to check starting positions and placement. For multiple layers, load separate CSV files with matching dimensions and pass them to `initTileWorld`. `followTileCamera` centers on the player within the world bounds. Draw the ground, the player at world coordinates minus `camera.x` and `camera.y`, then the foreground with the same camera. Collision coordinates stay relative to the map.

## Checkpoints and trigger zones

[Tile Garden](../examples/tile-garden/) loads an ordered route from `assets/checkpoints.csv`. It creates a tracker for the explorer and samples the explorer's rectangle after movement. The game advances only when the explorer enters the next zone. The same zone map can be shared by actors with independent trackers.

## Timed runs and saved records

[Tile Garden](../examples/tile-garden/) uses `mink_timing` to time its checkpoint route and preserve the fastest completed attempt. A game opts into the existing `mink.loadState` and `mink.saveState` calls with `"persistentState": true` and a valid `id` in `neomink.json`. The example starts timing on the first movement and clears the attempt on reset while retaining the record.

## Racing a saved ghost

Tile Garden stores the best route as sampled positions with the completion time. During a new attempt, the ghost follows that position track at the current elapsed time. Existing time-only records are displayed until a faster run supplies a ghost.

Press Tab or the top face button in Tile Garden to switch between Garden and Canal. Each route uses its own checkpoint CSV and its own saved replay. The example's `routes.nim` formats both records into one project state value and assigns a legacy single-route record to Garden.

## Adding a minimap

Build the overview with `initMinimap` when loading a world. In `draw`, fit it into the HUD and project the camera, player and checkpoint rectangles using the same view. Tile Garden demonstrates the overlay and lets players toggle it without resetting the race.

## Pause menus

Build a `MenuList` from `mink_ui` in `load`. When the menu is active, move focus or handle clicks in `update`, then draw it over the game. Tile Garden still samples controls while paused so it can resume with the same input bindings. Its pause branch returns before updating the explorer, route timer, checkpoints or ghost recording.

Use `setMenuCaption` to reflect a setting while keeping the menu selection. Tile Garden updates its Minimap and Ghost labels in the display submenu and writes the settings alongside the course records.

## Keyboard navigation

In Note Desk, Tab and Shift+Tab cycle through the title, note, preview, import and export controls. Enter or Space activates a focused button. In the preview, Page Up and Page Down move a screen at a time, Home and End jump to the ends, and Escape returns to the editor.

## Importing and exporting text

In Note Desk, press Ctrl+O to select a UTF-8 text file with Zenity. A successful import replaces the note body. Save & preview persists the imported text. Ctrl+S exports the note body as UTF-8 to a new file.

## Multiline notes

[Note Desk](../examples/note-desk/) uses `mink_ui.TextArea` for the body. Enter splits a line, Up and Down move between lines, and Backspace or Delete at the boundary joins lines. Ctrl+Enter or the Save & preview button saves the note. Preview supports scrolling with the wheel and keyboard.

## Scrolling

Read `mink.mouseWheelY()` in `update`, multiply by the distance per scroll unit, and clamp the offset to the content bounds. Keep the offset as a `float` to preserve touchpad input. [Field Log](../examples/field-log/) also supports arrow keys, Home and End.

## Create and run a project

Use `mink new --list-templates` to see the available starters. The launcher shows the same choices.

| Name | Starter |
|---|---|
| `game` | Move a player with the arrow keys. |
| `app` | Click a counter and keep its value between launches. |
| `targets` | Complete Target Trail with the mouse. Press R to restart. |
| `pages` | Browse Read Pages with Left and Right. Edit the single-line text files in `assets/` to change the pages. |

Select a starter with `mink new --template pages MyApp`. Target Trail and Read Pages include a short README and use a resizable window.

```sh
mink new --app MyApp
mink run --trusted MyApp
```

A project needs `main.nim`. You can pass the entry file directly to `run`, `check`, `info`, `pack` and `export`. The default template creates only `main.nim`. Put private Nim modules beside it or in subdirectories. Resource paths are relative to `assets/`. Configure a window and stable state ID in `neomink.json`. When developing in VS Code, open the folder and select **NeoMink: Run project**.

```text
MyApp/
  main.nim
  neomink.json
  assets/
  .vscode/tasks.json
```

## Write Nim code

Use consistent indentation. Put a colon after controls such as `if`, `case`, `while` and `for`; indent the following block. A normal comment starts with `#`, and a block comment uses `#[ ... ]#`. Strings use double quotes, characters use single quotes, and escapes include `\n`, `\t`, `\\` and `\"`. Support for the full syntax and standard library is governed by Nim's VM.

| Construct | Example |
|---|---|
| Immutable value | `let label = "Untitled"` |
| Mutable value | `var selected = 0` |
| Compile-time constant | `const rowHeight = 44` |
| Explicit type | `var time: float = 0.0` |
| Fixed array | `var fields: array[2, string]` |
| Sequence | `var values = @[1, 2, 3]` |
| Tuple | `let point = (x: 8, y: 18)` |
| Enumeration | `type View = enum editor, preview` |
| Procedure | `proc add(a, b: int): int = a + b` |
| Export | `proc load*() = discard` |
| Import | `import ui/controls` |
| String concatenation | `"Name: " & name` |
| Integer division and remainder | `a div b` and `a mod b` |
| Half-open and closed ranges | `0..<count` and `1..count` |
| Boolean logic | `focused and not dialogOpen` |

Control flow uses `if` / `elif` / `else`, `case` / `of`, `for`, and `while`. A procedure can return a value with `return` or its last expression. Use `discard` to intentionally ignore a value. Export a declaration to importing modules with `*`. Operator precedence, generic types, object declarations, overloading, and macros are described in the Nim manual. Native imports and OS-dependent standard-library calls should be replaced with documented runtime services where available.

## Application lifecycle

Use `proc configure*()` in `main.nim` to set the title, size and resize behavior with `mink.setTitle`, `mink.setWindowSize` and `mink.setResizable`. For a manifest-free app with state, supply `mink.setApplicationId` and `mink.setPersistentState(true)`. New app templates store a generated ID in `configure`. Keep it stable across releases and when moving a project. When migrating an app, reuse the ID from its old manifest to keep its saved data.

The runtime discovers optional exported callbacks in `main.nim`. Use `load` for initialization, key and text callbacks for input, `update` for state transitions, and `draw` for rendering. Use `shutdown` during orderly exit. Keep mutable data in module variables or objects reachable from them.

```nim
import mink

var count: int

proc keyPressed*(key: string) =
  if key == "space": inc count
  if key == "escape": mink.quit()

proc draw*() =
  mink.clear(13, 27, 29, 255)
  mink.drawText("Count: " & $count, 32, 38, 2, 224, 233, 226, 255)
```

## Build a form

Import `mink_ui` for `TextField`, `Button`, and `VerticalStack`. Initialize controls from `load`. Send confirmed text to `field.insert`, composition to `field.preview`, and edit keys to `field.editKey`. Use `field.clipboardKey` in response to Ctrl+C, Ctrl+X, or Ctrl+V. Use `field.syncInputArea` after moving or editing the cursor so the operating system can anchor its composition UI.

```nim
var rows = verticalStack((32, 80, 320, 160), 16)
let titleBox = rows.takeRow(44)
let noteBox = rows.takeRow(44)
```

A project controls which view and widget have focus. Stop text input when leaving the editor, and resume it on return. `nextFocus` supports both Tab directions. Note Desk demonstrates editing, selection, a preview view, focus, clipboard and saving together. [Note Desk source](../examples/note-desk/main.nim)

## Build a standalone desktop application

Use `mink build MyApp --id my-app --name "My App" -o MyApp-Linux.zip` or choose a directory destination. The output contains the project and its NeoMink runtime. Open `Run-NeoMink` on a compatible Linux machine. Use only builds you trust.

Use the ID from your existing manifest or the same ID as your `configure()` callback. Projects with an app manifest can omit `--id`. Manifest-free projects must specify it. Keep the ID for updates so the app can read the same saved data. Use `--icon path.png` for a PNG icon up to 256 × 256 pixels. The builder validates the archive and manifest layout without running your source.

Run `mink verify-export MyApp-Linux.zip` to check the ZIP and `mink extract-export MyApp-Linux.zip -o MyApp-Portable` to extract it with the launcher permissions. See [Work Queue](../examples/work-queue/) for an example.

For a package managed by Ubuntu 24.04 amd64, use:

~~~sh
mink build MyApp --id my-app --name "My App" --deb --version 1.2.0 -o MyApp.deb
sudo apt install ./MyApp.deb
sudo apt remove neomink-my-app
~~~

An output path ending in `.deb` also selects Debian output. `--version` sets the package version, which defaults to `1.0.0`. Keep the ID and increase the package version for an upgrade. The package registers the app as `neomink-<id>` and has no maintenance scripts or files in user home directories. Removing the package leaves application state under the usual per-user NeoMink data directory.

## Resource formats

Projects can package files under `assets/`. `mink.readBytes` reads up to 1 MiB of raw data. Dedicated loaders cover PNG, JPEG, still WebP, BMP, SVG rasterization, WAV, MP3, Ogg Vorbis and FLAC. Text, CSV and JSON also have dedicated helpers.

Text uses the bundled DejaVu Sans fallback and system font support. You can ship a `.ttf` or `.otf` file as data today. Project font loading, drawing and measurement are planned for 1.1.0.

## Save and distribute

Applications use a stable ID from `configure` or declare `"kind": "app"` and an ID in a legacy manifest. `loadState` and `saveState` store UTF-8 text under that ID, including when run from a package. Keep the same ID when you publish an update. Package a project to a new file outside its root and verify before sharing.

```sh
mink pack MyApp -o MyApp.mink
mink verify MyApp.mink
mink info MyApp.mink
```

See the [API and CLI reference](api-reference.md) for phases, toolchain limits, and package behavior.
