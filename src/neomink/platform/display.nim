import std/[math, os]

const bridgeDir = currentSourcePath().parentDir
{.compile: "sdl_bridge.c".}
{.compile: "text_linux.c".}
{.compile: "home_linux.c".}
{.compile: "file_dialog_linux.c".}
{.passL: "-Wl,-l:libpangocairo-1.0.so.0 -Wl,-l:libpango-1.0.so.0 -Wl,-l:libpangoft2-1.0.so.0 -Wl,-l:libcairo.so.2 -Wl,-l:libgobject-2.0.so.0 -lfontconfig".}
{.passC: "-I" & bridgeDir.quoteShell.}

type
  PickerKind* = enum projectFile, projectDirectory, openTextFile, saveTextFile, nimSourceFile, exportArchive, workspaceFile
  DisplayError* = object of CatchableError
  Display* {.importc: "NeoMinkDisplay", header: "sdl_bridge.h", incompleteStruct.} = object
  NativeFont* {.importc: "NeoMinkFont", header: "text_linux.h", incompleteStruct.} = object
  NativeTexture* {.importc: "SDL_Texture", header: "sdl_bridge.h", incompleteStruct.} = object
  MouseState* = enum
    mouseHeld, mouseBegan, mouseEnded
  Rgba* = array[4, cint]
  EventKind* = enum
    none, ignored, closing, focused, blurred, pressed, released, enteredText, editingText, repeated, droppedFile
  InputEvent* = tuple[kind: EventKind, value: string]

proc registerFont*(path: cstring): bool {.importc: "neomink_register_font", cdecl, header: "text_linux.h".}

proc loadNativeFont*(path, fallback: cstring): ptr NativeFont
  {.importc: "neomink_load_font", cdecl, header: "text_linux.h".}
proc nativeFontWidth(font: ptr NativeFont; text: cstring; pixels: cint; width: ptr cfloat): bool
  {.importc: "neomink_font_width", cdecl, header: "text_linux.h".}

{.push cdecl, header: "sdl_bridge.h".}
proc openNative(title: cstring; width, height: cint; resizable: bool): ptr Display {.importc: "neomink_open".}
proc workspaceSizeNative(display: ptr Display; w, h: ptr cint): bool {.importc: "neomink_workspace_size".}
proc setSmoothing*(display: ptr Display; enabled: bool) {.importc: "neomink_set_smoothing".}
proc smoothingActive*(display: ptr Display): bool {.importc: "neomink_smoothing_active".}
proc beginFrameNative(display: ptr Display): bool {.importc: "neomink_begin_frame".}
proc resolveFrameNative(display: ptr Display): bool {.importc: "neomink_resolve_frame".}
proc circleNative(display: ptr Display; x, y, radius: cfloat; r, g, b, a: cint): bool
  {.importc: "neomink_circle".}
proc uiTextNative(display: ptr Display; text: cstring; x, y: cfloat; pixels: cint): bool
  {.importc: "neomink_ui_text".}
proc maximize*(display: ptr Display) {.importc: "neomink_maximize".}
proc setWindowIcon*(display: ptr Display; path: cstring) {.importc: "neomink_set_window_icon".}
proc close*(display: ptr Display) {.importc: "neomink_close".}
proc errorText(): cstring {.importc: "neomink_error".}
proc showNativeNotice(message: cstring; error: bool): bool {.importc: "neomink_notice".}
proc confirmNative(message, action: cstring): cint {.importc: "neomink_confirm".}
proc homeNative(path: ptr cstring; version, icon: cstring; recent: cstringArray; count: cint): cint {.importc: "neomink_home".}
proc templatePromptNative(labels: cstringArray; count: cint): cint {.importc: "neomink_template_prompt".}
proc pathPromptNative(path: ptr cstring; title, hint: cstring): cint {.importc: "neomink_path_prompt".}
proc textPromptNative(path: ptr cstring; title, hint: cstring; allowEmpty: bool): cint
  {.importc: "neomink_text_prompt".}
