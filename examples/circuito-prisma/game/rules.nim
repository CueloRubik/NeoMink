import ./board

const
  sectors* = 3
  startingLives* = 3
  dronePeriod = 0.34

type
  Outcome* = enum playing, paused, complete, failed
  Game* = object
    board*: Board
    player*: Cell
    lives*, sector*: int
    outcome*: Outcome
    droneClock: float

proc enterSector*(game: var Game; source: string) =
  game.board = decodeBoard(source)
  game.player = game.board.start
  game.droneClock = 0.0
  game.outcome = playing

proc reset*(game: var Game; source: string) =
  game = Game(lives: startingLives, sector: 1)
  game.enterSector(source)

proc touchesDrone(game: Game): bool =
  for drone in game.board.drones:
    if drone.position == game.player:
      return true
  false

proc hit(game: var Game; source: string) =
  dec game.lives
  if game.lives == 0:
    game.outcome = failed
  else:
    game.enterSector(source)

proc move*(game: var Game; direction: Cell; maps: array[sectors, string]) =
  if game.outcome != playing:
    return
  let next = game.player.translated(direction)
  if game.board.blocked(next):
    return
  game.player = next
  if game.touchesDrone():
    game.hit(maps[game.sector - 1])
    return
  let shard = game.board.shards.find(next)
  if shard >= 0:
    game.board.shards.delete(shard)
  if game.player == game.board.goal and game.board.shards.len == 0:
    if game.sector == sectors:
      game.outcome = complete
    else:
      inc game.sector
      game.enterSector(maps[game.sector - 1])

proc advance*(game: var Game; dt: float; source: string) =
  if game.outcome != playing:
    return
  game.droneClock += dt
  if game.droneClock < dronePeriod:
    return
  game.droneClock -= dronePeriod
  for drone in game.board.drones.mitems:
    var target = drone.position.translated(drone.velocity)
    if game.board.blocked(target):
      drone.velocity = (-drone.velocity.x, -drone.velocity.y)
      target = drone.position.translated(drone.velocity)
    if not game.board.blocked(target):
      drone.position = target
  if game.touchesDrone():
    game.hit(source)

proc togglePause*(game: var Game) =
  case game.outcome
  of playing: game.outcome = paused
  of paused: game.outcome = playing
  else: discard
