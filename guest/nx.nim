proc log*(message: string) = discard
proc quit*() = discard
proc width*(): int = discard
proc height*(): int = discard
proc keyDown*(key: string): bool = discard
proc clear*(r, g, b, a: int) = discard
proc fillRect*(x, y, w, h: float; r, g, b, a: int) = discard
