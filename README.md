# NeoFerret

NeoFerret es un runtime de aplicaciones y juegos 2D para Linux amd64 escrito en Nim, con SDL3 como backend. La **Pre-Alfa 0.0.16** ejecuta proyectos locales de confianza y trae los archivos que la VM necesita para ejecutar proyectos sin instalar Nim.

Consulta la [guía de programación](docs/guia-programacion.md) y la [referencia de API, formatos y comandos](docs/referencia-api.md). La versión 0.0.10 añade regiones de textura para atlas de sprites. Prueba [Atlas Orbital](examples/atlas-orbital/LEEME.md).

## Compilar y empaquetar

Para desarrollar el motor se requieren Nim **2.2.4** con las fuentes del compilador, un compilador C y SDL3 **3.2.0 o posterior** con sus archivos de desarrollo. Coloca Nim en `.deps/nim-2.2.4` o apunta `NEOFERRET_NIM_ROOT` a su instalación. Configura `NEOFERRET_SDL_ROOT` o usa `.deps/sdl3`. Si SDL3 está instalada en el sistema, el script de compilación puede detectarla con `pkg-config`.

```sh
./scripts/build.sh
./tests/integration.sh
./tests/bundle.sh
./tests/home.sh
./tests/app.sh
./scripts/bundle-linux.sh "$PWD/build/NeoFerret"
```

Para empaquetar, la instalación de SDL3 debe tener `lib/libSDL3.so.0` y `LICENSE.txt`. La tipografía de esta versión usa Pango y Cairo del sistema gráfico. Los selectores usan Zenity cuando está instalado. El paquete incluye SDL3, sus avisos, los módulos internos de la VM de Nim y la API invitada. En esta etapa el lanzador y el instalador usan Python 3 del sistema. La biblioteca SDL3 enlaza con las bibliotecas gráficas y de audio del sistema que correspondan a la compilación utilizada.

## Instalar y ejecutar

```sh
./build/NeoFerret/Instalar-NeoFerret
~/.local/bin/neoferret --version
~/.local/bin/neoferret run --trusted ./examples/circuito-prisma
```

Si `~/.local/bin` está en tu PATH, puedes usar `neoferret` directamente. El instalador añade la aplicación al menú del escritorio y asocia los archivos `.nfapp` a su lanzador. Al abrir NeoFerret sin argumentos aparece la ventana de inicio. Arrastra una carpeta con `main.nim` o un archivo `.nfapp` sobre esa ventana y confirma la ejecución. Usa Tab para elegir una acción y Enter para abrirla. NeoFerret vuelve al inicio al cerrar el proyecto.

```sh
~/.local/bin/neoferret pack ./examples/circuito-prisma -o ./Circuito-Prisma.nfapp
~/.local/bin/neoferret verify ./Circuito-Prisma.nfapp
~/.local/bin/neoferret run --trusted ./Circuito-Prisma.nfapp
```

`pack` genera los mismos bytes para los mismos archivos. El destino debe estar fuera del proyecto y no puede existir. El empaquetador omite los directorios `.git` y `.vscode`. Los paquetes usan la firma `NFAPP015`. El lector también acepta ZIP sin firma con extensión `.nfapp` y los paquetes de versiones anteriores.

`verify` comprueba la estructura, las rutas, los límites y el CRC de los archivos antes de abrir un paquete. Esta comprobación se realiza sin ejecutar el juego ni extraer archivos. La validación de sintaxis y el aislamiento del juego son objetivos separados.

Abre `examples/circuito-prisma` como carpeta de VS Code y busca la tarea **NeoFerret: ejecutar proyecto** con **Terminal → Ejecutar tarea**. En Circuito Prisma debes recoger los fragmentos dorados, esquivar drones y alcanzar la salida de los tres sectores. Usa las flechas para moverte, P para pausar, R para reiniciar y Escape para salir.

En `examples/snake` está **Snake Brasa**. Recoge brasas, evita las paredes y supera tu récord cuando el tablero gana obstáculos y la serpiente acelera.

## Estado del motor

