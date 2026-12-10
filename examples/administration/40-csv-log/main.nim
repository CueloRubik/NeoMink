import mink
import mink_csv

var records: CsvTable

proc load*() =
  records = parseCsv(mink.readText("records.csv"))
  doAssert records.ok()

proc draw*() =
  mink.clear(27, 31, 36, 255)
  mink.drawText("CSV register", 80, 54, 2, 225, 229, 233, 255)
  for row in 0..<min(8, records.rowCount()):
    for column in 0..<min(3, records.columnCount()):
      let x = float(80 + column * 220)
      let y = float(112 + row * 34)
      mink.drawText(records.cell(row, column), x, y, 1, 225, 229, 233, 255)
