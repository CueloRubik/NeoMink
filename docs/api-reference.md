# NeoMink 0.1.0-alpha.5 API reference

## Lifecycle

Keyboard callbacks report Page Up and Page Down as `pageup` and `pagedown`. Both names are also accepted by `keyDown`.

Export the callbacks you need from `main.nim`. The optional `proc configure*()` runs once after script evaluation and before the window and `load`. These setters are restricted to `configure`:

| Call | Effect |
|---|---|
| `mink.setTitle(title: string)` | Overrides the initial window title. |
| `mink.setWindowSize(width, height: int)` | Sets initial dimensions, each between 1 and 4096. |
| `mink.setResizable(enabled: bool)` | Sets whether the window can be resized. |
| `mink.setApplicationId(id: string)` | Sets an explicit application ID using the same rules as a legacy app manifest. |
| `mink.setPersistentState(enabled: bool)` | Controls state access independently from application mode. A manifest-free project must provide an ID to enable it. |

Settings apply over defaults and any legacy manifest. An existing game state namespace is retained unless an explicit application ID is supplied. Rendering, input, asset and state access, dialogs, clipboard, audio and host logging are unavailable during configuration. Static project inspection reports metadata without invoking `configure`. The runtime checks their signatures before opening a window.

```nim
proc load*() = discard
proc keyPressed*(key: string) = discard
proc keyRepeated*(key: string) = discard
proc keyReleased*(key: string) = discard
proc textEntered*(text: string) = discard
proc textEditing*(text: string) = discard
proc update*(dt: float) = discard
proc draw*() = discard
proc shutdown*() = discard
```

The host evaluates the main module, opens the window, and calls `load`. Each frame handles up to 256 SDL events, updates state, clears the target to black, draws and presents. It targets 60 frames per second. The first `dt` is zero, subsequent values are elapsed seconds capped at 0.25. Input arrives in event order. Losing focus releases held keys in alphabetical order. `quit` lets the current callback finish and skips later phases. Normal exits call `shutdown`. Fatal errors release host resources and skip guest shutdown.

## Runtime module

Import `mink` and qualify calls as `mink.loadTexture(...)`. The compatibility modules `neomink` and `neoferret` re-export the same API and types.

`mink.mouseWheelX(): float` and `mink.mouseWheelY(): float` return the accumulated scroll deltas for the current frame in `update` and `draw`. Positive values mean right and up respectively after SDL direction normalization. Fractional deltas are preserved. Reading the same delta twice in a frame returns the same value. A frame without wheel input returns zero. Input is accepted over the logical surface of the focused project window.

**All** includes all callbacks and shutdown. **Active** includes load, input, update and draw. **Input** means a key or text callback. Auxiliary procedures run in the calling callback's phase.

