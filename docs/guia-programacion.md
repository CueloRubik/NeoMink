# Guía de programación de NeoFerret 0.0.16

Esta guía describe la pre-alfa instalada. Consulta la [referencia de API y comandos](referencia-api.md) para las firmas, fases, formatos y diagnósticos.

## Qué sintaxis ejecuta NeoFerret

NeoFerret 0.0.16 ejecuta proyectos de confianza en la VM de **Nim 2.2.4**. La sintaxis base es Nim y la API del runtime se importa con `import neoferret`. No necesitas instalar Nim para ejecutar proyectos desde la aplicación instalada.

Hay dos referencias completas con propósitos distintos:

| Referencia | Qué contiene |
|---|---|
| [Manual de Nim 2.2.4](https://github.com/nim-lang/Nim/blob/v2.2.4/doc/manual.md) y [gramática del compilador](https://github.com/nim-lang/Nim/blob/v2.2.4/doc/grammar.txt) | Sintaxis base, declaraciones, tipos, operadores, pragmas, programación genérica y metaprogramación de Nim. Los recursos se fijan a la versión usada por NeoFerret. |
| [Especificación NeoFerret 0.1.0](neoferret-0.1.0.md#3-ebnf-completa) | EBNF completa del perfil que se está desarrollando y reglas para cada construcción, desde el léxico hasta los tipos, operaciones, imports y callbacks. |

Que algo exista en Nim no garantiza que se pueda ejecutar en su VM ni que pertenezca al futuro perfil de NeoFerret. Tampoco debes tratar la VM de esta pre-alfa como un entorno aislado. Ejecuta únicamente código que conozcas.

## Crear la carpeta y ejecutar

```sh
neoferret new MiJuego
neoferret run --trusted MiJuego
```

En Linux, si el comando no está en el PATH, usa `~/.local/bin/neoferret`. También puedes arrastrar la carpeta o un paquete `.nfapp` a la ventana de NeoFerret.

```text
MiJuego/
├── main.nim
├── neoferret.json
├── game/
│   └── movement.nim
└── assets/
    ├── mapa.txt
    └── sprite.bmp
```

`main.nim` es obligatorio. El manifiesto, los módulos propios y los recursos son opcionales. Conserva los imports en la cabecera y las funciones del juego en módulos separados cuando crezcan.

## Crear una aplicación

Ejecuta `neoferret new --app MiAplicacion`. La plantilla incluye un contador que se conserva al cerrar. Su manifiesto declara `"kind": "app"` y un `id`. Conserva ese identificador al publicar actualizaciones de la misma aplicación. [Cuaderno de avance](../examples/cuaderno-avance/main.nim) muestra cómo combinar botones, texto y persistencia.

Para aceptar texto escrito por el usuario, activa `neoferret.setTextInput(true)` y exporta `proc textEntered*(text: string)`. Añade `textEditing` si quieres mostrar la composición del método de entrada antes de confirmarla. Usa `keyPressed` para Tab y Retroceso, y llama a `saveState` desde `update` cuando tu aplicación esté lista para guardar. Consulta el código de [Ficha rápida](../examples/ficha-rapida/main.nim) para ver el formulario completo.

### Campos y botones compartidos

Importa `neoferret_ui` junto con `neoferret`. Crea los controles desde `load`, cuando la ventana existe. `initTextField((32, 80, 240, 40))` crea un campo e `initButton((32, 144, 120, 40), "Guardar")` crea un botón. Entrega el texto confirmado con `field.insert(text)`, las teclas con `field.editKey(key, shift, control)` y dibuja con `field.drawField(focused)`. Consulta la [referencia de controles](referencia-api.md#controles-reutilizables) y el [formulario completo](../examples/ficha-rapida/main.nim).

## Un juego completo para copiar en main.nim

```nim
import neoferret

const speed = 180.0
var x = 24.0

proc keyPressed*(key: string) =
  if key == "escape":
    neoferret.quit()

proc update*(dt: float) =
  var direction = 0.0
  if neoferret.keyDown("left"):
    direction -= 1.0
  if neoferret.keyDown("right"):
    direction += 1.0
  let edge = neoferret.toFloat(neoferret.width()) - 28.0
  x = max(0.0, min(edge, x + direction * speed * dt))

proc draw*() =
  neoferret.clear(18, 24, 38, 255)
  neoferret.fillRect(x, 110.0, 28.0, 28.0, 126, 228, 201, 255)
```

Las flechas mueven un cuadrado y Escape cierra la ventana. Multiplicar por `dt` convierte píxeles por segundo a píxeles por cuadro. Los datos del juego viven entre llamadas. El motor llama a los callbacks exportados y limpia el fondo antes de dibujar.

## Léxico, literales y sangría

- Usa UTF-8, saltos LF y espacios para la sangría. Los ejemplos usan dos espacios por bloque. Este estilo también coincide con la regla de sangría del perfil planeado.
- `#` abre un comentario de línea. Nim ofrece otros comentarios y cadenas especiales. El perfil planeado limita las formas válidas y sus escapes. Consulta [Texto y léxico](neoferret-0.1.0.md#2-texto-y-léxico).
- Un identificador nombra una variable, procedimiento, tipo o módulo. Escribe los nombres con el mismo uso de mayúsculas y guiones bajos en todas partes. El perfil planeado compara nombres exactos.
- Usa `42` para enteros, `2.5` o `1.0e-3` para flotantes, `true` y `false` para booleanos, y `"hola"` para texto. Las comillas simples, como `'A'`, producen un `char` de Nim, usado por los mapas de Estación Lumen. El perfil planeado carece de un tipo `char`.
- En cadenas simples puedes escribir `\n`, `\r`, `\t`, `\"` y `\\`. La concatenación usa `&`. `neoferret.len` cuenta bytes UTF-8.

## Declaraciones, valores y colecciones

| Forma | Ejemplo | Uso |
|---|---|---|
| `const` | `const cell = 24` | Valores que el compilador puede determinar. |
| `let` | `let offset = cell * frame` | Enlace que no se puede reasignar. |
| `var` | `var frame: int = 0` | Estado que puede cambiar. |
| `array[N, T]` | `var grid: array[4, int]` | Arreglo de tamaño fijo. En el perfil planeado se requiere inicializador. |
| `seq[T]` | `var cells: seq[int] = @[1, 2]` | Colección dinámica de Nim, usada en Snake Brasa. |
| Tupla | `let point = (x: 2, y: 3)` | Agrupa varios valores. Es una forma de Nim usada en los ejemplos de esta versión. |
| `object` | `type Point = object` | Registro con campos declarados en un bloque. |
| `Texture` | `var sprite = neoferret.noTexture` | Identificador de un recurso de renderizado. |

Un registro completo se declara y se construye así:

```nim
type Point = object
  x: float
  y: float

var position = Point(x: 25.0, y: 40.0)
position.x += 2.0
let colors = [24, 64, 128]
let green = colors[1]
```

Los campos se leen con punto y los arreglos se indexan desde cero. Prefiere objetos por valor y arreglos de tamaño fijo si estás escribiendo código que quieres adaptar al perfil planeado. Nim base ofrece además referencias, punteros, conjuntos, enumeraciones, tipos distintos y tipos genéricos. Sus reglas están en el manual de Nim. La VM y el perfil de NeoFerret tienen restricciones propias.

## Operadores y expresiones

- `+ - *` realizan aritmética. Para juego portable usa operandos del mismo tipo. `/` se usa con flotantes. `div` entrega un cociente entero y `mod` un resto.
- `== != < <= > >=` comparan valores. Evita encadenar comparaciones. Escribe `0 <= i and i < limit`.
- `not`, `and` y `or` operan sobre booleanos. `and` y `or` cortocircuitan.
- `=` asigna. `+=`, `-=`, `*=` y `/=` actualizan un destino mutable.
- Da prioridad explícita con paréntesis. En el perfil planeado, de mayor a menor, van acceso e invocación, prefijos, multiplicación/división/resto, suma/resta/concatenación, comparación, `and` y `or`.
- Para cruzar la API usa `neoferret.toFloat(valor)` o `neoferret.toInt(valor)`. La segunda trunca hacia cero y rechaza entradas no finitas o fuera del rango de `int64`. Las coordenadas de dibujo son flotantes. Las zonas de origen dentro de una textura se indican con enteros.

## Control de flujo

```nim
if x < 0:
  x = 0
elif x > 10:
  x = 10
else:
  discard

for i in 0..<10:
  if i == 3:
    continue
  if i == 8:
    break

while x > 0:
  dec x
```

En el ejemplo de arriba, `x` debe ser un `var int`. El rango `0..9` incluye ambos extremos. `0..<10` excluye el límite superior. `discard` también sirve para ignorar el resultado de una expresión. En Nim puedes usar `case` para distribuir teclas y recorrer secuencias o cadenas con `for`. El futuro perfil describe `if`, `while` y rangos enteros en su EBNF.

## Procedimientos, módulos y ámbitos

```nim
# game/movement.nim
proc nextX*(x: float; velocity: float; dt: float): float =
  return x + velocity * dt
```

```nim
# main.nim
import neoferret
import game/movement

var x = 0.0

proc update*(dt: float) =
  x = movement.nextX(x, 100.0, dt)
```

El asterisco exporta una declaración. Las funciones auxiliares sin asterisco se pueden usar dentro de su módulo. Los procedimientos declaran el tipo de cada parámetro y, cuando devuelven un valor, el tipo después de los paréntesis. `return` puede terminar antes un procedimiento y devolver una expresión si su firma la admite. Usa `return` explícito en los procedimientos con valor que quieras adaptar al perfil planeado.

En el perfil planeado, los imports de juego se resuelven desde la raíz del proyecto y el último nombre es el alias. Se rechazan ciclos, imports repetidos y sombreado de nombres visibles. Agrupar imports, importar partes de un módulo, usar alias especiales e importar la biblioteca estándar son formas de Nim cuya disponibilidad en la VM no es un contrato de NeoFerret. Los ejemplos usan módulos propios e importan la API con su nombre fijo.

## Tabla de compatibilidad para escribir código nuevo

| Área | Recomendación para el perfil planeado | Ejemplos de Nim actual fuera del perfil |
|---|---|---|
| Tipos | `int`, `float`, `bool`, `string`, arreglos de tamaño fijo, registros y `Texture` | `char`, secuencias, tuplas, enums, `ref`, `ptr`, conjuntos |
| Declaraciones | Variables inicializadas, exportación explícita de tipos y procedimientos, asignaciones con destino mutable | Sobrecarga, genéricos, argumentos por defecto, funciones de orden superior |
| Flujo | `if/elif/else`, `while`, `for` con rango, `break`, `continue`, `return`, `discard` | `case`, `try/except`, `defer`, `block`, iteradores propios |
| Compilación | Imports del juego y `neoferret`, inicializadores permitidos por la especificación | Macros, plantillas, pragmas, `when`, `static`, FFI |
| Semántica | Respetar el orden de evaluación y las reglas numéricas de la especificación | Asumir que errores, conversiones, sobrecarga o efectos de Nim y NeoFerret serán iguales |

La lista de producciones, tipos, resoluciones, reglas de inicialización, aritmética comprobada, errores y límites del perfil está en las secciones 2 a 6 de la [especificación 0.1.0](neoferret-0.1.0.md). Esta versión aún no incluye un verificador que certifique que un proyecto cumple ese perfil. `verify` comprueba el paquete y sus datos.

## Qué ejemplo leer a continuación

- [Faro de Cristal](../examples/faro-cristal/main.nim) usa coordenadas del ratón, botones y transiciones por cuadro.
- [Atlas Orbital](../examples/atlas-orbital/main.nim) muestra escalado de píxeles y animación a partir de regiones de una sola textura.
- [Estación Lumen](../examples/estacion-lumen/main.nim) usa mapas externos, teclado, transición de sectores y liberación de texturas.
- [Circuito Prisma](../examples/circuito-prisma/main.nim) divide el juego en módulos de tablero, reglas y renderizado.
- [Snake Brasa](../examples/snake/main.nim) usa una lista dinámica, movimiento por tiempo y entrada de teclado.
