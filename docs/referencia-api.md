# API, formatos y comandos de NeoFerret 0.0.16

Para escribir tu primer proyecto y conocer la sintaxis, consulta la [guía de programación](guia-programacion.md). Esta referencia cubre la API instalada. La [especificación 0.1.0](neoferret-0.1.0.md) documenta el perfil planeado.

## Ciclo de vida

Exporta desde `main.nim` solo los callbacks que necesites. Conserva sus firmas y declara el estado persistente en variables del módulo.

```nim
proc load*() =
  discard

proc keyPressed*(key: string) =
  discard

proc keyRepeated*(key: string) =
  discard

proc keyReleased*(key: string) =
  discard

proc textEntered*(text: string) =
  discard

proc textEditing*(text: string) =
  discard

proc update*(dt: float) =
  discard

proc draw*() =
  discard

proc shutdown*() =
  discard
```

1. El motor evalúa el módulo, busca los callbacks exportados y verifica sus firmas.
2. Abre una ventana de tamaño lógico fijo y llama a `load`.
3. Cada cuadro procesa hasta 256 eventos SDL y llama a `update(dt)`. Limpia a negro, llama a `draw` y presenta.
4. Un cierre normal llama a `shutdown`. Un fallo fatal omite ese callback y el motor libera las texturas.

`dt` es el tiempo entre cuadros en segundos, parte de `0.0` y se acota a `0.25`. El bucle intenta limitarse a 60 cuadros por segundo. El estado de una tecla cambia antes de invocar su callback. Las repeticiones automáticas llaman únicamente a `keyRepeated` mientras la tecla sigue mantenida y la ventana tiene foco. Al perder foco, las teclas mantenidas se liberan en orden alfabético. Un `quit` permite terminar el callback actual y omite las fases posteriores del cuadro. La ventana se cierra normalmente con Escape si el juego solicita `quit` al recibir esa tecla.

## API completa del módulo neoferret

**Vivo** abarca `load`, los callbacks de teclado y texto, `update` y `draw`. **Todos** incluye también `shutdown`. La fase se conserva al invocar procedimientos auxiliares.

| Firma | Fase | Efecto |
|---|---|---|
| `type Texture = distinct int` | Valor | Identidad de una textura. Guarda, copia y compara identificadores obtenidos mediante la API. |
| `noTexture: Texture` | Valor | Constante para inicializar una variable sin textura. |
| `a == b: bool` para dos `Texture` | Todos | Igualdad por identidad. Liberar una textura no cambia el valor de sus identificadores. |
| `log(message: string)` | Todos | Escribe una línea a stderr. Escapa controles ASCII y admite hasta 8192 bytes. |
| `quit()` | Vivo | Solicita cierre normal. Puede llamarse más de una vez. |
| `width(): int`, `height(): int` | Todos | Tamaño lógico de la ventana. |
| `keyDown(key: string): bool` | Vivo | Estado de una tecla física. |
| `setTextInput(enabled: bool)` | `load`, entrada, `update` | Habilita o deshabilita la entrada de texto en la ventana. |
| `setTextInputArea(x, y, w, h, cursor: int)` | `load`, entrada, `update` | Posiciona la composición del método de entrada. |
| `modifierDown(name: string): bool` | Vivo | Estado de `shift`, `ctrl` o `alt` según el último evento de teclado con foco. |
| `textCursorX(text: string; index, scale: int): float` | Vivo | Posición X lógica del cursor en un límite UTF-8. |
| `textIndexAt(text: string; x: float; scale: int): int` | Vivo | Límite UTF-8 más cercano a X, medida desde el origen del texto. |
| `setDrawClip(x, y, w, h: int)` | `draw` | Recorta el dibujo posterior a un rectángulo lógico dentro de la ventana. |
| `resetDrawClip()` | `draw` | Quita el recorte. Cada cuadro empieza sin recorte. |
| `mouseInside(): bool` | Vivo | El puntero está dentro del área lógica y la ventana tiene foco. |
| `mouseX(): float`, `mouseY(): float` | Vivo | Posición lógica del puntero. Devuelve `-1.0` por eje fuera del área activa. |
| `mouseDown(button: string): bool` | Vivo | El botón está mantenido. |
| `mousePressed(button: string): bool` | Vivo | Se recibió una pulsación del botón en este cuadro. |
| `mouseReleased(button: string): bool` | Vivo | Se recibió una liberación del botón en este cuadro. |
| `isApplication(): bool` | Todos | Indica si el manifiesto declara `kind: app`. |
| `loadState(): string` | `load`, `update` | Recupera el texto previamente guardado por el ID de la aplicación. |
| `saveState(text: string)` | `load`, `update`, `shutdown` | Guarda el estado persistente de la aplicación mediante reemplazo atómico. |
| `drawText(text: string; x, y: float; scale, r, g, b, a: int)` | `draw` | Dibuja una línea Unicode con tipografía vectorial. |
| `len(text: string): int` | Todos | Cantidad de bytes del texto. |
| `toFloat(value: int): float` | Todos | Conversión a flotante. Los enteros grandes pueden redondearse. |
| `toInt(value: float): int` | Todos | Trunca hacia cero. Rechaza infinitos, NaN o valores fuera de `int64`. |
| `readText(path: string): string` | Vivo | Lee un recurso UTF-8 de hasta 1 MiB. |
| `loadTexture(path: string): Texture` | `load`, `update` | Lee un BMP y crea una textura nueva. |
| `freeTexture(texture: Texture)` | `load`, `update`, `shutdown` | Destruye la textura e invalida todas las copias de su identificador. |
| `textureWidth(texture: Texture): int`, `textureHeight(texture: Texture): int` | Vivo | Dimensiones originales en píxeles. |
| `clear(r, g, b, a: int)` | `draw` | Sustituye el color del fondo. |
| `fillRect(x, y, w, h: float; r, g, b, a: int)` | `draw` | Dibuja un rectángulo con mezcla alfa. |
| `drawTexture(texture: Texture; x, y, w, h: float)` | `draw` | Dibuja la textura entera. |
| `drawTextureRegion(texture: Texture; sx, sy, sw, sh: int; x, y, w, h: float)` | `draw` | Dibuja una región del atlas. Introducida en 0.0.10. |

