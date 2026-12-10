import mink
import mink_ui

var menu: MenuList
var showGuide = false

proc load*() =
  menu = initMenuList((x: 90, y: 105, w: 210, h: 210), ["Mint", "Gold", "Blue"], 44, 8)

proc keyPressed*(key: string) =
  if key == "tab": menu.moveMenu(mink.modifierDown("shift"))
  elif key == "space": showGuide = not showGuide

proc update*(dt: float) =
  discard menu.clickMenu()

proc draw*() =
  mink.clear(27, 31, 36, 255)
  menu.drawMenu()
  let options = [(128, 182, 160), (228, 189, 121), (110, 164, 212)]
  let (r, g, b) = options[menu.menuSelection()]
  mink.fillRect(390, 102, 300, 215, r, g, b, 255)
  # Keep the toggle separate from the chosen swatch.
  if showGuide: mink.fillRect(535, 102, 4, 215, 27, 31, 36, 255)
