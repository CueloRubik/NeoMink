import mink

const
  titles = ["Welcome", "Resources", "Next steps"]
  paths = ["welcome.txt", "resources.txt", "next.txt"]

var
  page = 0
  pages: array[3, string]

proc load*() =
  for i in 0 ..< paths.len:
    pages[i] = mink.readText(paths[i])

proc keyPressed*(key: string) =
  if key == "right":
    page = (page + 1) mod pages.len
  elif key == "left":
    page = (page + pages.len - 1) mod pages.len
  elif key == "escape":
    mink.quit()

proc draw*() =
  mink.clear(246, 241, 252, 255)
  mink.drawText(titles[page], 36.0, 44.0, 2, 63, 38, 97, 255)
  mink.drawText(pages[page], 36.0, 128.0, 1, 62, 51, 78, 255)
  mink.drawText($(page + 1) & " / 3", 36.0, 238.0, 1, 102, 67, 146, 255)
  mink.drawText("Left / Right to browse   Esc to close", 36.0, 298.0, 1, 82, 67, 102, 255)
