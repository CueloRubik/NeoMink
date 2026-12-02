# Especificación de NeoFerret 0.1.0

| Campo | Valor |
|---|---|
| Estado | Borrador normativo para implementación |
| Versión exacta de lenguaje, API y contenedor | 0.1.0 |
| Primer objetivo de ejecución y distribución | Debian 13, Linux x86-64 (amd64), glibc, sesión gráfica |
| Backend | SDL 3.2.0 o superior de la serie 3, fijado por plantilla de distribución |

«Debe» expresa una obligación de conformidad. Las formas admitidas son las descritas aquí. Los ejemplos de producto y comandos son contratos de una implementación futura. La evidencia experimental y los límites de lo comprobado se registran en [la nota de viabilidad](viabilidad-vm-0.1.0.md).

## 1. Modelo y arquitectura

El anfitrión nativo, escrito en Nim con un puente C pequeño y tipado para SDL3, contiene CLI, lector ZIP, VFS, analizador de NeoFerret, adaptador VM y bucle de juego. La interfaz C del anfitrión comprueba el resultado de SDL y mantiene privados sus punteros. El programa invitado usa solo valores del perfil y capacidades de la API de juego.

Antes de evaluar, el anfitrión carga y valida el grafo alcanzable completo. El frontend propio reconoce esta gramática, construye un AST, resuelve tipos, nombres y fases estáticas y genera un subconjunto controlado de Nim para `compiler/nimeval` fijado a Nim 2.2.4. Los nombres se codifican de forma inyectiva y se genera un mapa de posiciones. El generador construye código exclusivamente a partir de nodos validados y escapa literales. Los operadores comprobados y las operaciones de copia pueden bajar a auxiliares privados. La etapa interna genera bytecode VM y lo usa en memoria. El juego no invoca un compilador externo ni genera C o código máquina al abrirse o empaquetarse. Se compila nativamente el binario anfitrión al preparar una versión de NeoFerret.

La ventana y SDL permanecen en el hilo principal. El trabajador de lenguaje usa un solo intérprete por juego y un protocolo local binario con tamaños acotados, mensajes tipados y una solicitud activa. El anfitrión valida argumentos, fase e identificadores en cada llamada. Inicio, callbacks y cierre usan el mismo estado invitado. Un fallo del trabajador invalida sus recursos. El adaptador VM se considera reemplazable si falla una condición de aceptación. Un reemplazo deberá pasar la misma suite y conservar este contrato de fuente.

## 2. Texto y léxico

- Fuente UTF-8 válida, sin BOM, máximo 1 MiB por módulo. Se normaliza CRLF a LF y se rechaza CR suelto, NUL y tabulador fuera de literales y comentarios. El fin de archivo completa la última línea si hace falta.
- La sangría aumenta exactamente dos espacios al abrir un bloque. El lexer emite `INDENT` y uno o más `DEDENT` al volver a niveles abiertos. El primer nivel es cero. Líneas vacías o solo de comentario se omiten. Los dedents finales preceden a `EOF`.
- Paréntesis y corchetes abiertos permiten continuaciones implícitas. Sus saltos de línea y sangría se ignoran hasta cerrar el último delimitador. Fuera de ellos cada línea lógica significativa acaba en `NL`. Espacios separan tokens cuando serían ambiguos. Se aplica coincidencia más larga, excepto que el punto decimal exige un dígito a ambos lados. Así `1..3` contiene un token de rango.
- `#` empieza comentario hasta fin de línea fuera de cadenas. El inicio `#[` se rechaza. Identificadores ASCII distinguen mayúsculas y guiones bajos. Se reservan los que comienzan por dos guiones bajos consecutivos. Longitud máxima 63 caracteres.
- Una cadena termina en la misma línea física. Admite texto UTF-8 directo y los escapes `\\`, `\"`, `\n`, `\r`, `\t`. En texto literal se admiten U+0020 y superiores salvo DEL, comillas y barra inversa. Cada cadena decodificada puede tener hasta 1 MiB en UTF-8.
- Enteros y flotantes usan base decimal con dígitos ASCII, sin sufijo ni separadores. El signo es operador. Se rechaza el cero inicial en enteros y en la parte entera de un flotante, salvo el propio cero. Un exponente puede tener ceros iniciales. Literales flotantes se convierten con redondeo al más cercano, empate al par. Si el resultado es infinito, se rechaza.

Palabras reservadas, incluidas formas de Nim excluidas del perfil:

```text
addr and as asm bind block break case cast concept const continue converter
defer discard distinct div do elif else end enum except export false finally
for from func if import in include interface is isnot iterator let macro method
mixin mod nil not notin object of or out proc ptr raise ref return shl shr
static template true try tuple type using var when while xor yield
```

## 3. EBNF completa

Las comillas representan tokens. `[x]` es opcional, `{x}` repite cero o más veces y `|` separa alternativas. `NL INDENT DEDENT EOF` son tokens virtuales. `ident`, `integer`, `decimal` y `string` son tokens léxicos. La comprobación de tipos y de posiciones restringe derivaciones de esta gramática. El tokenizador distingue `.`, `..` y `..<`. Las formas con espacios internos como `. .` emiten tokens separados.

