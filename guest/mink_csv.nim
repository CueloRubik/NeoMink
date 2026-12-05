import std/unicode

type CsvTable* = object
  rows: seq[seq[string]]
  error*: string
  errorOffset*: int

const
  byteLimit = 1024 * 1024
  rowLimit = 4096
  columnLimit = 64
  fieldLimit = 64 * 1024
  cellLimit = 65536
  lineEnds = {'\r', '\n'}

proc failure(message: string; offset: int): CsvTable =
  CsvTable(error: message, errorOffset: offset)

proc ok*(table: CsvTable): bool = table.error.len == 0
proc rowCount*(table: CsvTable): int = table.rows.len

proc columnCount*(table: CsvTable): int =
  if table.rows.len == 0: 0 else: table.rows[0].len

proc cell*(table: CsvTable; row, column: int; fallback = ""): string =
  if row < 0 or row >= table.rowCount() or column < 0 or column >= table.columnCount():
    return fallback
  table.rows[row][column]

proc parseCsv*(source: string; delimiter = ','): CsvTable =
  if delimiter notin {',', ';', '\t'}: return failure("Unsupported delimiter", 0)
  let size = source.len
  if size > byteLimit: return failure("CSV exceeds the byte limit", 0)
  let invalidUtf8 = validateUtf8(source)
  if invalidUtf8 != -1: return failure("CSV must be UTF-8", invalidUtf8)
  for index, ch in source:
    if ch == '\0': return failure("CSV contains NUL", index)

  var index = 0
  if size >= 3 and source[0..<3] == "\xEF\xBB\xBF":
    index = 3
  var cells = 0
  while index < size:
    if result.rows.len >= rowLimit: return failure("Too many rows", index)
    let rowStart = index
    var row: seq[string]
    while true:
      if row.len >= columnLimit: return failure("Too many columns", index)
      if cells >= cellLimit: return failure("Too many cells", index)
      let fieldStart = index
      var value: string
      if index < size and source[index] == '"':
        inc index
        while true:
          if index == size: return failure("Unclosed quoted field", fieldStart)
          let ch = source[index]
          inc index
          if ch == '"':
            if index < size and source[index] == '"':
              inc index
            else:
              break
          if value.len >= fieldLimit: return failure("Field exceeds the byte limit", fieldStart)
          value.add(ch)
        if index < size and source[index] != delimiter and source[index] notin lineEnds:
          return failure("Unexpected content after quoted field", index)
      else:
        while index < size and source[index] != delimiter and source[index] notin lineEnds:
          if source[index] == '"': return failure("Quote inside an unquoted field", index)
          if index - fieldStart >= fieldLimit:
            return failure("Field exceeds the byte limit", fieldStart)
          inc index
        value = source[fieldStart..<index]
      row.add(value)
      inc cells

      if index == size: break
      let separator = source[index]
      inc index
      if separator == delimiter: continue
      if separator == '\r' and index < size and source[index] == '\n': inc index
      break

    if result.rows.len > 0 and row.len != result.columnCount():
      return failure("Row does not match the column count", rowStart)
    result.rows.add(row)
