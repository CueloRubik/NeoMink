import mink
import std/math

var innerX = 1.0
var innerY = 0.0
var outerX = 0.0
var outerY = 1.0

proc rotate(x, y: var float; step: float) =
  # Apply a small rotation, then normalize to prevent long-running drift.
  let nextX = x - y * step
  let nextY = y + x * step
  let length = sqrt(nextX * nextX + nextY * nextY)
  x = nextX / length
  y = nextY / length

proc update*(dt: float) =
  rotate(innerX, innerY, dt * 2.1)
  rotate(outerX, outerY, dt * 0.75)

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.fillRect(386, 211, 28, 28, 228, 189, 121, 255)
  mink.fillRect(394 + innerX * 72, 219 + innerY * 72, 12, 12, 128, 182, 160, 255)
  mink.fillRect(392 + outerX * 156, 217 + outerY * 156, 16, 16, 116, 166, 221, 255)
