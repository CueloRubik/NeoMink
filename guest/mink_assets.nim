type
  ByteOrder* = enum littleEndian, bigEndian
  AssetReader* = object
    bytes: string
    offset: int

proc initAssetReader*(data: sink string): AssetReader =
  AssetReader(bytes: data)

proc position*(reader: AssetReader): int = reader.offset

proc remaining*(reader: AssetReader): int =
  reader.bytes.len - reader.offset

proc seek*(reader: var AssetReader; position: int): bool =
  if position < 0 or position > reader.bytes.len: return false
  reader.offset = position
  true

proc readChunk*(reader: var AssetReader; count: int; value: var string): bool =
  if count < 0 or count > reader.remaining(): return false
  value = reader.bytes[reader.offset..<reader.offset + count]
  reader.offset += count
  true

proc readUnsigned(reader: var AssetReader; count: int; order: ByteOrder; value: var int): bool =
  if count > reader.remaining(): return false
  var decoded = 0
  for i in 0..<count:
    let shift = if order == ByteOrder.littleEndian: 8 * i else: 8 * (count - 1 - i)
    decoded = decoded or (ord(reader.bytes[reader.offset + i]) shl shift)
  value = decoded
  reader.offset += count
  true

proc readU8*(reader: var AssetReader; value: var int): bool =
  reader.readUnsigned(1, ByteOrder.littleEndian, value)

proc readU16*(reader: var AssetReader; value: var int; order: ByteOrder = ByteOrder.littleEndian): bool =
  reader.readUnsigned(2, order, value)

proc readU32*(reader: var AssetReader; value: var int; order: ByteOrder = ByteOrder.littleEndian): bool =
  reader.readUnsigned(4, order, value)
