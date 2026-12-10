import std/sequtils
import neomink/desktop/editor/lexer

let source = "let pi = 3.14 # café"
let lexed = source.lexemes().toSeq()
doAssert lexed[0] == (0, 3, keyword)
doAssert lexed.anyIt(it.kind == number and source[it.first..<it.last] == "3.14")
doAssert lexed[^1].kind == comment
doAssert lexed[^1].last == source.len
doAssert completions("  mink.lo", 9).names == @["mink.loadFont", "mink.loadSound",
                                                  "mink.loadTexture", "mink.log"]
