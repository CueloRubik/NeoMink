import mink

var sound = mink.noSound
var flash = 0.0

proc load*() =
  # Decode the sound once; clicks only play the reusable handle.
  sound = mink.loadSound("blip.wav")

proc update*(dt: float) =
  flash = max(0.0, flash - dt)
  if mink.mousePressed("left") and mink.mouseInside() and
      mink.mouseX() >= 300 and mink.mouseX() < 500 and
      mink.mouseY() >= 125 and mink.mouseY() < 325:
    discard mink.playSound(sound, 0.35)
    flash = 0.3

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # The flash provides the same hit feedback if audio is disabled.
  let red = if flash > 0: 228 else: 128
  mink.fillRect(300, 125, 200, 200, red, 182, 160, 255)
