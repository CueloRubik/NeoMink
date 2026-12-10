import mink

var highContrast = false
var dirty = false

proc configure*() =
  mink.setApplicationId("neomink-preference-lesson")
  mink.setPersistentState(true)

proc load*() =
  highContrast = mink.loadState() == "high"

proc keyPressed*(key: string) =
  if key == "space":
    highContrast = not highContrast
    dirty = true

proc update*(dt: float) =
  if dirty:
    mink.saveState(if highContrast: "high" else: "normal")
    dirty = false

proc draw*() =
  let bg = if highContrast: 0 else: 35
  mink.clear(bg, bg, bg, 255)
  let mode = if highContrast: "High contrast" else: "Normal contrast"
  mink.drawText(mode, 90, 110, 2, 255, 255, 255, 255)
