import neoferret
import ./[board, rules]

const
  tile = 40.0
  originX = 40.0
  originY = 86.0

type Color = tuple[r, g, b: int]

proc rectangle(x, y, width, height: float; color: Color; alpha = 255) =
  neoferret.fillRect(x, y, width, height, color.r, color.g, color.b, alpha)

proc sprite(cell: Cell; inset: float; color: Color) =
  rectangle(originX + neoferret.toFloat(cell.x) * tile + inset,
            originY + neoferret.toFloat(cell.y) * tile + inset,
            tile - inset * 2.0, tile - inset * 2.0, color)

proc glyph(ch: char): string =
  case ch
  of 'A': "010101111101101"
  of 'C': "111100100100111"
  of 'D': "110101101101110"
  of 'E': "111100110100111"
  of 'F': "111100110100100"
  of 'G': "111100101101111"
  of 'I': "111010010010111"
  of 'L': "100100100100111"
  of 'M': "101111111101101"
  of 'N': "101111111111101"
  of 'O': "111101101101111"
  of 'P': "110101110100100"
  of 'R': "110101110101101"
  of 'S': "111100111001111"
  of 'T': "111010010010010"
  of 'U': "101101101101111"
  of 'V': "101101101101010"
  of 'X': "101101010101101"
  of '1': "010110010010111"
  of '2': "111001111100111"
  of '3': "111001111001111"
  else: "000000000000000"

proc label(text: string; x, y, scale: float; color: Color) =
  var origin = x
  for ch in text:
    let pixels = glyph(ch)
    for index, pixel in pixels:
      if pixel == '1':
        rectangle(origin + neoferret.toFloat(index mod 3) * scale,
                  y + neoferret.toFloat(index div 3) * scale, scale, scale, color)
    origin += scale * 4.0

proc drawGame*(game: Game) =
  neoferret.clear(10, 17, 31, 255)
  label("CIRCUITO PRISMA", 40.0, 23.0, 4.0, (114, 238, 210))
  let sectorNames = ["SECTOR 1", "SECTOR 2", "SECTOR 3"]
  label(sectorNames[game.sector - 1], 42.0, 57.0, 2.0, (166, 184, 216))
  label("VIDAS", 539.0, 26.0, 2.0, (166, 184, 216))
  for index in 0..<startingLives:
    let color = if index < game.lives: (114, 238, 210) else: (42, 52, 74)
    rectangle(595.0 + neoferret.toFloat(index) * 25.0, 20.0, 19.0, 19.0, color)

  for y in 0..<rows:
    for x in 0..<columns:
      let cell: Cell = (x, y)
      if game.board.walls[y][x]:
        sprite(cell, 1.0, (39, 55, 83))
        sprite(cell, 7.0, (52, 72, 105))
      else:
        sprite(cell, 1.0, (19, 33, 53))
  let gateColor = if game.board.shards.len == 0: (114, 238, 210) else: (81, 95, 132)
  sprite(game.board.goal, 5.0, gateColor)
  sprite(game.board.goal, 10.0, (19, 33, 53))
  for shard in game.board.shards:
    sprite(shard, 11.0, (251, 192, 80))
    sprite(shard, 15.0, (255, 237, 181))
  for drone in game.board.drones:
    sprite(drone.position, 6.0, (219, 72, 110))
    sprite(drone.position, 13.0, (255, 165, 176))
  sprite(game.player, 6.0, (64, 168, 234))
  sprite(game.player, 12.0, (161, 231, 255))
  label("P PAUSA   R REINICIA", 42.0, 499.0, 2.0, (166, 184, 216))

  if game.outcome != playing:
    rectangle(166.0, 212.0, 388.0, 108.0, (9, 16, 29), 238)
    let status = case game.outcome
      of paused: "PAUSA"
      of complete: "CIRCUITO COMPLETO"
      of failed: "FIN DEL CIRCUITO"
      of playing: ""
    label(status, 201.0, 236.0, 4.0, (114, 238, 210))
    label("R REINICIA", 202.0, 286.0, 3.0, (166, 184, 216))