Las teclas canónicas son `a` a `z`, `0` a `9`, `space`, `enter`, `escape`, `tab`, `backspace`, `delete`, `home`, `end`, `left`, `right`, `up` y `down`. El motor usa la posición física de la tecla y entrega los nombres en minúscula. `keyDown` admite el mismo nombre en mayúsculas y rechaza nombres desconocidos.

Los colores RGBA van de 0 a 255. Las coordenadas se miden desde la esquina superior izquierda, con X a la derecha e Y hacia abajo. La salida mantiene la relación de aspecto. X e Y admiten valores negativos. Cada componente del destino debe ser finito y estar entre −1 048 576 y 1 048 576. El ancho y el alto son no negativos. Un lado de destino de cero omite el dibujo después de validar los argumentos.

### Entrada de texto

Activa `setTextInput(true)` al enfocar un campo editable y desactívala con `setTextInput(false)` al dejarlo. NeoFerret empieza con la entrada de texto desactivada. Los callbacks de texto reciben eventos en orden, mientras la ventana tiene foco y la entrada está habilitada.

- `textEntered(text)` recibe texto UTF-8 confirmado. Un evento puede contener varios caracteres.
- `textEditing(text)` recibe la composición provisional. Una cadena vacía permite limpiar la vista previa. Mantén la composición separada del valor guardado.
- `setTextInputArea(x, y, w, h, cursor)` usa coordenadas lógicas enteras. El rectángulo debe caber en la ventana y sus lados deben ser positivos. `cursor` es el desplazamiento horizontal desde `x`, entre 0 y `w`. El entorno de escritorio puede usar el área para colocar el selector de candidatos.

Usa los callbacks de teclado para navegación y edición, como Tab y Retroceso. El runtime entrega texto, posición del área y teclas físicas. El proyecto implementa el control editable y decide cómo mostrar el cursor, la selección y la composición. [Ficha rápida](../examples/ficha-rapida/main.nim) mueve el cursor y selecciona con teclado o ratón.

Las funciones de geometría usan la misma tipografía que `drawText`. `textCursorX` acepta índices en bytes, incluidos 0 y la longitud completa, y rechaza índices dentro de un punto de código UTF-8. Ambas funciones admiten una línea sin controles de hasta 2048 bytes y escala de 1 a 8.

### Controles reutilizables

El módulo `neoferret_ui` incluye `Bounds` (rectángulo entero) y `Color` (RGB). Inicializa los controles en `load`.

| Control | Uso |
|---|---|
| `Button` | `initButton(box, caption)` mide el texto. `clicked(button)` consulta el clic del cuadro y `drawButton(button, focused, primary)` lo dibuja. |
| `TextField` | `initTextField(box, value, limit)` recibe un valor inicial. El límite va de 1 a 128 bytes. `text(field)` recupera el valor. `insert` y `editKey` devuelven si el texto cambió. |
| Puntero | `startPointer(field, x)`, `movePointer(field, x)` y `stopPointer(field)` gestionan la selección. `syncInputArea(field)` sitúa la composición del método de entrada cerca del cursor. |
| Composición | `preview(field, text)`, `composing(field)`, `drawComposition(field, x, y)` y `endInteraction(field)` gestionan el texto provisional. |
| Foco | `nextFocus(current, count, backwards)` recorre la lista circular de controles. La aplicación conserva el índice de foco y activa la entrada cuando corresponde. |
| Dibujo | `drawField(field, focused)`, `area(box, color)` y `label(text, x, y, scale, color)` usan coordenadas lógicas. |