| Signature | Phase | Behavior |
|---|---|---|
| `type Texture = distinct int` | Value | Opaque texture identity that can be copied and compared. |
| `noTexture: Texture` | Value | Empty handle for initialization. |
| `a == b: bool` for two textures | All | Compares handles by identity. |
| `mink.log(message: string)` | All | Writes to stderr. Accepts up to 8192 bytes. |
| `mink.quit()` | Active | Requests a normal shutdown after the current callback. |
| `mink.width(): int` | All | Logical window width. |
| `mink.height(): int` | All | Logical window height. |
| `mink.keyDown(key: string): bool` | Active | Returns whether the physical key is held. |
| `mink.modifierDown(name: string): bool` | Active | Returns Shift, Ctrl, or Alt from the last focused keyboard event. |
| `mink.textCursorX(text: string, index: int, scale: int): float` | Active | Returns the logical cursor position at a UTF-8 boundary. |
| `mink.textIndexAt(text: string, x: float, scale: int): int` | Active | Returns the closest UTF-8 byte offset at the given X position. |
| `mink.setDrawClip(x: int, y: int, w: int, h: int)` | draw | Clips subsequent drawing to the given rectangle. |
| `mink.resetDrawClip()` | draw | Removes the drawing clip. |
| `mink.mouseInside(): bool` | Active | Returns whether the pointer is inside the focused logical area. |
| `mink.mouseX(): float` | Active | Logical X coordinate, or -1.0 outside the project area. |
| `mink.mouseY(): float` | Active | Logical Y coordinate, or -1.0 outside the project area. |
| `mink.mouseDown(button: string): bool` | Active | Returns whether left, middle, or right is held. |
| `mink.mousePressed(button: string): bool` | Active | Returns whether the button was pressed this frame. |
| `mink.mouseReleased(button: string): bool` | Active | Returns whether the button was released this frame. |
| `mink.isApplication(): bool` | All | Returns whether the manifest declares kind: app. |
| `mink.loadState(): string` | load, update | Reads up to 64 KiB of project state. |
| `mink.saveState(text: string)` | load, update, shutdown | Saves UTF-8 state for the project's persistence namespace. |
| `mink.setTextInput(enabled: bool)` | load, input, update | Enables or disables system text input. |
| `mink.setTextInputArea(x: int, y: int, w: int, h: int, cursor: int)` | load, input, update | Positions the input method candidate area in logical coordinates. |
| `mink.clipboardText(): string` | input | Reads up to 64 KiB of plain text from the clipboard. |
| `mink.setClipboardText(text: string): bool` | input | Writes UTF-8 plain text to the clipboard and returns whether it succeeded. |
| `mink.drawText(text: string, x: float, y: float, scale: int, r: int, g: int, b: int, a: int)` | draw | Draws one Unicode line at an integer scale from 1 to 8. |
| `mink.len(text: string): int` | All | Returns the UTF-8 byte count. |
| `mink.toFloat(value: int): float` | All | Converts an integer to a float. |
| `mink.toInt(value: float): int` | All | Truncates toward zero and checks the int64 range. |
| `mink.clear(r: int, g: int, b: int, a: int)` | draw | Clears the background with channels from 0 to 255. |
| `mink.fillRect(x: float, y: float, w: float, h: float, r: int, g: int, b: int, a: int)` | draw | Draws an alpha-blended rectangle. |
| `mink.readBytes(path: string): string` | Active | Reads a binary asset up to 1 MiB, preserving NUL and every byte value. |
| `mink.readText(path: string): string` | Active | Reads a UTF-8 resource from assets/, up to 1 MiB. |
| `mink.loadSvgTexture(path: string; width, height: int): Texture` | load, update | Rasterizes a self-contained UTF-8 SVG into a transparent texture at the requested size. |
| `mink.loadTexture(path: string): Texture` | load, update | Loads PNG, JPEG, still WebP, or 24- or 32-bit BI_RGB BMP from assets/. |
| `mink.freeTexture(texture: Texture)` | load, update, shutdown | Frees the texture and invalidates all copies of its handle. |
| `mink.textureWidth(texture: Texture): int` | Active | Original width in pixels. |
| `mink.textureHeight(texture: Texture): int` | Active | Original height in pixels. |
| `mink.drawTexture(texture: Texture, x: float, y: float, w: float, h: float)` | draw | Draws and scales the entire texture. |
| `mink.drawTextureRegion(texture: Texture, sx: int, sy: int, sw: int, sh: int, x: float, y: float, w: float, h: float)` | draw | Draws a source rectangle that fits inside the texture. |

### Project fonts

| API | Phase | Result |
| --- | --- | --- |
| `loadFont(path): Font` | load, update | Loads a single-face TTF or OTF asset under `assets/`. |
| `freeFont(font)` | load, update, shutdown | Releases the font and invalidates its handle. |
| `measureFont(font, text, pixels): float` | load, input, update, draw | Returns the logical width of one Unicode line. |
| `drawFont(font, text, x, y, pixels, r, g, b, a)` | draw | Draws one Unicode line with a project font and fallback for missing glyphs. |

A project can hold eight live fonts of up to 4 MiB each. Font sizes range from 8 to 96 logical pixels. The same input validation as `drawText` applies to the line and RGBA channels. Use `noFont` as a sentinel in application state. Calls with a zero or released handle raise a project error. The runtime releases remaining fonts when the project exits.

### Input and clipboard

Keys are physical SDL scancodes. NeoMink names `a` through `z`, `0` through `9`, `space`, `enter`, `escape`, `tab`, `backspace`, `delete`, `home`, `end`, and the four arrow keys. The API accepts names in either case. `keyPressed` and `keyReleased` describe transitions, and `keyRepeated` reports OS repeats while the key is held. Modifiers `shift`, `ctrl`, and `alt` are sampled with keyboard events.

Pointer coordinates are logical and letterbox-aware, with `-1.0` outside the window's active area. Button names are `left`, `middle`, and `right`. Press and release can both be true in the same frame. Focus loss or leaving the logical area releases held mouse buttons.