```ebnf
module       = { importDecl } , { topDecl } , EOF ;
importDecl   = "import" , modulePath , NL ;
modulePath   = ident , { "/" , ident } ;
topDecl      = global | recordDecl | procDecl ;
global       = binding , NL ;
binding      = bindKind , ident , [ ":" , typeExpr ] , "=" , expr ;
bindKind     = "const" | "let" | "var" ;
recordDecl   = "type" , ident , [ "*" ] , "=" , "object" , NL ,
               INDENT , field , { field } , DEDENT ;
field        = ident , ":" , typeExpr , NL ;
procDecl     = "proc" , ident , [ "*" ] , "(" , [ params ] , ")" ,
               [ ":" , typeExpr ] , "=" , suite ;
params       = param , { "," , param } , [ "," ] ;
param        = ident , ":" , typeExpr ;
typeExpr     = qualified | "array" , "[" , integer , "," , typeExpr , "]" ;
qualified    = ident , [ "." , ident ] ;
suite        = NL , INDENT , stmt , { stmt } , DEDENT ;
stmt         = simple , NL | ifStmt | whileStmt | forStmt ;
simple       = binding | assign | callStmt | discardStmt | returnStmt
             | "break" | "continue" ;
assign       = place , ( "=" | "+=" | "-=" | "*=" | "/=" ) , expr ;
place        = ident , { "." , ident | "[" , expr , "]" } ;
callStmt     = qualified , "(" , [ arguments ] , ")" ;
discardStmt  = "discard" , [ expr ] ;
returnStmt   = "return" , [ expr ] ;
ifStmt       = "if" , expr , ":" , suite ,
               { "elif" , expr , ":" , suite } , [ "else" , ":" , suite ] ;
whileStmt    = "while" , expr , ":" , suite ;
forStmt      = "for" , ident , "in" , expr , ( ".." | "..<" ) , expr , ":" , suite ;
expr         = disjunction ;
disjunction  = conjunction , { "or" , conjunction } ;
conjunction  = compare , { "and" , compare } ;
compare      = sum , [ ( "==" | "!=" | "<" | "<=" | ">" | ">=" ) , sum ] ;
sum          = product , { ( "+" | "-" | "&" ) , product } ;
product      = unary , { ( "*" | "/" | "div" | "mod" ) , unary } ;
unary        = ( "-" | "+" | "not" ) , unary | postfix ;
postfix      = atom , { "." , ident | "[" , expr , "]" } ;
atom         = integer | decimal | string | "true" | "false" | ident
             | callStmt | "(" , expr , ")" | arrayLiteral ;
arguments    = argument , { "," , argument } , [ "," ] ;
argument     = [ ident , ":" ] , expr ;
arrayLiteral = "[" , expr , { "," , expr } , [ "," ] , "]" ;
ident        = letter , { letter | digit | "_" } ;
integer      = "0" | nonzero , { digit } ;
decimal      = integer , ( "." , digit , { digit } , [ exponent ] | exponent ) ;
exponent     = ( "e" | "E" ) , [ "+" | "-" ] , digit , { digit } ;
string       = '"' , { stringChar | escape } , '"' ;
escape       = '\' , ( '\' | '"' | "n" | "r" | "t" ) ;
letter       = "A"…"Z" | "a"…"z" ;
digit        = "0"…"9" ;
nonzero      = "1"…"9" ;
```

El lexer excluye las reservadas de `ident`. La forma `ident :` al inicio de un argumento selecciona un campo de constructor. El resto son argumentos posicionales. El análisis de una sentencia con inicio identificador reconoce llamada si tras el nombre simple o calificado sigue `(` y asignación si tras el destino aparece un operador de asignación. `array`, `int`, `float`, `bool` y `string` tienen nombres intrínsecos e indisponibles para declaraciones. `stringChar` aplica el conjunto de caracteres literales de §2. Al reconocer átomos o sentencias con prefijo común se consume el prefijo y se decide por el token siguiente. Llamar exige un nombre simple o calificado seguido de paréntesis. Las llamadas y los constructores comparten la forma sintáctica. La resolución del nombre decide si los argumentos son posicionales o campos. Solo una llamada con valor o un constructor puede aparecer como átomo. El alias de módulo, el nombre de tipo y el nombre de rutina carecen de valor por separado.

## 4. Tipos, nombres y valores

| Tipo | Representación y operaciones |
|---|---|
| `int` | Entero firmado de 64 bits con límites comprobados |
| `float` | IEEE 754 binary64, redondeo al más cercano y empate al par, resultados finitos |
| `bool` | `true` y `false` |
| `string` | UTF-8 inmutable, sin indexación, igualdad por bytes |
| `array[N, T]` | Vector fijo por valor, N literal 1 a 65535, acceso entero desde cero |
| `object` | Registro nominal por valor, campos públicos a través de una instancia visible |
| `neoferret.Texture` | Capacidad opaca del runtime, copiable, con igualdad por identidad |