proc freeNativePath(path: cstring) {.importc: "neomink_free_path".}
proc enableProjectDrop*(display: ptr Display) {.importc: "neomink_enable_project_drop".}
proc nextNative(display: ptr Display; value: ptr cstring): cint {.importc: "neomink_next_event".}
proc textInputNative(display: ptr Display; enabled: bool): bool {.importc: "neomink_text_input".}
proc inputAreaNative(display: ptr Display; x, y, w, h, cursor: cint): bool {.importc: "neomink_text_input_area".}
proc modifiers*(display: ptr Display): cuint {.importc: "neomink_modifiers".}
proc clipNative(display: ptr Display; x, y, w, h: cint): bool {.importc: "neomink_clip".}
proc unclipNative(display: ptr Display): bool {.importc: "neomink_unclip".}
proc cursorNative(text: cstring; scale, index: cint; x: ptr cfloat): bool {.importc: "neomink_cursor_x".}
proc indexNative(text: cstring; scale: cint; x: cfloat; index: ptr cint): bool {.importc: "neomink_index_at".}
proc clipboardNative(): cstring {.importc: "neomink_clipboard_text".}
proc setClipboardNative(text: cstring): bool {.importc: "neomink_set_clipboard_text".}
proc hasFocus*(display: ptr Display): bool {.importc: "neomink_focused".}
proc setColor(display: ptr Display; r, g, b, a: cint): bool {.importc: "neomink_color".}
proc clearNative(display: ptr Display): bool {.importc: "neomink_clear".}
proc fillNative(display: ptr Display; x, y, w, h: cfloat): bool {.importc: "neomink_fill".}
proc presentNative(display: ptr Display): bool {.importc: "neomink_present".}
proc createTexture(display: ptr Display; w, h: cint; rgb: pointer): ptr NativeTexture {.importc: "neomink_texture".}
proc createTextureRgba(display: ptr Display; w, h: cint; rgba: pointer): ptr NativeTexture {.importc: "neomink_texture_rgba".}
proc textureFilter(texture: ptr NativeTexture; linear: bool): bool {.importc: "neomink_texture_filter".}
proc destroy*(texture: ptr NativeTexture) {.importc: "neomink_texture_destroy".}
proc drawNative(display: ptr Display; texture: ptr NativeTexture; source: ptr cfloat; x, y, w, h: cfloat): bool {.importc: "neomink_texture_draw".}
proc beginInput*(display: ptr Display) {.importc: "neomink_begin_input".}
proc wheelX*(display: ptr Display): cfloat {.importc: "neomink_wheel_x".}
proc wheelY*(display: ptr Display): cfloat {.importc: "neomink_wheel_y".}
proc getPointer(display: ptr Display; x, y: ptr cfloat): bool {.importc: "neomink_pointer".}
proc getMouseButtons(display: ptr Display; state: cint): cuint {.importc: "neomink_mouse_buttons".}
proc drawTextNative(display: ptr Display; text: cstring; x, y: cfloat; scale: cint): bool
  {.importc: "neomink_text".}
proc drawCodeNative(display: ptr Display; text: cstring; x, y: cfloat; pixels: cint): bool
  {.importc: "neomink_code_text".}
proc destroyFont*(display: ptr Display; face: ptr NativeFont)
  {.importc: "neomink_display_free_font".}
proc drawFontNative(display: ptr Display; face: ptr NativeFont; text: cstring;
                    x, y: cfloat; pixels: cint): bool {.importc: "neomink_font_text".}
{.pop.}

proc require(ok: bool) =
  if not ok:
    raise newException(DisplayError, $errorText())

proc openDisplay*(title: string; width, height: int; resizable: bool): ptr Display =
  result = openNative(title.cstring, width.cint, height.cint, resizable)
  require(result != nil)

proc workspaceSize*(display: ptr Display): tuple[width, height: int] =
  var w, h: cint
  require workspaceSizeNative(display, addr w, addr h)
  (int(w), int(h))

proc beginFrame*(display: ptr Display) =
  require beginFrameNative(display)

proc resolveFrame*(display: ptr Display) =
  require resolveFrameNative(display)

proc fillCircle*(display: ptr Display; x, y, radius: float; color: Rgba) =
  require circleNative(display, x.cfloat, y.cfloat, radius.cfloat, color[0], color[1], color[2], color[3])

proc showNotice*(message: string; error = false) =
  require showNativeNotice(message.cstring, error)

