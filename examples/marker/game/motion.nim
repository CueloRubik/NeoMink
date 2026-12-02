proc advance*(x, direction, dt: float): float =
  let next = x + direction * dt * 180.0
  if next < 0.0:
    return 0.0
  if next > 768.0:
    return 768.0
  return next