Text input is opt-in. Turn it on with `setTextInput(true)` for an active editor. `textEntered` delivers committed UTF-8 and `textEditing` delivers provisional input, including an empty string when composition ends. `setTextInputArea` takes an in-window logical rectangle with positive dimensions. Its last argument is the horizontal caret offset relative to the rectangle, from 0 to its width.

Use `clipboardText()` and `setClipboardText(text)` from an input callback, for instance after Ctrl+V or Ctrl+C. These methods work with plain UTF-8 without NUL and a maximum of 64 KiB. The read returns an empty string for absent, unavailable, oversized or invalid text. The write returns false if the input is invalid or the platform rejects it. An unsupported phase raises a diagnostic. A text field leaves its selection unchanged when a paste exceeds its limit or contains a line break.

### Rendering

Coordinates start at the upper left. Colors range from 0 to 255 per channel. Rectangles accept finite coordinates and dimensions in ±1,048,576, with nonnegative widths and heights. A zero-sided rectangle draws nothing. Clip rectangles use integer logical coordinates, positive dimensions, and fit inside the window. Each frame starts unclipped. The target-wide clear operation fills the entire target.

Pango draws single UTF-8 lines with up to 2048 bytes and without ASCII control characters. Scale is an integer from 1 to 8. `textCursorX` accepts a byte index on a code point boundary, including zero and the total byte length. `textIndexAt` maps back from logical X relative to the line origin. Both use the same font as `drawText`.

PNG textures decode to 8-bit RGBA and preserve transparency. JPEG inputs in RGB, YCbCr or grayscale decode to opaque RGB. EXIF orientation is ignored. Still WebP accepts lossless and lossy data with optional alpha. Animated WebP is rejected. Raster formats are limited to 4096 pixels per axis and are detected from their headers. SVG uses `mink.loadSvgTexture`, with a 256 KiB source limit and each output dimension between 1 and 4096 pixels. SVG documents are intended to be self-contained. Rendering produces a fixed-size texture, so load again at another resolution if needed. BMP textures use Windows BI_RGB, with 24 or 32 bits per pixel and at most 4096 pixels per axis. The runtime uses nearest-neighbor sampling, ignores the unused fourth BI_RGB byte, and limits each session to 256 textures and 128 MiB of RGBA accounting. Texture atlas source rectangles must fit within the texture. Releasing a handle revokes every copy of that handle. Remaining textures are freed at exit.

### Sprite sheets and animation

Import `mink_sprites` alongside `mink`. The module uses the existing texture handle and region drawing API.

| Operation | Behavior |
|---|---|
| `initSpriteSheet(texture, cellWidth, cellHeight)` | Creates a view of a live texture. Each dimension must be an exact multiple of the positive cell size. |
| `frameCount(sheet)` | Returns the number of cells. Frames start at zero and proceed left to right, then top to bottom. |
| `drawSprite(sheet, frame, x, y, w, h)` | Draws a cell in the draw callback at the specified destination rectangle. |
| `initSpriteAnimation(sheet, first, count, fps, looping = true)` | Creates a contiguous animation at 0.125–120 frames per second. Playback begins at the first frame. |
| `advance(animation, dt)` | Advances playback using a delta in seconds from 0 to 60. Accepts the time supplied by `update`. |
| `currentFrame(animation)` | Returns the frame index to pass to `drawSprite`. |
| `finished(animation)` | Returns true once a one-shot animation has spent its allotted time on the last frame. A finished animation holds that frame. |
| `restart(animation)` | Clears elapsed time and returns to the first frame. |

Call `mink.freeTexture` when all sheets using the texture are done. Sheets borrow the handle and do not allocate or free textures.

### Tile maps

Import `mink_tiles` with `mink` and `mink_sprites`. Maps use rectangular comma-separated rows. Tile IDs match zero-based sheet frames. Use `-1` for an empty cell. Tile size is 1–256 logical pixels and CSV resource limits apply.

| Operation | Behavior |
|---|---|
| `parseTileMap(csv, sheet, tileSize, solidFrames = [])` | Builds a map and marks cells whose frame is listed as solid. Asserts on invalid CSV, tile IDs or dimensions. |
| `loadTileMap(path, sheet, tileSize, solidFrames = [])` | Reads the same format from the project's assets. |
| `tileColumns(map)`, `tileRows(map)` | Return the grid dimensions. |
| `tileAt(map, column, row)` | Returns the frame or `emptyTile` for empty and out-of-range cells. |
| `blocked(map, x, y, w, h)` | Tests a proposed rectangle in map coordinates. Touching a solid edge is allowed. Overlap, invalid rectangles and positions outside the map are blocked. |
| `drawTileMap(map, sheet, cameraX = 0.0, cameraY = 0.0)` | Draws nonempty cells visible on the canvas. Camera offsets are in map pixels. Use the sheet whose frames the map references. |

