# Viabilidad de la VM para NeoFerret 0.1.0

La distribución oficial de Nim 2.2.4 para Linux amd64 (commit `f7145dd26efeeeb6eeae6fff649db244d81b212d`) contiene una interfaz interna de evaluación. `createInterpreter` usa el paso de evaluación, `evalScript` evalúa la unidad principal, `selectRoutine` y `callRoutine` permiten llamar a una rutina desde el anfitrión, y `implementRoutine` registra la dirección inversa. El test oficial del compilador demuestra ambos sentidos. Nim documenta que NimScript no dispone del FFI ordinario. SDL3 se integra en el anfitrión nativo y el invitado intercambia valores por un puente controlado. [Código de Nim 2.2.4](https://github.com/nim-lang/Nim/blob/v2.2.4/compiler/nimeval.nim) · [Prueba oficial de embedding](https://github.com/nim-lang/Nim/blob/v2.2.4/tests/compilerapi/tcompilerapi.nim) · [NimScript](https://nim-lang.org/docs/nims.html)

## Prueba mínima

Los tres archivos siguientes van juntos en una carpeta junto con un archivo vacío `neoferretprobe.nimble`. El marcador de paquete permite que Nim asocie el módulo con el nombre que usa el registro del puente. La prueba solo usa su nombre de archivo. `bridge.nim` es un auxiliar de confianza del anfitrión, y la sintaxis de `host.nim` pertenece a Nim completo. Este programa evalúa `main.nim`, resuelve un import y llama dos veces a la misma rutina de la VM. Comprueba dos llamadas hacia el host y que la segunda conserva el estado de la primera. Se desactiva el registro de operaciones adicionales de la VM.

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
interpreter.implementRoutine("neoferretprobe", "bridge", "bump", proc (a: VmArgs) =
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

Desde la carpeta de prueba, con `NEOFERRET_NIM_ROOT` apuntando a la distribución oficial extraída:

```sh
"$NEOFERRET_NIM_ROOT/bin/nim" c --hints:off --nimcache:"$PWD/cache" \
  --path:"$NEOFERRET_NIM_ROOT" --out:"$PWD/host" host.nim
env PATH=/usr/bin:/bin ./host
```

Salida obtenida dos veces en Ubuntu 24.04.5 LTS x86-64, el 2 de diciembre de 2026, con el binario anfitrión y sin Nim en el PATH: `VM OK: import, two host calls, state 4 then 8`.

El primer intento usó el prefijo de paquete del repositorio oficial de Nim y falló la primera aserción. El marcador de paquete dedicado y su nombre en el registro corrigieron el enlace. El adaptador debe tratar el nombre de paquete como parte de la identidad del puente.

El ejemplo busca el árbol de bibliotecas en la ubicación conocida al compilar. Sigue necesitando ese árbol durante la prueba. La distribución de NeoFerret tendrá que incluir los insumos internos y hacer que el trabajador los resuelva desde su montaje privado. Quedan por demostrar el aislamiento del frontend y de la VM, la exposición de SDL3, el coste del puente en un juego a 60 Hz, la contabilidad de instrucciones, el mapa de errores y la ejecución del ELF empaquetado en Debian limpio. La interfaz interna se fija a un commit porque los cambios de Nim requieren repetir las pruebas.