Los campos son de una línea. Las flechas y el borrado recorren puntos de código UTF-8. El resaltado de selección está pensado para texto de izquierda a derecha. La edición por grafemas, el texto bidireccional y el portapapeles siguen en la hoja de ruta.

### Aplicaciones, estado y texto

Desde 0.0.14, el manifiesto acepta `"kind": "app"` o `"kind": "game"`. Si omites el campo, NeoFerret ejecuta el proyecto como juego. Para una aplicación, el `id` debe tener 1 a 64 caracteres ASCII en minúscula, dígitos o guiones, con un carácter alfanumérico al comienzo y al final.

`loadState` devuelve una cadena vacía si aún no hay datos. `saveState` acepta texto UTF-8 sin NUL, hasta 64 KiB. Los datos se guardan en `$XDG_DATA_HOME/neoferret/state/<id>/state.txt`, o bajo `~/.local/share` si no hay una ruta XDG absoluta. El proyecto editable y su paquete comparten estado si declaran el mismo `id`. Si varias instancias guardan con el mismo ID, prevalece la última escritura completada. El guardado es síncrono y conviene llamarlo cuando cambia el estado, no cada cuadro.

`drawText` admite hasta 2048 bytes UTF-8 en una línea sin caracteres de control, con escala entera de 1 a 8 y color RGBA. Cada paso de escala corresponde a 12 píxeles lógicos. El sistema compone los caracteres y selecciona fuentes de respaldo cuando están disponibles. Las etiquetas se reutilizan entre cuadros. La edición de texto y el foco de controles se mantienen en la [hoja de ruta](hoja-de-ruta.md).

### Ratón

Desde 0.0.12, el ratón usa las mismas coordenadas lógicas que el dibujo. Las franjas fuera del área de juego, la salida del puntero y la pérdida de foco invalidan la posición. Al salir, los botones mantenidos se liberan. Las funciones aceptan `left`, `middle` y `right` sin distinguir mayúsculas. Otros nombres producen un error.

Las transiciones se acumulan durante cada cuadro. Una pulsación y liberación rápidas pueden hacer verdaderas ambas consultas. Consultar una transición no la consume. La posición corresponde al último evento procesado, incluso si se movió después de pulsar. Para aplicar acciones una sola vez, consulta las transiciones desde `update`.

```nim
proc textEntered*(text: string) =
  discard

proc textEditing*(text: string) =
  discard

proc update*(dt: float) =
  if neoferret.mouseInside() and neoferret.mousePressed("left"):
    let x = neoferret.mouseX()
    let y = neoferret.mouseY()
    # Comprueba si (x, y) está dentro de un botón del juego.
    discard
```

### Atlas de sprites

Un atlas es una sola textura con varios dibujos en posiciones conocidas. El origen `(sx, sy)` está en píxeles de la textura. Usa tamaños enteros positivos para `sw` y `sh`. La región completa debe caber en la imagen. `(x, y, w, h)` indica dónde dibujarla y a qué tamaño.

```nim
# Segundo cuadro de una fila de cuatro, con celdas de 24 × 24.
neoferret.drawTextureRegion(atlas, 24, 0, 24, 24, 50.0, 30.0, 96.0, 96.0)
```

[Atlas Orbital](../examples/atlas-orbital/main.nim) carga un atlas en `load`, actualiza el índice del cuadro en `update` y libera la textura en `shutdown`. Una textura se escala con vecino más próximo para mantener bordes de píxel nítidos. Dibujar con `noTexture` o con un identificador liberado produce un error.

### Recursos

Coloca los archivos bajo `assets/`. Llama, por ejemplo, a `neoferret.readText("maps/nivel1.txt")` sin anteponer `assets/`. Usa rutas relativas separadas con `/`, hasta 240 bytes, máximo 32 componentes. Cada componente tiene hasta 63 caracteres ASCII. Debe empezar por letra, número o guion bajo y solo puede contener esos caracteres, puntos y guiones. El lector rechaza enlaces y entradas que no sean archivos regulares. Los textos preservan saltos de línea y deben estar en UTF-8 sin BOM ni NUL.

Para imágenes usa BMP de Windows BI_RGB con cabecera de 40 bytes, 24 o 32 bits y dimensiones de 1 a 4096 píxeles por eje. El cuarto byte de BI_RGB de 32 bits se ignora, por lo que los sprites BMP son opacos. El motor admite 256 texturas activas y contabiliza hasta 128 MiB a cuatro bytes por píxel. Varias cargas del mismo archivo producen identificadores distintos. El renderizador también puede imponer límites propios.