Use the tile-world movement function below when moving a rectangle across multiple cells.

| World operation | Behavior |
|---|---|
| `initTileWorld(layers)` | Combines one to eight loaded tile maps with matching rows, columns and tile sizes. |
| `layerCount(world)` | Returns the number of layers. |
| `blocked(world, x, y, w, h)` | Reports whether a rectangle is blocked by any layer or the world boundary. |
| `moveTileRect(world, x, y, w, h, dx, dy)` | Sweeps the rectangle along X and then Y. Returns `x`, `y`, `hitX` and `hitY`. It stops at solid cells or world edges. If the initial rectangle is blocked it stays put. Each requested delta must be between ±1,048,576 logical pixels. |
| `followTileCamera(world, focusX, focusY, viewWidth, viewHeight)` | Centers on a point within the world and clamps the resulting offset to its edges. If the world is smaller than the viewport on an axis, that offset is zero. |
| `drawTileLayer(world, layer, sheet, camera)` | Draws visible tiles in a zero-based layer. Draw layers and actors in the order they should appear. The camera exposes `x` and `y` offsets for drawing actors. |

### Trigger zones

Import `mink_zones` to detect when an actor enters or exits a named rectangle. The CSV header is `id,x,y,w,h`. Supply up to 128 rows with unique IDs of 1–32 lowercase letters, digits or hyphens, starting with a letter. Positions are nonnegative integers and sizes are positive. Right and bottom edges may reach 1,048,576 logical pixels.

| Operation | Behavior |
|---|---|
| `parseZones(csv)`, `loadZones(path)` | Read zones in CSV order. The latter reads a project text asset. Invalid rows raise an assertion. |
| `zoneCount(map)`, `zoneAt(map, index)` | Inspect zone geometry and IDs. Indices start at zero. |
| `initZoneTracker(map)` | Starts independent tracking for one actor. |
| `sampleZones(tracker, x, y, w, h)` | Returns `zoneEntered` and `zoneExited` transitions in CSV order. Rectangles that only touch an edge are outside. Repeated samples in the same zone emit no additional entry. |
| `resetZones(tracker)` | Clears tracked membership. The next sample can emit entries again. |

Sample the actor after movement. The test uses overlap at the sampled position, so crossing an entire zone between samples does not emit an event.

### Timed runs

Import `mink_timing` alongside `mink`. Start a `RunTimer` with `startRun`, advance it with `advanceRun(timer, dt)` in update, and freeze it with `stopRun`. `runMillis` returns elapsed milliseconds, capped at 24 hours. `formatRunTime` displays minutes, seconds and hundredths.

`loadTimeRecord` returns the saved time or zero for missing or unrecognized data. `saveTimeRecord(milliseconds)` writes one positive time to the project's state slot using the versioned `mink-time-v1` format. Use these helpers when the entire state slot is reserved for the time record.

### Ghost replays

Import `mink_replay` for a position track tied to a timed run. Use `recordReplayPoint(track, ms, x, y)` to record from time zero, and use `final = true` to include the precise finish sample. Samples are quantized to quarter pixels. Intermediate points are recorded at least 50 ms apart. `replayPointCount(track)` reports the number of stored samples, and `positionAt(track, ms)` interpolates the position for a nonempty track. It clamps time to the first or last sample.

`loadReplayRecord` and `saveReplayRecord` use the project's state slot. A record contains `time` in milliseconds and a `track`. Old time-only records remain readable, with an empty track. Save falls back to a time-only record when the track exceeds 1,200 samples or lacks a finish sample. The track stores positions for display and does not reproduce input or interactions.

Call `formatReplayRecord(record)` to serialize a record without writing project state. Pair it with `parseReplayRecord(text)` to store multiple independent records inside a single project state value. An absent record formats as an empty string.

### Tile-world minimaps

Import `mink_minimap` alongside `mink_tiles`. The minimap snapshots solid cells, including solid cells on any layer. For large worlds it aggregates blocks into a grid of at most 48 columns and 32 rows. Call initialization again if the world changes.