El juego empieza en `main.nim`. Los callbacks opcionales son `load()`, `keyPressed(key: string)`, `keyReleased(key: string)`, `update(dt: float)`, `draw()` y `shutdown()`. El estado de `neoferret.keyDown` cambia antes de invocar cada callback. El motor ignora repeticiones del sistema y libera las teclas mantenidas al perder el foco. `neoferret.readText("ruta.txt")` lee un recurso UTF-8 de hasta 1 MiB dentro de `assets/`. Sin manifiesto, la ventana se titula «NeoFerret» y mide 800 × 450. Con `neoferret.json`, esta versión lee `neoferret` (formato `0.1.0`), `title`, `width` y `height`.

El binario vive en `src/`, la API invitada en `guest/`, el lanzador y la integración de Linux en `packaging/linux/` y las pruebas en `tests/`. El soporte de archivos `.nfapp` de esta pre-alfa usa un directorio temporal. La hoja de ruta define la transición al contenedor nativo y la sintaxis conforme.

- [Hoja de ruta](docs/hoja-de-ruta.md)
- [Especificación normativa 0.1.0](docs/neoferret-0.1.0.md)
- [Validación de la VM y prueba reproducible](docs/viabilidad-vm-0.1.0.md)

### Crear e inspeccionar proyectos

```sh
neoferret new MiJuego
neoferret info MiJuego
neoferret pack MiJuego -o MiJuego.nfapp
neoferret info MiJuego.nfapp
neoferret run --trusted MiJuego.nfapp
```

La plantilla se controla con las flechas. `info` devuelve JSON con el manifiesto y el número de archivos. Para un paquete, comprueba el contenido sin ejecutar el juego ni extraer archivos. Los paquetes creados por NeoFerret almacenan los archivos sin compresión.

### Texturas BMP y Estación Lumen

NeoFerret 0.0.9 puede cargar texturas BMP de Windows BI_RGB de 24 o 32 bits con cabecera de 40 bytes, hasta 4096 × 4096. Guarda los sprites en `assets/`, usa `loadTexture` en `load` o `update`, consulta su tamaño con `textureWidth` y `textureHeight` y dibuja con `drawTexture` en `draw`. `freeTexture` invalida las copias del identificador. El motor libera los recursos restantes cuando termina el juego.

**Estación Lumen** usa toda la API nueva. Recoge las balizas de dos sectores para abrir sus salidas. Los mapas son recursos de texto y el fondo cambia de textura al pasar de sector.

```sh
neoferret pack examples/estacion-lumen -o Estacion-Lumen.nfapp
neoferret run --trusted Estacion-Lumen.nfapp
```

## Extensión NeoFerret para VS Code

Abre la carpeta de un juego en VS Code. La extensión reconoce los proyectos con `neoferret.json` y los archivos que importan `neoferret`. Consulta sus [funciones e instrucciones](extensions/vscode/README.md).

```sh
./scripts/build-vsix.py ./NeoFerret-0.0.16.vsix
code --install-extension ./NeoFerret-0.0.16.vsix
```

El comando `neoferret doctor --json` comprueba el motor, la VM, la API invitada y SDL3 de la distribución local.

## Ratón y Faro de Cristal

La pre-alfa 0.0.12 añadió coordenadas lógicas del ratón, estado de botones y transiciones. El ejemplo [Faro de Cristal](examples/faro-cristal/LEEME.md) usa toda la API. VS Code ofrece autocompletado para los botones y el fragmento `nf-click`.

## Aplicaciones de escritorio

```sh
neoferret new --app MiAplicacion
neoferret run --trusted MiAplicacion
```

Un manifiesto con `"kind": "app"` habilita estado persistente por identificador. Usa `drawText` para dibujar texto Unicode. [Cuaderno de avance](examples/cuaderno-avance/LEEME.md) reúne dibujo, ratón, teclado y guardado. Consulta la [hoja de ruta para aplicaciones, C y Android](docs/hoja-de-ruta.md).

[Ficha rápida](examples/ficha-rapida/) usa los controles reutilizables de 0.0.16 para editar y guardar un título y una nota. Puedes mover el cursor, seleccionar y sustituir texto. La [referencia de entrada de texto](docs/referencia-api.md#entrada-de-texto) explica cómo recibir texto confirmado y provisional.