No hay `nil`, valor sin inicializar, subtipado, reflexión, unión ni conversiones implícitas. La igualdad requiere tipos idénticos. Se admite en básicos y `Texture`, así como en arrays y registros cuyos componentes tengan igualdad, comparados en orden hasta encontrar diferencia. Registros por valor carecen de cadenas de tipos recursivas. Cada valor agregado tiene como máximo 65535 hojas escalares. El tipo de un array literal se infiere de su longitud y del tipo único de los elementos. Se evalúan de izquierda a derecha. Un constructor `P(x: e, y: f)` exige exactamente los campos declarados, cada uno una vez, en cualquier orden. Un registro tiene al menos un campo y los nombres de campo son únicos. Evalúa en orden de escritura. El registro conserva orden de declaración. `Texture` solo se obtiene por la API y carece de constructor público.

Declaraciones requieren inicializador. Si aparece el tipo, debe coincidir con el inicializador. `let` es inmutable, `var` es mutable y `const` exige una expresión evaluable antes de iniciar el juego. Esa expresión puede usar literales, operadores, agregados, campos, índices y constantes del módulo previamente inicializadas y la constante integrada `neoferret.noTexture`. Se prohíben llamadas a procedimientos en ella. Los constructores de registros están permitidos. Los inicializadores globales de cualquier clase obedecen la misma regla. Se evalúan antes de abrir la ventana y se copian al contexto de la VM. Los módulos de juego exportan tipos y procedimientos. Un agregado se copia semánticamente al asignar, pasar o retornar. Copiar un handle mantiene la misma identidad. Una escritura en un campo o índice exige raíz `var`. No se presta memoria mutable al llamador. Parámetros y variable del `for` son inmutables.

Cada módulo y bloque tiene ámbito léxico. Los nombres del módulo comparten espacio para tipos, rutinas, variables e imports. No se admite sobrecarga ni sombreado de ningún nombre visible. Los nombres intrínsecos y `main`, `neoferret` quedan reservados para rutas o capacidades propias. Los nombres de los callbacks se reservan en el módulo principal. Los tipos y las firmas se declaran para todo el módulo antes de comprobar los cuerpos. El cuerpo de un procedimiento puede usar globales declaradas en cualquier posición. Un inicializador global solo ve los valores de las declaraciones anteriores que sean `const`. Las variables locales entran en ámbito después de su inicializador.

## 5. Operadores y ejecución

Acceso, índice y llamada tienen la mayor prioridad. Les siguen, en orden descendente, prefijos, multiplicativos, aditivos y concatenación, comparación, `and` y `or`. Los prefijos asocian a la derecha y las repeticiones binarias a la izquierda. Una comparación adicional exige paréntesis. `and` y `or` cortocircuitan de izquierda a derecha y exigen `bool`, igual que `not`. El resto evalúa operandos de izquierda a derecha. La selección de campo exige un registro o un alias de módulo. El índice fuera de rango falla.

- `+`, `-` y `*` exigen dos números del mismo tipo y retornan ese tipo. El signo unario preserva tipo. Se comprueba rango tras cada operación. La magnitud literal 9223372036854775808 se permite únicamente como operando literal directo de menos unario, para representar el mínimo.
- `/` opera en `float`. `div` y `mod` operan en `int`, con división truncada hacia cero y resto con signo del dividendo. Denominador cero y el par mínimo entero con divisor −1 fallan en ambas operaciones enteras. División flotante por +0 o −0 y resultados infinitos o NaN fallan. Los subnormales y ceros con signo son válidos. Se prohíbe contracción de operaciones con FMA.
- `&` concatena dos cadenas, respetando el límite de bytes. El orden relacional solo existe en números del mismo tipo. Los ceros flotantes con ambos signos comparan iguales.
- `neoferret.toFloat` convierte y redondea. `neoferret.toInt` trunca hacia cero y falla si el entero resultante queda fuera de rango.
- La asignación compuesta resuelve la ubicación una vez, comprueba sus índices, lee su valor, evalúa la derecha y aplica el operador. La asignación simple también resuelve el destino antes de evaluar la derecha. Ante un error no se escribe el destino.

`if` y `while` exigen `bool`. Las ramas se evalúan por orden hasta la primera verdadera. `while` evalúa antes de cada vuelta. `for` calcula ambos extremos de izquierda a derecha una vez y avanza con paso +1. `..` incluye el límite y `..<` lo excluye. Los rangos invertidos y los rangos semiabiertos de extremos iguales están vacíos. Si la última vuelta es el máximo entero, se termina sin incrementar de nuevo. Cada iteración tiene bloque nuevo. `break` y `continue` afectan al bucle envolvente más cercano y son inválidos fuera de uno. `continue` avanza el rango o comprueba la condición del `while`.

Los procedimientos usan parámetros posicionales con aridad exacta. Se admite recursión con límite de 128 marcos invitados. El orden de argumentos es de izquierda a derecha. Omitir el tipo de retorno indica procedimiento sin resultado. `return` sin expresión es legal solo allí. Una función con retorno debe cubrir todos sus caminos con retorno explícito. Para ese análisis, un `if` requiere `else` y todas las ramas deben retornar. Ningún bucle se considera garantía de retorno. Una secuencia garantiza retorno si alguna de sus sentencias lo garantiza. Las sentencias posteriores siguen comprobándose. Una llamada como sentencia exige procedimiento sin resultado. `discard expr` evalúa y desecha un valor, `discard` solo sirve de sentencia vacía. Los procedimientos no son valores. Un bloque sin sentencias se expresa con `discard`.

