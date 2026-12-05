import std/[json, math, strutils, tables]
import ./assets

type
  JsonAssetError* = object of CatchableError
  JsonStore* = object
    documents: Table[int, JsonNode]
    nextId: int

const
  documentByteLimit = 64 * 1024
  documentLimit = 16
  pointerLimit = 1024

proc invalid(message: string): ref JsonAssetError =
  newException(JsonAssetError, message)

proc validate(node: JsonNode; depth = 0) =
  if depth > 64: raise invalid("JSON nesting exceeds 64 levels")
  case node.kind
  of JObject:
    for _, value in node.pairs: validate(value, depth + 1)
  of JArray:
    for value in node.items: validate(value, depth + 1)
  of JFloat:
    if classify(node.getFloat()) in {fcNan, fcInf, fcNegInf}:
      raise invalid("JSON number is out of range")
  of JString:
    # Nim stores out-of-range numeric tokens as unquoted JString nodes.
    if not ($node).startsWith("\""): raise invalid("JSON number is out of range")
  else: discard

proc loadDocument*(store: var JsonStore; root, path: string): int =
  if store.documents.len >= documentLimit or store.nextId == high(int):
    raise invalid("JSON document limit reached")
  let data = readTextAsset(root, path, documentByteLimit)
  var document: JsonNode
  try:
    document = parseJson(data)
  except JsonParsingError:
    raise invalid("Invalid JSON asset")
  document.validate()
  inc store.nextId
  result = store.nextId
  store.documents[result] = document

proc freeDocument*(store: var JsonStore; id: int) =
  if not store.documents.hasKey(id): raise invalid("Invalid or freed JSON document")
  store.documents.del(id)

proc unescapeToken(token: string): string =
  var i = 0
  while i < token.len:
    if token[i] != '~':
      result.add(token[i])
    else:
      inc i
      if i >= token.len: raise invalid("Invalid JSON pointer escape")
      case token[i]
      of '0': result.add('~')
      of '1': result.add('/')
      else: raise invalid("Invalid JSON pointer escape")
    inc i

proc atIndex(node: JsonNode; token: string): JsonNode =
  if token.len == 0 or (token.len > 1 and token[0] == '0'): return nil
  var index = 0
  for ch in token:
    if ch notin {'0'..'9'}: return nil
    index = index * 10 + ord(ch) - ord('0')
    if index >= node.len: return nil
  node[index]

proc resolve*(store: JsonStore; id: int; pointer: string): JsonNode =
  result = store.documents.getOrDefault(id)
  if result == nil: raise invalid("Invalid or freed JSON document")
  if pointer.len == 0: return
  if pointer.len > pointerLimit or pointer[0] != '/':
    raise invalid("Invalid JSON pointer")
  for segment in pointer[1..<pointer.len].split('/'):
    let token = unescapeToken(segment)
    if result == nil: continue
    case result.kind
    of JObject: result = result.getOrDefault(token)
    of JArray: result = result.atIndex(token)
    else: result = nil

proc valueKind*(node: JsonNode): int =
  if node == nil: return 0
  case node.kind
  of JNull: 1
  of JBool: 2
  of JInt: 3
  of JFloat: 4
  of JString: 5
  of JArray: 6
  of JObject: 7

proc valueSize*(node: JsonNode): int =
  if node == nil or node.kind notin {JArray, JObject}: return -1
  node.len
