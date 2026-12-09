import mink

var x = 30.0

proc update*(dt: float) =
  # Use elapsed seconds to keep movement independent of frame rate.
  x += 150.0 * dt
  if x > 724:
    x = 30

proc draw*() =
  mink.clear(27, 31, 36, 255)
  # Rendering observes position without changing the simulation.
  mink.fillRect(30, 244, 740, 2, 65, 71, 80, 255)
  mink.fillRect(x, 200, 46, 44, 128, 182, 160, 255)