## 6. Imports

`import game/player` resuelve `game/player.nim` desde la raíz VFS y crea el alias `player`. Los componentes de import de proyecto son ASCII en el patrón `[a-z][a-z0-9_]*`. `import neoferret` carga el único módulo integrado reservado. El directorio del archivo actual, el sistema, Nimble y las variables de entorno quedan fuera de la resolución. Se rechazan autoimport, import de `main`, ciclo, módulo repetido en una unidad y colisión de alias. El grafo se valida en profundidad por orden textual de imports, con una instancia por ruta. Los módulos se inicializan en postorden y cada uno inicializa sus declaraciones de valor en orden textual. El límite es 256 módulos alcanzables incluido `main` y excluido `neoferret`, con profundidad de import de 32 módulos. El exportador usa `*` en declaración de procedimiento y tipo. Un tipo privado no puede escapar a través de una firma pública ni de un campo de un tipo exportado. Un import no se reexporta.

La validación comprueba todos los procedimientos alcanzables por este grafo, aunque nunca se llamen. Archivos `.nim` adicionales pueden viajar como datos de proyecto pero solo se analizan si se alcanzan. `assets/` queda reservado a datos y no participa en resolución de módulos.

## 7. Ciclo de vida

El manifiesto configura una ventana fija de tamaño lógico. El sistema inicia SDL y asigna el contexto, luego invoca los callbacks exportados por `main` según estas firmas:

```nim
proc load*() =
  discard

proc keyPressed*(key: string) =
  discard

proc keyReleased*(key: string) =
  discard

proc update*(dt: float) =
  discard

proc draw*() =
  discard

proc shutdown*() =
  discard
```

Todos son opcionales. Un nombre reservado declarado en `main` con firma o visibilidad incorrecta es error. El juego sin `draw` presenta negro. SDL se sondea en el hilo principal. Se procesan en orden hasta 256 eventos de SDL por frame y se difieren los restantes. Una transición de tecla actualiza el estado antes del callback y la repetición se omite. Al perder foco se liberan las teclas activas en orden ASCII y se dispara un callback por tecla. Se ignoran eventos de teclas fuera del conjunto soportado. El foco se interpreta según orden de eventos y se ignoran pulsaciones mientras la ventana está desenfocada.

Cada frame ejecuta eventos → `update(dt)` → borrado negro opaco → `draw()` → presentación. `dt` usa un reloj monótono medido al inicio de frames sucesivos, en segundos, acotado a 0.25. En el primero vale cero. El anfitrión apunta a un máximo de 60 frames/s mediante plazo monótono, admite VSync cuando está disponible y no recupera frames atrasados. La ventana muestra coordenadas lógicas en píxeles con origen superior izquierdo, X hacia la derecha e Y hacia abajo. La salida usa escalado proporcional al área visible con bandas negras si la relación de aspecto difiere. Las llamadas físicas de SDL y el orden de las fases tienen prioridad sobre exactitud temporal o igualdad de píxeles entre drivers.

Un cierre de ventana cancela los callbacks restantes del frame y salta a cierre normal. `neoferret.quit()` marca cierre, deja terminar el callback actual y omite fases sucesivas, incluida presentación si se solicita en `draw`. Tras cierre normal se llama `shutdown` exactamente una vez si terminó `load` o era ausente. Un error fatal omite `shutdown`. Un error durante `shutdown` cambia el resultado a fallo. El anfitrión siempre libera recursos en orden textura → renderer → ventana → SDL.

## 8. API exhaustiva 0.1.0

Estas firmas describen exportaciones integradas. `void` en la tabla significa ausencia de valor y no es un nombre del lenguaje. «Vivo» abarca todos los callbacks salvo `shutdown`. «Todos» incluye `shutdown`. Las utilidades puras pueden usarse desde funciones llamadas por un callback. Un procedimiento de juego hereda la fase dinámica de su llamador.

