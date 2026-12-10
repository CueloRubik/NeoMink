import mink

var time = 0.0

proc update*(dt: float) =
  time += dt

proc draw*() =
  mink.clear(27, 31, 36, 255)
  for particle in 0..<64:
    # Stagger the starting ages and derive velocity from the particle index.
    let turns = time * 0.42 + float(particle) / 64
    let age = turns - float(int(turns))
    let drift = float((particle * 31) mod 220 - 110)
    let x = 400 + drift * age
    let y = 350 - 365 * age + 70 * age * age
    mink.fillRect(x, y, 4 + 8 * age, 4 + 8 * age,
                  228, 155 + (particle mod 70), 121, int((1 - age) * 255))