| Operation | Behavior |
|---|---|
| `worldColumns(world)`, `worldRows(world)`, `worldTileSize(world)` | Return the tile-world dimensions. |
| `tileSolid(world, column, row)` | Tests a cell across all layers. Out-of-range cells are solid. |
| `initMinimap(world)` | Builds the terrain overview once. |
| `fitMinimap(map, x, y, w, h)` | Fits the overview into a screen rectangle and preserves its aspect ratio. |
| `drawMinimap(map, view, ground, solid)` | Draws the terrain with optional RGBA colors. |
| `projectMinimapRect(view, x, y, w, h)` | Clips and converts a world rectangle into screen coordinates. A fully outside rectangle has zero size. |

### Native text-file dialog

`mink.openTextDialog(): TextDialogResult` runs from `update` in application projects on Linux. It opens Zenity and waits for the user's selection. The result reports `textOpened`, `textCancelled` or `textUnavailable`. A successful result contains up to 64 KiB of UTF-8 text, with an optional BOM removed. Empty files are valid. The guest receives the contents of the selected regular file. Read errors, unavailable Zenity and invalid text report `textUnavailable`. The dialog does not grant access to other files.

### Native text export

`mink.saveTextDialog(text): TextSaveStatus` runs from `update` in Linux application projects. Zenity lets the user choose a new file. The runtime accepts up to 64 KiB of UTF-8 without NUL and returns `textSaved`, `textSaveCancelled`, `textSaveUnavailable` or `textDestinationExists`. Export publishes the complete file in one step and requires a filesystem that supports hard links. Existing destinations are preserved.

### Multiline text control

`initTextArea(box, value)` creates a multiline control from text separated by newlines. Reuse `text`, `insert`, `preview`, `composing` and `syncInputArea` as with a text field. Use `drawArea(control, focused)` in `draw` and `startPointer(x, y)` for clicks. Pass `editKey(key, shift, control)` key events to split or join lines, navigate, and use clipboard shortcuts. Clipboard access requires a keyboard callback.

Each control holds up to 128 lines of up to 128 UTF-8 bytes each. Insertions that would exceed either limit are rejected as a unit. Paste normalizes CRLF and CR to LF. Selection and copy/cut apply to the active line. The edit viewport follows the caret.

### Gamepad input

| API | Phase | Result |
|---|---|---|
| `mink.gamepadConnected(slot = 1): bool` | update, draw | True while a device is assigned to the slot. |
| `mink.gamepadDown(button, slot = 1): bool` | update, draw | Current button state. |
| `mink.gamepadPressed(button, slot = 1): bool` | update, draw | Button changed from up to down since the previous sample. |
| `mink.gamepadReleased(button, slot = 1): bool` | update, draw | Button changed from down to up since the previous sample. |
| `mink.gamepadAxis(axis, slot = 1): float` | update, draw | Stick value in -1 to 1 or trigger value in 0 to 1. |

Slots are numbered 1 through 4 and remain stable while their devices are connected. SDL supplies controller mappings. Button names are `south`, `east`, `west`, `north`, `back`, `guide`, `start`, `leftstick`, `rightstick`, `leftshoulder`, `rightshoulder`, `dpadup`, `dpaddown`, `dpadleft` and `dpadright`. Axes are `leftx`, `lefty`, `rightx`, `righty`, `lefttrigger` and `righttrigger`. Names ignore ASCII case. Invalid names or slot numbers raise a project error.

Input is sampled once per frame. Taps shorter than that interval can be missed. Disconnected slots and unfocused windows report neutral controls, with held buttons reporting a release once when they become neutral. Stick down is positive Y. Stick values have no automatic dead zone.

### Audio

Sound handles identify loaded clips. Voice handles identify individual playbacks of a clip. Both types support equality and have a zero sentinel, `noSound` or `noVoice`.