| Símbolo | Parámetros → retorno | Fase | Contrato |
|---|---|---|---|
| `neoferret.noTexture` | constante Texture | Todos | Identidad reservada para inicializar variables. Las operaciones de acceso o liberación fallan |
| `neoferret.toFloat` | int → float | Todos | Conversión numérica de §5 |
| `neoferret.toInt` | float → int | Todos | Conversión numérica de §5 |
| `neoferret.len` | string → int | Todos | Número de bytes UTF-8 |
| `neoferret.log` | string → void | Todos | Escribe una línea UTF-8 a stderr con controles visibles mediante escapes, hasta 8192 bytes de entrada |
| `neoferret.quit` | () → void | Vivo | Solicita cierre normal, repetición idempotente |
| `neoferret.keyDown` | string → bool | Vivo | Estado de tecla física mantenida |
| `neoferret.width` | () → int | Vivo | Ancho lógico del manifiesto |
| `neoferret.height` | () → int | Vivo | Alto lógico del manifiesto |
| `neoferret.readText` | string → string | Vivo | Lee un recurso UTF-8 sin BOM ni NUL, aplica límite de cadena, conserva saltos |
| `neoferret.loadTexture` | string → Texture | load, update | Lee BMP de Windows BI_RGB 24 o 32 bits, valida antes de decodificar y crea textura con muestreo vecino más próximo. El cuarto byte BI_RGB de 32 bits se ignora |
| `neoferret.freeTexture` | Texture → void | load, update, shutdown | Libera y revoca todas las copias del identificador |
| `neoferret.textureWidth` | Texture → int | Vivo | Ancho original |
| `neoferret.textureHeight` | Texture → int | Vivo | Alto original |
| `neoferret.clear` | int, int, int, int → void | draw | Limpia el destino completo con RGBA, sin mezcla |
| `neoferret.fillRect` | float, float, float, float, int, int, int, int → void | draw | Dibuja rectángulo x, y, ancho, alto, r, g, b, a con mezcla alfa estándar |
| `neoferret.drawTexture` | Texture, float, float, float, float → void | draw | Dibuja la textura completa en x, y, ancho, alto, con recorte al área lógica |

Las teclas canónicas son `a` a `z`, `0` a `9`, `space`, `enter`, `escape`, `tab`, `backspace`, `left`, `right`, `up`, `down`. Se traducen de scancodes físicos SDL, por lo que la etiqueta visible puede depender de la distribución de teclado. Una clave fuera del conjunto es error. Cada color es 0–255. Geometría dentro de ±1048576, ancho y alto no negativos, cero significa operación vacía. La geometría se redondea a binary32 al cruzar SDL. Se validan fase y argumentos incluso en dibujo vacío. Los recursos se piden por ruta relativa a `assets/` sin anteponer ese directorio. Las texturas permiten 1 a 4096 por eje, hasta 256 texturas activas y 128 MiB de datos de píxel RGBA contabilizados. Cada carga exitosa crea una capacidad nueva. Una capacidad revocada sigue siendo comparable y toda operación que acceda a su textura falla. SDL puede fallar antes de esos máximos.

Fuera del perfil inicial quedan audio, gamepads, texto dibujado, tipografías, PNG, entrada de texto, ratón, múltiples ventanas, shaders, render 3D, guardado persistente, red y recarga en caliente.

## 9. Proyecto y contenedor

La raíz contiene `main.nim` y admite `neoferret.json`, módulos y `assets/`. El manifiesto se exige para `build` y es opcional para `run` y `pack`. Si falta, se usa en memoria título «NeoFerret», 800×450 y formato 0.1.0. `pack` conserva su ausencia. Si existe, se exige JSON UTF-8 RFC 8259 sin BOM, claves duplicadas, controles en metadatos ni claves desconocidas. El objeto debe incluir los siete campos siguientes:

```json
{
  "neoferret": "0.1.0",
  "id": "demo-neoferret",
  "version": "0.1.0",
  "title": "Demo NeoFerret",
  "width": 800,
  "height": 450,
  "maintainer": "Equipo NeoFerret <neoferret@example.org>"
}
```

`neoferret` exige coincidencia exacta. `id` tiene 2–63 caracteres con patrón `[a-z0-9][a-z0-9-]*`. `version` es tripleta decimal sin ceros iniciales ni sufijos, con componentes de hasta nueve dígitos. `title` tiene 1–120 bytes UTF-8. `width` y `height` son enteros JSON de 1 a 4096 sin parte decimal ni exponente. `maintainer` tiene formato literal «nombre <correo>» con un único espacio antes de `<`, nombre de 1–120 bytes sin controles ni signos de ángulo, y correo ASCII de 3–254 bytes con una sola arroba, partes no vacías, caracteres alfanuméricos o `._+-` a la izquierda, y dominio de etiquetas alfanuméricas o con guion separadas por punto. El dominio exige al menos dos etiquetas, cada una comienza y acaba con carácter alfanumérico.

El `.nfgame` es un ZIP de un solo disco, sin prefijo ni sufijo externo, con entradas de archivos regulares y directorios opcionales. Se acepta método 0 o 8, con datos descomprimidos y CRC verificados. Se comparan directorio central y cabeceras locales, se rechazan regiones superpuestas, descriptores inconsistentes, cifrado, ZIP64, atributos de archivo especial y entradas repetidas. Los descriptores de datos de 32 bits se admiten si tamaño, CRC y final coinciden. Se ignoran comentarios y metadatos inocuos. El tamaño del archivo completo, comprimido, se limita a 256 MiB. Cada entrada expandida tiene máximo 64 MiB y la suma máximo 256 MiB. Hasta 4096 entradas, incluidos directorios explícitos, y hasta 32 segmentos de ruta. Estos límites se aplican durante lectura, aun si el ZIP declara tamaños menores.

