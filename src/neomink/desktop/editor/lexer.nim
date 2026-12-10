import std/[strutils, unicode]

type
  LexKind* = enum plain, keyword, literal, comment, number
  Lexeme* = tuple[first, last: int, kind: LexKind]

const
  keywords = ["addr", "and", "as", "assert", "bind", "block", "break", "case", "cast",
              "concept", "const", "continue", "converter", "defer", "discard", "distinct",
              "div", "do", "elif", "else", "end", "enum", "except", "export", "finally",
              "for", "from", "func", "if", "import", "in", "include", "interface", "is",
              "isnot", "iterator", "let", "macro", "method", "mod", "nil", "not", "notin",
              "object", "of", "or", "out", "proc", "ptr", "raise", "ref", "return", "shl",
              "shr", "static", "template", "try", "tuple", "type", "using", "var", "when",
              "while", "xor", "yield"]
  sdkNames = ["mink.clear", "mink.clipboardText", "mink.drawFont", "mink.drawText",
              "mink.drawTexture", "mink.setTextureFilter", "mink.fillCircle", "mink.setSmoothGraphics", "mink.strokeLine", "mink.fillRect", "mink.height", "mink.keyDown",
              "mink.loadFont", "mink.loadSound", "mink.loadTexture", "mink.log",
              "mink.measureFont", "mink.mouseDown", "mink.mouseX", "mink.mouseY",
              "mink.playSound", "mink.quit", "mink.readText", "mink.setTitle", "mink.width"]

proc word(ch: char): bool =
  ch in {'a'..'z', 'A'..'Z', '0'..'9', '_'} or ch.ord >= 128

iterator lexemes*(text: string): Lexeme =
  var i = 0
  while i < text.len:
    let start = i
    var kind = plain
    case text[i]
    of '#':
      i = text.len
      kind = comment
    of '"', '\'':
      let quote = text[i]
      inc i
      while i < text.len:
        if text[i] == '\\':
          i = min(i + 2, text.len)
          continue
        inc i
        if text[i - 1] == quote: break
      kind = literal
    of '0'..'9':
      inc i
      while i < text.len and (word(text[i]) or text[i] == '.'): inc i
      kind = number
    else:
      if word(text[i]):
        inc i
        while i < text.len and word(text[i]): inc i
        let value = text[start..<i]
        if value in keywords: kind = keyword
        elif value in ["true", "false"]: kind = literal
      else:
        i += text.runeLenAt(i)
    yield (start, i, kind)

proc completions*(line: string; caret: int): tuple[first: int, names: seq[string]] =
  result.first = caret
  while result.first > 0 and (word(line[result.first - 1]) or line[result.first - 1] == '.'):
    dec result.first
  if result.first == caret: return
  let prefix = line[result.first..<caret]
  if prefix.startsWith("mink."):
    for name in sdkNames:
      if name.len > prefix.len and name.startsWith(prefix):
        result.names.add(name)
  else:
    for name in keywords:
      if name.len > prefix.len and name.startsWith(prefix):
        result.names.add(name)