## Manifiesto de proyecto

```json
{
  "neoferret": "0.1.0",
  "id": "mi-juego",
  "version": "1.0.0",
  "title": "Mi juego",
  "width": 640,
  "height": 360,
  "maintainer": "Equipo del juego <games@example.org>"
}
```

El archivo se llama `neoferret.json`. En 0.0.10 el motor lee `neoferret`, `title`, `width` y `height`. Los demás campos identifican el juego y su versión. `neoferret` es la versión declarada del formato del proyecto y permanece en `0.1.0`. Los máximos son 16 KiB de JSON, 120 bytes UTF-8 para el título sin caracteres de control y dimensiones entre 1 y 4096. Si omites el manifiesto, la ventana usa el título NeoFerret y 800 × 450.

## Comandos instalados

| Comando | Uso |
|---|---|
| `neoferret` o `neoferret --welcome` | Abre la ventana de inicio para arrastrar un juego. |
| `neoferret --help`, `neoferret --version` | Muestra ayuda o versión. |
| `neoferret new MiJuego` | Crea una carpeta nueva con plantilla de juego. Protege destinos existentes. |
| `neoferret new --app MiAplicacion` | Crea una aplicación con manifiesto y un ejemplo de estado persistente. |
| `neoferret MiJuego` o `neoferret MiJuego.nfapp` | Abre el juego en modo gráfico con confirmación. |
| `neoferret run --trusted MiJuego` | Ejecuta un proyecto local de confianza. También acepta un paquete `.nfapp`. |
| `neoferret pack MiJuego -o MiJuego.nfapp` | Genera un paquete reproducible sin sobrescribir. Sin `-o`, usa el nombre de la carpeta. Guarda en el directorio actual si queda fuera del proyecto, o junto a la carpeta del juego si ejecutas el comando desde dentro. |
| `neoferret info MiJuego` | Devuelve JSON con `kind`, `files` y `manifest`. En paquetes comprueba integridad primero. |
| `neoferret verify MiJuego.nfapp` | Verifica el formato, las rutas, los límites y el CRC sin extraer ni ejecutar. |
| `neoferret doctor [--json]` | Comprueba el ejecutable, la VM, la API invitada y SDL3. |

`pack` escribe la firma `NFAPP015` seguida de una estructura ZIP con entradas de archivo almacenadas sin compresión. Omite directorios `.git` y `.vscode`, ordena las entradas y escribe fechas reproducibles. El lector también admite ZIP sin firma con extensión `.nfapp` y puede abrir paquetes `.nfp` y `.nfgame` de versiones anteriores. Solo se generan paquetes con la extensión nueva. Cada archivo admite hasta 64 MiB, el paquete admite hasta 256 MiB tanto en disco como para la suma de entradas expandidas y el límite es de 4096 entradas. La validación de integridad no comprueba la sintaxis del juego. Al ejecutar un paquete se prepara un directorio temporal privado para la VM.

## VS Code

Guarda esto en `.vscode/tasks.json` dentro de tu proyecto. Abre la carpeta y elige **Terminal → Ejecutar tarea → NeoFerret: ejecutar proyecto**.

```json
{
  "version": "2.0.0",
  "tasks": [
    {
      "label": "NeoFerret: ejecutar proyecto",
      "type": "process",
      "command": "${env:HOME}/.local/bin/neoferret",
      "args": ["run", "--trusted", "${workspaceFolder}"],
      "problemMatcher": []
    }
  ]
}
```

## Diagnósticos

| Código de salida | Prefijo | Dónde mirar |
|---|---|---|
| 0 | — | Ejecución o comprobación correcta. |
| 1 | — | El usuario canceló la confirmación gráfica. |
| 2 | NF02 | Sintaxis de terminal o argumentos. Algunos subcomandos muestran `Uso:` directamente. |
| 3 | NF03 | Ruta, manifiesto, paquete, límites o lectura del proyecto. |
| 4 | NF04 | Código Nim, dependencias, firma de callback o preparación de la VM. |
| 5 | NF05 | Ejecución, fase incorrecta, geometría, recurso inválido o textura revocada. |
| 6 | NF06 | SDL, ventana o renderizador. |

Los diagnósticos de programación llegan a stderr y pueden incluir archivo, línea y columna. Si el código falla en una fase de renderizado o de carga, revisa primero la firma del callback y el lugar donde se invoca la API. Compara la [especificación planeada](neoferret-0.1.0.md) antes de contar con comportamientos futuros como el aislamiento de juegos, la carga de PNG o el perfil de tipos y sintaxis propio.