Una ruta VFS usa segmentos ASCII de 1–63 bytes, formados por letras, dígitos, punto, guion o guion bajo, con primer carácter alfanumérico o guion bajo. Máximo 240 bytes por ruta sin barra de directorio final. Se rechazan barra inversa, vacío, `.`, `..`, entradas absolutas, colisiones al plegar ASCII a minúsculas, y conflicto archivo/directorio. Los imports y recursos se buscan con caso exacto. El punto de entrada es exactamente el archivo `main.nim` de la raíz. El modo carpeta aplica las mismas reglas a sus entradas, rechaza enlaces simbólicos, enlaces duros de archivos y nodos especiales, ignora directorios llamados exactamente `.git` y lee mediante descriptores anclados a la raíz, sin seguir enlaces. Se valida el mismo snapshot de bytes que se ejecuta o se empaqueta. No se aplican permisos o propietarios procedentes del ZIP ni se extrae en la carpeta del usuario.

`pack` emite ZIP con entradas de archivo ordenadas por ruta ASCII, método 0 y fecha DOS 1980-01-01 00:00:00, versión de creación UNIX y modos de archivo 0644. Omite entradas de directorio, comentarios y campos extra. Misma entrada efectiva y versión de empaquetador producen los mismos bytes. Un destino dentro de la carpeta es error. Se permite crear un `.nfgame` con cualquier archivador que respete estas reglas de lectura.

## 10. CLI y artefactos Linux

```text
neoferret --help
neoferret --version
neoferret run <carpeta|archivo.nfgame>
neoferret <carpeta|archivo.nfgame>
neoferret pack <carpeta> [-o <archivo.nfgame>]
neoferret build <archivo.nfgame> [--format all|exe|deb] [-o <directorio>]
```

El primer argumento `run`, `pack` o `build` se interpreta como subcomando. Un archivo con ese nombre debe referirse con un prefijo de ruta. Se permiten las opciones documentadas una sola vez, tras el operando y en cualquier orden. Un operando que empieza con guion puede pasarse como ruta `./...`. El alias directo equivale a `run`. `pack` por defecto escribe `./<nombre-de-carpeta>.nfgame`. `build` por defecto crea ambos artefactos en un nuevo directorio `./<id>-<version>-linux-amd64`. `-o` en `build` designa un directorio nuevo. Las operaciones disponen de temporales en el mismo sistema de archivos y publican con renombrado sin reemplazo. Ante error se descartan los temporales y se respeta un destino existente.

`build` valida contenedor, manifiesto y grafo sin ejecutar el juego. Usa como insumo una plantilla anfitriona de la misma versión, distribuida con la CLI, con SDL3 enlazada estáticamente en dicha plantilla. Glibc, cargador y servicios gráficos de Debian 13 siguen siendo dependencias del sistema. El binario `<id>` lleva el ZIP al final del ELF, seguido de un pie de 48 bytes compuesto por ASCII `NFGAME01`, tamaño ZIP uint64 little-endian y SHA-256 de los bytes ZIP. El lector calcula el inicio a partir del final, verifica aritmética, límites y resumen y monta el ZIP como VFS. El hash detecta corrupción y carece de autenticación de autor. La plantilla ejecutable contiene la VM y los insumos Nim necesarios para análisis, sin depender de una instalación de NeoFerret, Nim, SDL3 compartida ni de archivos del juego al lado. En arranque abre su propia imagen en Linux mediante `/proc/self/exe`. Las opciones admitidas por el ejecutable de juego son `--help`, `--version` y lanzamiento sin argumentos.

`<id>_<version>_amd64.deb` instala el mismo ELF en `/usr/bin/<id>` con modo 0755. El ELF por separado conserva el mismo modo. Incluye avisos de terceros en `/usr/share/doc/<id>/copyright`. El control Debian contiene Package, Version, Architecture amd64, Maintainer, Depends a partir de dependencias verificadas en la plantilla, y Description de una línea derivada del título. Sin scripts de mantenedor, llamadas a red ni instalación automática. Construye con `dpkg-deb --root-owner-group --build` sobre staging privado usando argumentos separados y un binario del entorno de distribución. `build --format exe` no invoca dpkg. El toolchain de lanzamiento verifica las bibliotecas con el ELF y declara también dependencias obligatorias que SDL cargue dinámicamente. Plantilla Linux amd64 y dpkg-deb son requisitos del entorno de build para ambos formatos por defecto. Se fija el instante con `SOURCE_DATE_EPOCH=315532800`, propietarios, modos, orden de staging y versión de herramientas para pruebas de reproducibilidad.

## 11. Errores, aislamiento y límites

| Salida | Código de familia | Significado |
|---|---|---|
| 0 | — | Operación completada o cierre normal |
| 2 | NF02 | Argumentos o forma CLI |
| 3 | NF03 | Entrada, ruta, ZIP, versión, manifiesto o lectura de proyecto |
| 4 | NF04 | Léxico, sintaxis, imports, tipos, inicialización constante o firma |
| 5 | NF05 | Fallo de ejecución, API, cuota o trabajador agotado |
| 6 | NF06 | Plataforma, renderer, plantilla, herramienta o escritura de artefacto |

