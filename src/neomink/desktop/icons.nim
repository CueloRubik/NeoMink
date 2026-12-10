import std/math
import ../platform/display

type
  Icon* = enum homeIcon, playIcon, stopIcon, newIcon, folderIcon, fileIcon,
    saveIcon, searchIcon, reloadIcon, exportIcon, checkIcon, closeIcon,
    newFolderIcon, libraryIcon, buildIcon, settingsIcon, undoIcon, redoIcon

# Coordinates are logical vector units in a 24 × 24 view box.
type Point = tuple[x, y: float]

proc stroke(display: ptr Display; cx, cy: int; scale: float; tint: Rgba;
            points: openArray[Point]) =
  for i in 1..<points.len:
    let a = points[i - 1]
    let b = points[i]
    display.strokeLine(cx.float + (a.x - 12) * scale, cy.float + (a.y - 12) * scale,
                       cx.float + (b.x - 12) * scale, cy.float + (b.y - 12) * scale,
                       max(1.35, 1.65 * scale), tint)

proc circle(display: ptr Display; cx, cy: int; scale: float; tint: Rgba;
            x, y, r: float) =
  var points: array[33, Point]
  for i in 0..32:
    let angle = 2 * PI * i.float / 32
    points[i] = (x + cos(angle) * r, y + sin(angle) * r)
  display.stroke(cx, cy, scale, tint, points)

proc drawIcon*(display: ptr Display; icon: Icon; cx, cy, size: int; tint: Rgba) =
  let scale = size.float / 24
  template path(points: untyped) = display.stroke(cx, cy, scale, tint, points)
  case icon
  of homeIcon:
    path([(3.0, 11.0), (12.0, 3.5), (21.0, 11.0)])
    path([(6.0, 10.0), (6.0, 20.0), (10.0, 20.0), (10.0, 14.0),
          (14.0, 14.0), (14.0, 20.0), (18.0, 20.0), (18.0, 10.0)])
  of playIcon:
    path([(8.0, 5.0), (19.0, 12.0), (8.0, 19.0), (8.0, 5.0)])
  of stopIcon:
    path([(6.0, 6.0), (18.0, 6.0), (18.0, 18.0), (6.0, 18.0), (6.0, 6.0)])
  of newIcon, fileIcon:
    path([(6.0, 3.0), (14.0, 3.0), (19.0, 8.0), (19.0, 21.0),
          (6.0, 21.0), (6.0, 3.0)])
    path([(14.0, 3.0), (14.0, 8.0), (19.0, 8.0)])
    if icon == newIcon:
      path([(9.5, 14.0), (15.5, 14.0)])
      path([(12.5, 11.0), (12.5, 17.0)])
  of folderIcon, newFolderIcon:
    path([(3.0, 19.0), (3.0, 6.0), (10.0, 6.0), (12.0, 8.0),
          (21.0, 8.0), (21.0, 19.0), (3.0, 19.0)])
    if icon == newFolderIcon:
      path([(9.0, 13.5), (15.0, 13.5)])
      path([(12.0, 10.5), (12.0, 16.5)])
  of saveIcon:
    path([(4.0, 4.0), (17.0, 4.0), (20.0, 7.0), (20.0, 20.0), (4.0, 20.0), (4.0, 4.0)])
    path([(8.0, 4.0), (8.0, 9.0), (16.0, 9.0), (16.0, 4.0)])
    path([(8.0, 20.0), (8.0, 14.0), (16.0, 14.0), (16.0, 20.0)])
  of searchIcon:
    display.circle(cx, cy, scale, tint, 10, 10, 6)
    path([(14.5, 14.5), (20.0, 20.0)])
  of reloadIcon:
    path([(19.0, 5.0), (19.0, 10.0), (14.0, 10.0)])
    path([(19.0, 10.0), (17.0, 6.0), (13.0, 4.0), (8.0, 5.0), (5.0, 9.0),
          (5.0, 14.0), (8.0, 18.0), (13.0, 19.0), (17.0, 17.0)])
  of exportIcon:
    path([(4.0, 15.0), (4.0, 20.0), (20.0, 20.0), (20.0, 15.0)])
    path([(12.0, 3.0), (12.0, 15.0)])
    path([(8.0, 7.0), (12.0, 3.0), (16.0, 7.0)])
  of checkIcon:
    path([(5.0, 12.0), (10.0, 17.0), (19.0, 7.0)])
  of closeIcon:
    path([(6.0, 6.0), (18.0, 18.0)])
    path([(18.0, 6.0), (6.0, 18.0)])
  of libraryIcon:
    for x in [4.0, 13.0]:
      for y in [4.0, 13.0]:
        path([(x, y), (x + 7, y), (x + 7, y + 7), (x, y + 7), (x, y)])
  of buildIcon:
    path([(3.0, 7.0), (12.0, 3.0), (21.0, 7.0), (21.0, 17.0),
          (12.0, 21.0), (3.0, 17.0), (3.0, 7.0), (12.0, 11.0), (21.0, 7.0)])
    path([(12.0, 11.0), (12.0, 21.0)])
  of settingsIcon:
    var points: array[33, Point]
    for i in 0..32:
      let angle = 2 * PI * i.float / 32
      let radius = if i mod 4 in {0, 3}: 8.0 else: 10.0
      points[i] = (12 + cos(angle) * radius, 12 + sin(angle) * radius)
    path(points)
    display.circle(cx, cy, scale, tint, 12, 12, 3.4)
  of undoIcon, redoIcon:
    let flip = if icon == undoIcon: 1.0 else: -1.0
    template x(value: float): float = 12.0 + (value - 12.0) * flip
    path([(x(9), 5.0), (x(4), 10.0), (x(9), 15.0)])
    path([(x(4), 10.0), (x(15), 10.0), (x(18.5), 11.5), (x(20), 14.5),
          (x(18.5), 18.0), (x(15), 19.0), (x(12), 19.0)])