proc confirmRun*(message: string): bool =
  let choice = confirmNative(message.cstring, "Run")
  require(choice >= 0)
  choice == 1

proc confirmDelete*(message: string): bool =
  let choice = confirmNative(message.cstring, "Delete")
  require(choice >= 0)
  choice == 1

proc confirmDiscard*(message: string): bool =
  let choice = confirmNative(message.cstring, "Discard changes")
  require(choice >= 0)
  choice == 1

proc chooseProject*(version, icon: string; recent: openArray[string]): string =
  var path: cstring
  let labels = allocCStringArray(recent)
  defer: deallocCStringArray(labels)
  let status = homeNative(addr path, version.cstring, icon.cstring, labels, cint(recent.len))
  require(status >= 0)
  if status == 1:
    defer: freeNativePath(path)
    result = $path

proc chooseTemplate*(labels: openArray[string]): int =
  let native = allocCStringArray(labels)
  defer: deallocCStringArray(native)
  let choice = templatePromptNative(native, cint(labels.len))
  require(choice >= 0)
  int(choice)

proc portalPath(mode: cint; path: ptr cstring): cint {.importc: "neomink_portal_path", cdecl.}

proc promptProjectPath*(folder: bool): string =
  let title = if folder: "Open project folder" else: "Open project file"
  let hint = if folder: "Enter the project folder path" else: "Enter the path to a package or main.nim"
  var path: cstring
  let status = pathPromptNative(addr path, title.cstring, hint.cstring)
  require(status >= 0)
  if status == 1:
    defer: freeNativePath(path)
    result = $path

proc nextEvent*(display: ptr Display): InputEvent =
  var value: cstring
  result.kind = EventKind(nextNative(display, addr value))
  if value != nil:
    result.value = $value

proc setTextInput*(display: ptr Display; enabled: bool) =
  require textInputNative(display, enabled)

proc setTextInputArea*(display: ptr Display; x, y, w, h, cursor: cint) =
  require inputAreaNative(display, x, y, w, h, cursor)

proc setClip*(display: ptr Display; x, y, w, h: int) =
  require clipNative(display, cint(x), cint(y), cint(w), cint(h))

proc resetClip*(display: ptr Display) =
  require unclipNative(display)

proc textCursorX*(text: string; scale, index: int): float =
  var x: cfloat
  require cursorNative(text.cstring, cint(scale), cint(index), addr x)
  float(x)

proc textIndexAt*(text: string; scale: int; x: float): int =
  var index: cint
  require indexNative(text.cstring, cint(scale), cfloat(x), addr index)
  int(index)

proc clipboardText*(limit: int): string =
  let native = clipboardNative()
  if native == nil: return ""
  defer: freeNativePath(native)
  var size = 0
  while size < limit and native[size] != '\0':
    inc size
  if native[size] == '\0':
    result = $native

proc setClipboardText*(text: string): bool =
  setClipboardNative(text.cstring)