El diagnóstico de fallo va a stderr como `NF04 ruta:línea:columna mensaje` cuando hay ubicación. Línea y columna 1-based, columna en bytes UTF-8 normalizados. Sin ubicación, se omite el campo de ruta y posición. La traza de ejecución lista marcos NeoFerret en orden del más interior al exterior y se limita a 32. Rutas de diagnóstico son virtuales y los controles se escapan. La cadena de causas puede incluir error SDL filtrado. Errores invitados son fatales y carecen de `try`, `raise` y recuperación invitada. Si una operación agota la cuota, el host detiene el trabajador, invalida la petición y descarta el contexto. Los errores fallan antes de presentar el frame en curso si todavía no se presentó.

El trabajador de lenguaje ejecuta sin privilegios, en proceso separado, con acceso al snapshot de fuente y a insumos internos fijados y de solo lectura. El aislamiento de Linux debe impedir red, creación de procesos invitados, acceso a archivos del usuario y carga de bibliotecas iniciada por el juego. Se vacía entorno heredado del trabajador, se cierran descriptores ajenos y se aplica política de sistema antes de procesar fuente. Los componentes que procesan bytes de ZIP y de imagen deben operar con límites y validación previa, y aplicar aislamiento de proceso al decodificador de datos de terceros. `registerOps=false`, flags restrictivos, código generado y API por lista de capacidades son controles en profundidad. El nombre de los flags de Nim no constituye garantía. No se leen configs Nim, `.nims`, pragmas, código de build ni plugins del proyecto. No se abre ZIP al ejecutar `--help` o `--version`.

El perfil establece 1 millón de pasos invitados por callback, 1 millón para inicialización de bytecode evaluable, 128 marcos, 1024 llamadas de API por callback, 256 MiB de espacio de memoria para el trabajador y 5 s máximos de pared por inicialización o callback, contando respuesta del host. Un paso semántico es entrar en evaluación de un nodo de expresión o sentencia, evaluar una condición o prueba de bucle, o entrar a un procedimiento. Una prueba de rango que termina también cuenta. El generador instrumenta esos puntos de forma estable independientemente de la versión de bytecode. El watchdog cubre compilación interna y trabajo nativo. La política no debe habilitar `run` ni los artefactos si el entorno no puede aplicar el aislamiento requerido. Los límites de recursos se validan también al recibir IPC.

## 12. Compatibilidad, exclusiones y versiones

El perfil usa archivos `.nim` e indentación, declaraciones y procedimientos familiares. Es deliberadamente cerrado y la implementación debe rechazar la sintaxis externa al perfil con diagnóstico localizado. No se cargan módulos estándar de Nim por nombre invitado. Se excluyen pragmas, FFI, punteros, referencias, `cast`, macros, templates, `static`, `when`, comandos NimScript, operadores personalizados, genéricos, overloads, valores proc, parámetros nombrados y por referencia, argumentos por defecto, colecciones dinámicas, tuplas, enums, iteradores, objetos herederos o variantes, excepciones, `case`, `block`, `defer`, operadores de bits, notación UFCS, aliases de import, exportaciones de variables, parseo de CLI del juego y evaluación de expresiones a nivel de módulo. NeoFerret distingue nombres exactos y usa conversiones, evaluación y operaciones comprobadas propias. La coincidencia con la gramática de Nim no garantiza ejecución equivalente ni uso del mismo archivo en los dos entornos. La única garantía futura de compatibilidad es la suite de conformidad de la versión exacta.

Cada modificación normativa publicada crea `docs/neoferret-X.Y.Z.md` con archivo de viabilidad asociado si cambia la VM. Se conservan los archivos anteriores y se actualiza el enlace del README en commit nuevo. Se recomienda un tag Git anotado `spec-vX.Y.Z` para cada publicación. Patch corrige erratas o aclara sin cambiar resultados observables, minor añade comportamiento conservando programas válidos, major permite cambios incompatibles. Antes de 1.0, si hay cambio incompatible se incrementa minor y se documenta la ruptura. La resolución de perfil sigue siendo exacta incluso para patch. Una implementación multiversión puede despachar a perfiles registrados. Un archivo sin manifiesto usa el perfil predeterminado documentado de ese runtime.

## 13. Proyecto de ejemplo

Estructura `demo/main.nim`, `demo/game/motion.nim`, y el `demo/neoferret.json` mostrado en §9. El ejemplo mueve un rectángulo con las flechas.

```nim
# game/motion.nim
proc nextX*(x: float, dt: float, dir: float): float =
  let candidate = x + dt * dir * 160.0
  if candidate < 0.0:
    return 0.0
  elif candidate > 768.0:
    return 768.0
  else:
    return candidate
```

```nim
# main.nim
import neoferret
import game/motion

type Marker = object
  x: float
  y: float

var marker = Marker(x: 40.0, y: 60.0)

proc update*(dt: float) =
  var direction = 0.0
  if neoferret.keyDown("left"):
    direction -= 1.0
  if neoferret.keyDown("right"):
    direction += 1.0
  marker.x = motion.nextX(marker.x, dt, direction)

proc draw*() =
  neoferret.clear(14, 19, 29, 255)
  neoferret.fillRect(marker.x, marker.y, 32.0, 32.0, 81, 209, 184, 255)
```

