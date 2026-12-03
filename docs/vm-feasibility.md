# Nim VM embedding feasibility

Nim 2.2.4 provides the compiler-internal `nimeval` API. `createInterpreter` creates the context, `evalScript` evaluates a unit, `selectRoutine` and `callRoutine` invoke guest callbacks, and `implementRoutine` registers host functions. NeoMink keeps SDL3 in the host. The VM bridge passes values and uses a package marker to identify the guest module. [Nim 2.2.4 interpreter source](https://github.com/nim-lang/Nim/blob/v2.2.4/compiler/nimeval.nim)

Place these files together with an empty `neominkprobe.nimble` package marker. The host runs the same guest callback twice and checks that the state survives both calls.


`bridge.nim`

```nim
proc bump*(n: int): int = discard
```

`main.nim`

```nim
import bridge
var total = 0
proc update*(n: int): int =
  total = total + bridge.bump(n)
  return total
```

`host.nim`

```nim
import compiler/[ast, nimeval, vm, vmdef]
import std/os

let root = parentDir(currentSourcePath)
let lib = findNimStdLibCompileTime()
let interpreter = createInterpreter(root / "main.nim",
  [lib, root], registerOps = false)
var calls = 0
interpreter.implementRoutine("neominkprobe", "bridge", "bump", proc (a: VmArgs) =
  inc calls
  setResult(a, getInt(a, 0) + 1)
)
interpreter.evalScript()
let update = interpreter.selectRoutine("update")
doAssert update != nil
for expected in [4, 8]:
  let result = interpreter.callRoutine(update, [newIntNode(nkIntLit, 3)])
  doAssert result.intVal == expected
doAssert calls == 2
echo "VM OK: import, two host calls, state 4 then 8"
```

Compile from that directory using Nim 2.2.4 and its compiler sources:

```sh
"$NEOMINK_NIM_ROOT/bin/nim" c --hints:off --path:"$NEOMINK_NIM_ROOT" --out:host host.nim
env PATH=/usr/bin:/bin ./host
```

Expected output: `VM OK: import, two host calls, state 4 then 8`. The original experiment ran twice on Ubuntu 24.04.5 LTS amd64 with Nim absent from PATH. This harness still reads the standard-library tree selected at compile time. The bundled runtime ships the required inputs. Process isolation, accounting and clean-host native distribution are separate milestones.
