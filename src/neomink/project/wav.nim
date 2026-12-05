type
  WaveError* = object of CatchableError
  Wave* = object
    channels*, frequency*: int
    samples*: string

proc littleEndian(data: string; offset, bytes: int): int =
  for i in 0..<bytes:
    result = result or (ord(data[offset + i]) shl (i * 8))

proc invalidWave(): ref WaveError =
  newException(WaveError, "Invalid WAV. Expected mono or stereo signed 16-bit PCM")

proc decodeWave*(data: string): Wave =
  if data.len < 12 or data[0..<4] != "RIFF" or data[8..<12] != "WAVE" or
      data.littleEndian(4, 4) != data.len - 8:
    raise invalidWave()
  var offset = 12
  var sampleStart, sampleSize, blockSize: int
  while offset < data.len:
    if data.len - offset < 8: raise invalidWave()
    let name = data[offset..<offset + 4]
    let size = data.littleEndian(offset + 4, 4)
    let start = offset + 8
    if size + (size mod 2) > data.len - start: raise invalidWave()
    case name
    of "fmt ":
      if result.channels != 0 or size < 16 or data.littleEndian(start, 2) != 1:
        raise invalidWave()
      result.channels = data.littleEndian(start + 2, 2)
      result.frequency = data.littleEndian(start + 4, 4)
      blockSize = data.littleEndian(start + 12, 2)
      if result.channels notin 1..2 or result.frequency notin 8_000..96_000 or
          data.littleEndian(start + 14, 2) != 16 or blockSize != result.channels * 2 or
          data.littleEndian(start + 8, 4) != result.frequency * blockSize:
        raise invalidWave()
    of "data":
      if sampleStart != 0: raise invalidWave()
      sampleStart = start
      sampleSize = size
    else: discard
    offset = start + size + (size mod 2)
  if blockSize == 0 or sampleSize == 0 or sampleSize mod blockSize != 0:
    raise invalidWave()
  result.samples = data[sampleStart..<sampleStart + sampleSize]