Ejemplo con `assets/intro.txt`, un array y un rango semiabierto:

```nim
import neoferret

proc load*() =
  neoferret.log(neoferret.readText("intro.txt"))

proc draw*() =
  let offsets = [0.0, 20.0, 40.0]
  for i in 0..<3:
    neoferret.fillRect(offsets[i], 40.0, 10.0, 10.0, 255, 255, 255, 255)
```

Ejemplo de textura con `assets/sprite.bmp`. Se conserva el identificador entre callbacks.

```nim
import neoferret

var sprite = neoferret.noTexture

proc load*() =
  sprite = neoferret.loadTexture("sprite.bmp")

proc draw*() =
  neoferret.drawTexture(sprite, 20.0, 20.0, 64.0, 64.0)

proc shutdown*() =
  neoferret.freeTexture(sprite)
```

El callback de cierre libera la textura al terminar normalmente.

Casos mínimos para el corpus del lenguaje:

| Entrada dentro de un procedimiento | Resultado |
|---|---|
| `let n: int = -9223372036854775808` | Entero mínimo |
| `let n = -7 mod 3` | `-1` |
| `let ready = false and [true][2]` | `false`, con el índice sin evaluar |
| `let bytes = neoferret.len("ñ")` | `2`, con `import neoferret` |
| `let n: float = 2` | NF04 por tipo |
| `let x = 0 < 1 < 2` | NF04 por comparación encadenada |
| `let n = 1 div 0` | NF05 si se evalúa en ejecución. NF04 en inicializador constante |
| `x = 3` tras `let x = 2` | NF04 por destino inmutable |

## 14. Conformidad y hoja de ruta

| Etapa | Pruebas y criterio de aceptación |
|---|---|
| Adaptador VM | Reproducir la prueba de viabilidad con Nim 2.2.4. Ampliar con estado entre callbacks, strings UTF-8, registros copiados, arrays, fallos tipados y mapeo de líneas. Medir el cruce host↔VM en un bucle de 60 Hz durante diez minutos. Publicar p50/p95/p99 y comprobar que el pico de memoria se estabiliza |
| Frontend y VFS | Casos positivos por producción y negativos para tokens, sangría, scoping, imports bloqueados, ciclos y límites. Ejecutar el corpus de NeoFerret y generar entradas aleatorias para lexer, parser y lector ZIP con presupuestos acotados. Comparar la salida con resultados esperados y diagnósticos de referencia |
| Semántica | Comprobar 9223372036854775807 + 1, mínimo / límites de división entera, float infinito, cortocircuito que evita un índice inválido, copia de registros, retorno incompleto y for que termina en el máximo |
| Aislamiento | Pruebas defensivas de ausencia de capacidades de red y sistema de archivos, más cancelación de bucles, cierre de descriptores, cuotas de IPC y limpieza de recursos si el trabajador falla. Las pruebas deben verificar políticas reales del proceso además del rechazo sintáctico |
| SDL3 y recursos | Probar backend software con reloj y eventos inyectados. Comparar el orden de callbacks, tecla repetida, pérdida de foco, cierre y liberación. Verificar capturas del renderer para rectángulo, canal alfa, escalado y BMP. Repetir humo en X11 y Wayland con Debian 13 |
| ZIP y CLI | Aceptar ZIP método 0 y 8, rechazar formatos excluidos, path fuera de raíz, colisión, CRC incorrecto, archivo truncado y exceso de cuota. Comparar ejecución de carpeta, ZIP externo y ZIP generado. Verificar salidas, atomicidad, salida a rutas existentes y reproducibilidad |
| Distribución | Inspeccionar ELF y .deb con `readelf` y `dpkg-deb`. Probar ejecución sin Nim ni NeoFerret instalado en Debian 13 amd64, validar pie truncado y hash inválido. Instalar, ejecutar y retirar .deb en una VM limpia y comprobar sus dependencias. Comparar SHA-256 entre builds con herramientas fijadas |

Publicar 0.1 ejecutable después de completar frontend, aislamiento y pruebas de distribución. Evaluar audio, PNG, ratón y guardado en revisiones con especificación y pruebas propias.

## Referencias técnicas

- [NimScript y límites de la VM](https://nim-lang.org/docs/nims.html)
- [Código de la interfaz de evaluación de Nim 2.2.4](https://github.com/nim-lang/Nim/blob/v2.2.4/compiler/nimeval.nim)
- [SDL3, creación de ventana y renderer](https://wiki.libsdl.org/SDL3/SDL_CreateWindowAndRenderer)
- [SDL3, dibujo de textura](https://wiki.libsdl.org/SDL3/SDL_RenderTexture)
- [SDL3, eventos](https://wiki.libsdl.org/SDL3/SDL_PollEvent)
- [ZIP APPNOTE de PKWARE](https://support.pkware.com/pkzip/appnote)
- [JSON RFC 8259](https://www.rfc-editor.org/rfc/rfc8259)
- [Manual de dpkg-deb en Debian 13](https://manpages.debian.org/trixie/dpkg/dpkg-deb.1.en.html)
