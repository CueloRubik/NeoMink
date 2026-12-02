# Mink

Mink es un motor 2D para Linux amd64 escrito en Nim, con SDL3 como backend. La **Pre-Alfa 0.0.6** ejecuta proyectos locales de confianza y trae los archivos que la VM necesita para ejecutar juegos sin instalar Nim.

## Compilar y empaquetar

Para desarrollar el motor se requieren Nim **2.2.4** con las fuentes del compilador, un compilador C y SDL3 **3.2.0 o posterior** con sus archivos de desarrollo. Coloca Nim en `.deps/nim-2.2.4` o apunta `MINK_NIM_ROOT` a su instalación. Configura `MINK_SDL_ROOT` o usa `.deps/sdl3`. Si SDL3 está instalada en el sistema, el script de compilación puede detectarla con `pkg-config`.

```sh
./scripts/build.sh
./tests/integration.sh
./tests/bundle.sh
./tests/home.sh
./scripts/bundle-linux.sh "$PWD/build/Mink"
```

Para empaquetar, la instalación de SDL3 debe tener `lib/libSDL3.so.0` y `LICENSE.txt`. El paquete incluye SDL3, sus avisos, los módulos internos de la VM de Nim y la API invitada. En esta etapa el lanzador y el instalador usan Python 3 del sistema. La biblioteca SDL3 enlaza con las bibliotecas gráficas y de audio del sistema que correspondan a la compilación utilizada.

## Instalar y ejecutar

```sh
./build/Mink/Instalar-Mink
~/.local/bin/mink --version
~/.local/bin/mink run --trusted ./examples/circuito-prisma
```

Si `~/.local/bin` está en tu PATH, puedes usar `mink` directamente. El instalador añade la aplicación al menú del escritorio y asocia los archivos `.mink` a su lanzador. Al abrir Mink sin argumentos aparece la ventana de inicio. Arrastra una carpeta con `main.nim` o un archivo `.mink` sobre esa ventana y confirma la ejecución. Mink vuelve a la ventana de inicio al cerrar el juego.

```sh
~/.local/bin/mink pack ./examples/circuito-prisma -o ./Circuito-Prisma.mink
~/.local/bin/mink verify ./Circuito-Prisma.mink
~/.local/bin/mink run --trusted ./Circuito-Prisma.mink
```

`pack` genera los mismos bytes para los mismos archivos. El destino debe estar fuera del proyecto y no puede existir. El empaquetador omite los directorios `.git` y `.vscode`. Los paquetes usan la firma `MINK0006`. El lector también acepta ZIP sin firma con extensión `.mink`.

`verify` comprueba la estructura, las rutas, los límites y el CRC de los archivos antes de abrir un paquete. Esta comprobación se realiza sin ejecutar el juego ni extraer archivos. La validación de sintaxis y el aislamiento del juego son objetivos separados.

Abre `examples/circuito-prisma` como carpeta de VS Code y busca la tarea **Mink: ejecutar proyecto** con **Terminal → Ejecutar tarea**. En Circuito Prisma debes recoger los fragmentos dorados, esquivar drones y alcanzar la salida de los tres sectores. Usa las flechas para moverte, P para pausar, R para reiniciar y Escape para salir.

En `examples/snake` está **Snake Brasa**. Recoge brasas, evita las paredes y supera tu récord cuando el tablero gana obstáculos y la serpiente acelera.

## Estado del motor

El juego empieza en `main.nim`. Los callbacks opcionales son `load()`, `keyPressed(key: string)`, `keyReleased(key: string)`, `update(dt: float)`, `draw()` y `shutdown()`. El estado de `mink.keyDown` cambia antes de invocar cada callback. El motor ignora repeticiones del sistema y libera las teclas mantenidas al perder el foco. `mink.readText("ruta.txt")` lee un recurso UTF-8 de hasta 1 MiB dentro de `assets/`. Sin manifiesto, la ventana se titula «Mink» y mide 800 × 450. Con `mink.json`, esta versión lee `mink` (formato `0.1.0`), `title`, `width` y `height`.

El binario vive en `src/`, la API invitada en `guest/`, el lanzador y la integración de Linux en `packaging/linux/` y las pruebas en `tests/`. El soporte de archivos `.mink` de esta pre-alfa usa un directorio temporal. La hoja de ruta define la transición al contenedor nativo y la sintaxis conforme.

- [Hoja de ruta](docs/hoja-de-ruta.md)
- [Especificación normativa 0.1.0](docs/mink-0.1.0.md)
- [Validación de la VM y prueba reproducible](docs/viabilidad-vm-0.1.0.md)