proc clear*(display: ptr Display; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require clearNative(display)

proc fill*(display: ptr Display; rect: array[4, cfloat]; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require fillNative(display, rect[0], rect[1], rect[2], rect[3])

proc roundedRect*(display: ptr Display; x, y, w, h, radius: int; color: Rgba) =
  if w <= 0 or h <= 0: return
  let r = min(radius, min(w, h) div 2)
  template rect(dx, dy, dw, dh: untyped; tint: Rgba) =
    display.fill([(dx).cfloat, (dy).cfloat, (dw).cfloat, (dh).cfloat], tint)
  if h > 2 * r: rect(x, y + r, w, h - 2 * r, color)
  for row in 0..<r:
    let dy = r.float - row.float - 0.5
    let inset = r.float - sqrt((r * r).float - dy * dy)
    let whole = int(ceil(inset))
    var edge = color
    edge[3] = cint(color[3].float * (whole.float - inset))
    for yy in [y + row, y + h - 1 - row]:
      if w > whole * 2: rect(x + whole, yy, w - whole * 2, 1, color)
      if edge[3] > 0:
        rect(x + whole - 1, yy, 1, 1, edge)
        rect(x + w - whole, yy, 1, 1, edge)

proc strokeNative(display: ptr Display; x, y, x2, y2, width: cfloat; r, g, b, a: cint): bool
  {.importc: "neomink_stroke", cdecl, header: "sdl_bridge.h".}

proc strokeLine*(display: ptr Display; x, y, x2, y2, width: float; color: Rgba) =
  require strokeNative(display, x.cfloat, y.cfloat, x2.cfloat, y2.cfloat, width.cfloat,
                       color[0], color[1], color[2], color[3])

proc present*(display: ptr Display) =
  require presentNative(display)

proc uploadTexture*(display: ptr Display; width, height: int; pixels: string; hasAlpha: bool): ptr NativeTexture =
  let data = unsafeAddr pixels[0]
  if hasAlpha:
    result = createTextureRgba(display, cint(width), cint(height), data)
  else:
    result = createTexture(display, cint(width), cint(height), data)
  require(result != nil)

proc setTextureFilter*(texture: ptr NativeTexture; linear: bool) =
  require textureFilter(texture, linear)

proc drawTexture*(display: ptr Display; texture: ptr NativeTexture; rect: array[4, cfloat]; source: ptr cfloat = nil) =
  require drawNative(display, texture, source, rect[0], rect[1], rect[2], rect[3])

proc pointer*(display: ptr Display): tuple[inside: bool, x, y: float] =
  var x, y: cfloat
  result.inside = getPointer(display, addr x, addr y)
  result.x = float(x)
  result.y = float(y)

proc mouseButton*(display: ptr Display; state: MouseState; button: int): bool =
  (getMouseButtons(display, cint(ord(state))) and (1.cuint shl button)) != 0

proc drawText*(display: ptr Display; text: string; x, y: float; scale: int; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require drawTextNative(display, text.cstring, cfloat(x), cfloat(y), cint(scale))


proc drawUi*(display: ptr Display; text: string; x, y, pixels: int; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require uiTextNative(display, text.cstring, x.cfloat, y.cfloat, pixels.cint)

proc setCodeFont*(variant: cint) {.importc: "neomink_code_font", cdecl, header: "text_linux.h".}

proc codeCursorNative(text: cstring; pixels, index: cint; x: ptr cfloat): bool
  {.importc: "neomink_code_cursor", cdecl, header: "text_linux.h".}

proc codeCursorX*(text: string; index: int): float =
  var x: cfloat
  require codeCursorNative(text.cstring, 14, index.cint, addr x)
  x.float

proc drawCode*(display: ptr Display; text: string; x, y: int; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require drawCodeNative(display, text.cstring, x.cfloat, y.cfloat, 14)


proc promptText*(title, hint: string): string =
  var path: cstring
  let status = pathPromptNative(addr path, title.cstring, hint.cstring)
  require(status >= 0)
  if status == 1:
    defer: freeNativePath(path)
    result = $path

proc promptReplacement*(title, hint: string): tuple[accepted: bool, text: string] =
  var path: cstring
  let status = textPromptNative(addr path, title.cstring, hint.cstring, true)
  require(status >= 0)
  if status == 1:
    defer: freeNativePath(path)
    return (true, $path)

proc choosePath*(kind: PickerKind): string =
  var native: cstring
  case portalPath(cint(kind), addr native)
  of 1:
    defer: freeNativePath(native)
    $native
  of 0: ""
  else:
    case kind
    of projectFile, projectDirectory: promptProjectPath(kind == projectDirectory)
    of openTextFile: promptText("Open text file", "Enter the absolute path of a text file")
    of saveTextFile: promptText("Export text file", "Enter the absolute path of a new text file")
    of nimSourceFile: promptText("Open Nim source", "Enter the path of a .nim file in this project")
    of exportArchive: promptText("Export project", "Enter the path of a new .zip file")
    of workspaceFile: promptText("Open project file", "Enter a file path inside the project")

proc fontWidth*(font: ptr NativeFont; text: string; pixels: int): float =
  var width: cfloat
  require nativeFontWidth(font, text.cstring, pixels.cint, addr width)
  width.float

proc drawFont*(display: ptr Display; font: ptr NativeFont; text: string;
               x, y: float; pixels: int; color: Rgba) =
  require setColor(display, color[0], color[1], color[2], color[3])
  require drawFontNative(display, font, text.cstring, x.cfloat, y.cfloat, pixels.cint)