| API | Phase | Behavior |
|---|---|---|
| `loadSound(path): Sound` | load, update | Reads a WAV, MP3, Ogg Vorbis or native FLAC asset relative to `assets/`. |
| `freeSound(sound)` | load, update, shutdown | Releases the clip. Previously queued voices continue independently. A stale handle is an error. |
| `playSound(sound, volume = 1.0): Voice` | load, input, update | Starts one playback. Returns `noVoice` if the device is unavailable or the voice count or queued memory has reached its limit. Passing a stale sound is an error. |
| `voicePlaying(voice): bool` | active, shutdown | Reports whether the stream still has audio queued or available, including paused voices. |
| `voicePaused(voice): bool` | active, shutdown | Returns true for a live paused voice. |
| `pauseVoice(voice): bool`, `resumeVoice(voice): bool` | load, input, update | Pause or continue a live voice without discarding queued samples. Return false for stale voices or device errors. |
| `setVoiceVolume(voice, volume): bool` | load, input, update | Adjusts the gain of an active voice and returns false for a stale voice or a device error. |
| `stopVoice(voice)` | load, input, update, shutdown | Stops one voice. A stale or zero handle has no effect. |

Volumes are finite values from 0.0 to 1.0. WAV assets must contain signed 16-bit PCM, one or two channels, and a sample rate from 8 to 96 kHz. MP3 accepts mono or stereo MPEG Layer III decoded to 16-bit PCM. Ogg Vorbis accepts a single mono or stereo Vorbis stream. Native FLAC accepts mono or stereo at 8–96 kHz with 8–24 bits per sample. Both codecs decode to 16-bit PCM for playback, so higher FLAC bit depths are reduced. Limits are 2 MiB per input file, 16 MiB decoded per clip, 32 loaded clips and 32 MiB total stored samples. Up to 16 simultaneous voices share a separate 32 MiB queued-data budget. NeoMink opens the playback device on demand and releases audio resources when the project exits.

### Input actions

Import `mink_input` to share game logic between a keyboard and gamepad. The CSV header is `action,source,control`. Actions may have several bindings. Names start with a lowercase letter and use up to 32 letters, digits or hyphens. The limits are 64 actions and 256 bindings.

| Source | Control |
|---|---|
| `key` | A lowercase key name such as `left`, `a` or `escape`. |
| `button` | A gamepad button such as `dpadleft` or `south`. |
| `axis` | An axis plus a direction, for example `leftx-` or `lefty+`. Triggers use `+`. |

Load the map with `loadActions(path)` or `parseActions(csv)`. Inspect it with `actionCount(map)` and `hasAction(map, name)`. Call `updateActions(map, slot = 1, deadzone = 0.2)` once per `update` before querying. Each action takes the highest strength among its bindings. `actionValue` returns 0–1, `actionDown` tests for positive strength, and `actionPressed` and `actionReleased` report transitions between sampled frames. Unknown actions return zero or false. A disconnected gamepad contributes zero.

`actionAxisValue(value, deadzone)` converts a directed axis in [-1, 1] to an analog strength in [0, 1]. Values at or below the deadzone give zero. The remaining range is rescaled up to one.

### CSV tables

Import `mink_csv` and use `parseCsv(source, delimiter = ','): CsvTable`. It accepts valid UTF-8 with an optional BOM, fields in double quotes, doubled quotes, and record separators LF, CRLF or CR. Comma, semicolon and tab are supported separators. Line breaks inside quoted fields stay in the returned string. Rows have a consistent column count, and the first row is retained like any other.

Check `table.ok()` before reading. On failure the table is empty and exposes `table.error` and `table.errorOffset`, a zero-based byte offset in the source. `rowCount()` and `columnCount()` describe the table. `cell(row, column, fallback = "")` uses zero-based indexes and returns the fallback outside the table.

Limits are 1 MiB of input, 4096 rows, 64 columns, 65,536 total cells and 64 KiB per decoded field.

### JSON resources

| API | Phase | Behavior |
|---|---|---|
| `mink.loadJson(path): JsonDocument` | load, update | Loads a project JSON file from `assets/`. |
| `mink.freeJson(document)` | load, update, shutdown | Frees the document. Future queries on that handle fail. |
| `mink.jsonKind(document, pointer = ""): JsonValueKind` | active | Distinguishes missing, null, boolean, integer, number, text, array and object. |
| `mink.jsonSize(document, pointer = ""): int` | active | Counts immediate children of an array or object. Returns -1 for other values. |
| `mink.jsonString(document, pointer, fallback = "")`, `mink.jsonInt(document, pointer, fallback = 0)`, `mink.jsonFloat(document, pointer, fallback = 0.0)`, `mink.jsonBool(document, pointer, fallback = false)` | active | Read a typed scalar or return the fallback. The float accessor also accepts integers. |

