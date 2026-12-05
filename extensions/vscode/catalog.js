"use strict";

const api = {
  log: [["message: string"], "", "All", "Writes to stderr. Accepts up to 8192 bytes."],
  quit: [[], "", "Active", "Requests a normal shutdown after the current callback."],
  width: [[], "int", "All", "Logical window width."],
  height: [[], "int", "All", "Logical window height."],
  keyDown: [["key: string"], "bool", "Active", "Returns whether the physical key is held."],
  modifierDown: [["name: string"], "bool", "Active", "Returns Shift, Ctrl, or Alt from the last focused keyboard event."],
  textCursorX: [["text: string", "index: int", "scale: int"], "float", "Active", "Returns the logical cursor position at a UTF-8 boundary."],
  textIndexAt: [["text: string", "x: float", "scale: int"], "int", "Active", "Returns the closest UTF-8 byte offset at the given X position."],
  setDrawClip: [["x: int", "y: int", "w: int", "h: int"], "", "draw", "Clips subsequent drawing to the given rectangle."],
  resetDrawClip: [[], "", "draw", "Removes the drawing clip."],
  mouseInside: [[], "bool", "Active", "Returns whether the pointer is inside the focused logical area."],
  mouseX: [[], "float", "Active", "Logical X coordinate, or -1.0 outside the project area."],
  mouseY: [[], "float", "Active", "Logical Y coordinate, or -1.0 outside the project area."],
  mouseDown: [["button: string"], "bool", "Active", "Returns whether left, middle, or right is held."],
  mousePressed: [["button: string"], "bool", "Active", "Returns whether the button was pressed this frame."],
  mouseReleased: [["button: string"], "bool", "Active", "Returns whether the button was released this frame."],
  isApplication: [[], "bool", "All", "Returns whether the manifest declares kind: app."],
  loadState: [[], "string", "load, update", "Reads up to 64 KiB of application state."],
  saveState: [["text: string"], "", "load, update, shutdown", "Saves UTF-8 state for the application ID."],
  setTextInput: [["enabled: bool"], "", "load, input, update", "Enables or disables system text input."],
  setTextInputArea: [["x: int", "y: int", "w: int", "h: int", "cursor: int"], "", "load, input, update", "Positions the input method candidate area in logical coordinates."],
  clipboardText: [[], "string", "input", "Reads up to 64 KiB of plain text from the clipboard."],
  setClipboardText: [["text: string"], "bool", "input", "Writes UTF-8 plain text to the clipboard and returns whether it succeeded."],
  drawText: [["text: string","x: float","y: float","scale: int","r: int","g: int","b: int","a: int"], "", "draw", "Draws one Unicode line at an integer scale from 1 to 8."],
  len: [["text: string"], "int", "All", "Returns the UTF-8 byte count."],
  toFloat: [["value: int"], "float", "All", "Converts an integer to a float."],
  toInt: [["value: float"], "int", "All", "Truncates toward zero and checks the int64 range."],
  clear: [["r: int", "g: int", "b: int", "a: int"], "", "draw", "Clears the background with channels from 0 to 255."],
  fillRect: [["x: float","y: float","w: float","h: float","r: int","g: int","b: int","a: int"], "", "draw", "Draws an alpha-blended rectangle."],
  readBytes: [["path: string"], "string", "Active", "Reads an asset as raw bytes, up to 1 MiB."],
  readText: [["path: string"], "string", "Active", "Reads a UTF-8 resource from assets/, up to 1 MiB."],
  loadTexture: [["path: string"], "Texture", "load, update", "Loads PNG, JPEG, or BI_RGB BMP from assets/."],
  freeTexture: [["texture: Texture"], "", "load, update, shutdown", "Frees the texture and invalidates all copies of its handle."],
  textureWidth: [["texture: Texture"], "int", "Active", "Original width in pixels."],
  textureHeight: [["texture: Texture"], "int", "Active", "Original height in pixels."],
  drawTexture: [["texture: Texture","x: float","y: float","w: float","h: float"], "", "draw", "Draws and scales the entire texture."],
  mouseWheelX: [[], "float", "update, draw", "Returns horizontal scrolling for this frame."],
  mouseWheelY: [[], "float", "update, draw", "Returns vertical scrolling for this frame."],
  openTextDialog: [[], "TextDialogResult", "update", "Opens a text file chosen by the user."],
  saveTextDialog: [["text: string"], "TextSaveStatus", "update", "Exports UTF-8 text to a new file chosen by the user."],
  loadSound: [["path: string"], "Sound", "load, update", "Loads a PCM WAV or MP3 from assets/."],
  freeSound: [["sound: Sound"], "", "load, update, shutdown", "Frees a sound clip."],
  playSound: [["sound: Sound", "volume = 1.0"], "Voice", "load, input, update", "Starts one playback or returns noVoice."],
  pauseVoice: [["voice: Voice"], "bool", "load, input, update", "Pauses one voice without discarding its audio."],
  resumeVoice: [["voice: Voice"], "bool", "load, input, update", "Resumes one paused voice."],
  voicePaused: [["voice: Voice"], "bool", "Active, shutdown", "Checks whether a live voice is paused."],
  stopVoice: [["voice: Voice"], "", "load, input, update, shutdown", "Stops one playback."],
  voicePlaying: [["voice: Voice"], "bool", "Active, shutdown", "Checks whether a voice still has audio queued."],
  setVoiceVolume: [["voice: Voice", "volume: float"], "bool", "load, input, update", "Changes the gain of an active voice."],
  drawTextureRegion: [["texture: Texture","sx: int","sy: int","sw: int","sh: int","x: float","y: float","w: float","h: float"], "", "draw", "Draws a source rectangle that fits inside the texture."],
};

const callbacks = {
  load: ["", "Runs once after opening the window."],
  keyPressed: ["key: string", "Receives a physical key press without repeats."],
  keyRepeated: ["key: string", "Receives an auto-repeat for a held key with keyboard focus."],
  keyReleased: ["key: string", "Receives a key release or a release synthesized on focus loss."],
  textEntered: ["text: string", "Receives committed UTF-8 text from the system."],
  textEditing: ["text: string", "Receives uncommitted text from the input method."],
  update: ["dt: float", "Updates state. dt is in seconds."],
  draw: ["", "Draws before presenting the frame."],
  shutdown: ["", "Releases resources during a normal shutdown."],
};

const keys = [..."abcdefghijklmnopqrstuvwxyz0123456789","space","enter","escape","tab","backspace","delete","home","end","pageup","pagedown","left","right","up","down"];
const modifiers = ["shift","ctrl","alt"];
const mouseButtons = ["left","middle","right"];
const signature = (name, item) => `mink.${name}(${item[0].join(", ")})${item[1] ? ": " + item[1] : ""}`;

module.exports = {api, callbacks, keys, modifiers, mouseButtons, signature};