A JSON Pointer starts at the root with the empty string. For nested data use paths such as `/tasks/0/title`. Encode a literal tilde as `~0` and a slash in a key as `~1`. Pointer size is limited to 1024 bytes. Invalid pointer syntax and stale document handles raise a project error.

The runtime accepts up to 64 KiB per JSON asset, 64 levels of nesting and 16 live documents. JSON resources are read-only. Integers outside the supported signed 64-bit range and non-finite numbers are rejected.

### Binary asset reader

Import `mink_assets` to decode bytes in project code. Create a reader with `initAssetReader(data)`. `position()` and `remaining()` return byte counts. `seek(offset)` accepts offsets from zero through the end of the buffer. `readChunk(count, value)` reads a raw slice. `readU8(value)`, `readU16(value, order)` and `readU32(value, order)` read unsigned integers into an `int` on the supported 64-bit runtime. Multi-byte reads default to `littleEndian` and accept `bigEndian`.

Seek and read operations return false if the requested range is outside the buffer. Failed operations leave the cursor and output unchanged. Successful reads advance the cursor.

### Resources and state

Pass asset paths relative to `assets/`. Paths are ASCII segments, with no absolute paths, backslashes, or dot segments. Text assets are UTF-8 without BOM or NUL and at most 1 MiB. Project state is UTF-8 without NUL, at most 64 KiB, and is atomically replaced under the project's persistence namespace. Apps use the manifest ID. Games with `persistentState: true` use `game.<id>`. On Linux the state root is `$XDG_DATA_HOME/neomink/state`, or `~/.local/share/neomink/state` by default. A missing state file reads as an empty string.

## UI module

Import `mink_ui` for the built-in controls. The previous `neomink_ui` and `neoferret_ui` imports remain available.

Import `mink_ui`. Initialize controls in `load` so the window and text geometry are available.

| Symbol | Use |
|---|---|
| `Bounds`, `Color` | An integer rectangle tuple and an RGB tuple. |
| `verticalStack(box, gap)`, `stack.takeRow(height)` | Allocate equal-width rows top to bottom with a fixed gap. A row must be positive and fit in the supplied bounds. |
| `initButton(box, caption)` | Measure a reusable button. Query `clicked` in update and call `drawButton(button, focused, primary)` during draw. |
| `initTextField(box, value, limit)` | Create a one-line editor with a limit clamped to 1–128 UTF-8 bytes and an initial value. Fetch its value with `field.text()`. |
| `field.insert(value)`, `field.editKey(key, shift, control)` | Replace the selection or use keyboard editing. Both report whether the field changed. |
| `field.selectedText()`, `field.clipboardKey(key)` | Read the current selection or handle a clipboard shortcut. Call the shortcut helper in a keyboard callback. |
| `field.preview(value)`, `field.composing()`, `field.endInteraction()` | Update IME composition, test whether it's active, or clear composition and pointer interaction on a view change. |
| `field.startPointer(x)`, `field.movePointer(x)`, `field.stopPointer()` | Place the caret or select by dragging. `field.syncInputArea()` updates the candidate position. |
| `field.drawField(focused)`, `field.drawComposition(x, y)` | Draw an editor with scrolling and clipping, or its current composition preview. |
| `nextFocus(current, count, backwards)` | Wrap an index around a row of focusable controls. |
| `initMenuList(bounds, captions, rowHeight, gap)` | Builds a vertical menu with 1–16 buttons and selects the first item. The bounds must fit the rows and gaps. |
| `menuSelection(menu)` | Returns the selected zero-based index, or -1 for an uninitialized menu. |
| `setMenuCaption(menu, index, caption)` | Updates a zero-based item's label and centers the text while retaining focus. |
| `moveMenu(menu, backwards = false)` | Moves focus, wrapping at either end. |
| `clickMenu(menu)` | Selects the clicked item and returns its index. Returns -1 when no item was clicked. |
| `drawMenu(menu)` | Draws the menu with its focused item highlighted. |
| `area(box, color)`, `label(text, x, y, scale, color)` | Draw a solid area or a text label. |

Field navigation and deletion work by Unicode code point. Selection painting assumes a single left-to-right run. See [Note Desk](../examples/note-desk/main.nim) for putting editing and preview views together.

## Project and package formats

The root contains `main.nim` and may contain a `neomink.json` manifest, modules and `assets/`. A manifest has a 16 KiB limit. Example:

```json
{
  "neomink": "0.1.0",
  "kind": "app",
  "id": "my-notes",
  "version": "1.0.0",
  "title": "My Notes",
  "width": 640,
  "height": 360
}
```

The required fields in a present manifest are the schema key, title, width, and height. If present, `kind` is `app` or `game`. Apps and games that opt into `persistentState: true` must use a 1–64 character lowercase ASCII ID made of letters, digits and hyphens, with an alphanumeric first and last character. Titles are 1–120 UTF-8 bytes with no ASCII controls. Each window dimension is 1–4096. A manifestless project opens as an 800×450 game.

`pack` emits a deterministic `.mink` package. It starts with `NEOMINK1` and stores a ZIP with sorted entries and fixed timestamps. Files are stored without compression and `.git` and `.vscode` folders are omitted. Packages have at most 4096 entries, 64 MiB per file and 256 MiB in total on disk and expanded. Verification checks entry paths, limits and CRCs. Execution prepares a private temporary folder. Old package signatures and the older project manifest and import names remain readable for compatibility.

## Installed commands

| Command | Effect |
|---|---|
| `mink` | Opens the NeoMink launcher. |
| `mink <folder-or-package>` | Asks for confirmation in the graphical session and opens the project. |
| `mink run --trusted <folder-or-package>` | Runs a trusted project without the graphical confirmation. |
| `mink new [--app \| --template NAME] <folder>` | Creates a project from `game`, `app`, `targets` or `pages`. The default is `game`, and `--app` selects `app`. |
| `mink new --list-templates` | Lists the template names accepted by `--template`. |
| `mink pack <folder> [-o <file.mink>]` | Creates a new package outside the project. Existing destinations are protected. |
| `mink verify <file.mink>` | Validates format and resources without running code. |
| `mink export <folder-or-package> -o <new-file.zip>` | Validates and exports a project with the installed Linux runtime as a portable ZIP. |
| `mink build <project> -o <destination>` | Builds a standalone directory, ZIP or Ubuntu amd64 Debian package. Run `mink build --help` for name, ID, icon and Debian version options. |
| `mink check [--json] <folder-or-package>` | Checks project layout and runtime manifest rules. Packages also receive integrity and CRC checks. The command does not load guest code. |
| `mink info <folder-or-package>` | Reports project or package metadata as JSON. |
| `mink run --trusted [--timeout SECONDS] [--memory-mib MIB] <project>` | Runs a trusted project in a supervised process group. Optional limits cap wall time and virtual address space. |
| `mink run --trusted --isolated <project>` | Runs a trusted project with a private Wayland compositor and temporary state. Accepts the regular worker limits. |
| `mink --isolated [<project>]` | Opens the project with confirmation or starts the launcher in isolated mode. |
| `mink smoke --trusted [--windowed] [--timeout SECONDS] <project>` | Runs a headless test of a trusted project using Bubblewrap, a read-only project snapshot and temporary state. |
| `mink doctor [--json] [--project PATH] [--sandbox]` | Checks the runtime installation, optionally validates a project or package, and can check headless Bubblewrap startup without loading guest code. |
| `mink verify-export [--json] <file.zip>` | Checks a portable ZIP, the project SHA-256, and the packaged manifest without running its contents. |
| `mink extract-export [--json] <file.zip> -o <new-directory>` | Verifies a portable export and extracts it to a new directory with executable permissions restored. |
| `mink versions [--json]` | Lists usable and unavailable installations and identifies the active version. JSON includes an `unavailable` list with diagnostics. |
| `mink use <installed-version\|--latest>` | Switches future launches to the requested version or to the newest usable installation. |
| `mink rollback` | Switches future launches to the newest usable installation older than the active version. Returns status 3 if none qualifies. |
| `mink --version`, `mink --help` | Reports the version or command usage. |

Exit codes are 0 for success, 2 for command usage, 3 for a project or package error, 4 for compilation or callback signatures, 5 for guest/API errors, and 6 for platform and runtime setup errors. Located Nim diagnostics use `path(line, column)` and are recognized by the VS Code problem matcher.

See the [extension instructions](../extensions/vscode/README.md), [programming guide](programming-guide.md), and [roadmap](roadmap.md).

On a Wayland session with Weston installed, `mink smoke --trusted --windowed <project>` runs the smoke test in a nested compositor. It retains a read-only project snapshot, private network and temporary state. Requires a project you trust.

The installed launcher accepts `main.nim` directly as a project operand. It resolves the parent directory as the project root. Other Nim files remain modules. The default `new` template needs only `main.nim`.
