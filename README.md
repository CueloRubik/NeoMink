# Nexum

Nexum es un motor 2D para Linux amd64 escrito en Nim, con SDL3 como backend. La **Pre-Alfa 0.0.3** ejecuta proyectos locales de confianza y trae los archivos que la VM necesita para ejecutar juegos sin instalar Nim.

## Compilar y empaquetar

Para desarrollar el motor se requieren Nim **2.2.4** con las fuentes del compilador, un compilador C y SDL3 **3.2.0 o posterior** con sus archivos de desarrollo. Coloca Nim en `.deps/nim-2.2.4` o apunta `NEXUM_NIM_ROOT` a su instalación. Configura `NEXUM_SDL_ROOT` o usa `.deps/sdl3`. Si SDL3 está instalada en el sistema, el script de compilación puede detectarla con `pkg-config`.

```sh
./scripts/build.sh
./tests/integration.sh
./tests/bundle.sh
./scripts/bundle-linux.sh "$PWD/build/Nexum"
```

Para empaquetar, la instalación de SDL3 debe tener `lib/libSDL3.so.0` y `LICENSE.txt`. El paquete incluye SDL3, sus avisos, los módulos internos de la VM de Nim y la API invitada. En esta etapa el lanzador y el instalador usan Python 3 del sistema. La biblioteca SDL3 enlaza con las bibliotecas gráficas y de audio del sistema que correspondan a la compilación utilizada.

## Instalar y ejecutar

```sh
./build/Nexum/Instalar-Nexum
~/.local/bin/nexum --version
~/.local/bin/nexum run --trusted ./examples/marker
```

Si `~/.local/bin` está en tu PATH, puedes usar `nexum` directamente. El instalador añade la aplicación al menú del escritorio y asocia los archivos `.nexum` a su lanzador. Al abrir Nexum sin argumentos aparece la ventana de inicio. Arrastra una carpeta con `main.nim` o un archivo `.nexum` sobre esa ventana y confirma la ejecución. Nexum vuelve a la ventana de inicio al cerrar el juego.

```sh
~/.local/bin/nexum pack ./examples/marker -o ./Marcador.nexum
~/.local/bin/nexum run --trusted ./Marcador.nexum
```

`pack` genera los mismos bytes para los mismos archivos. El destino debe estar fuera del proyecto y no puede existir. El empaquetador omite los directorios `.git` y `.vscode`. Los paquetes nuevos usan la firma `NEXUM003` y Nexum también lee los paquetes de la pre-alfa anterior.

Abre `examples/marker` como carpeta de VS Code y busca la tarea **Nexum: ejecutar proyecto** con **Terminal → Ejecutar tarea**. El ejemplo se controla con las flechas y se cierra con Escape.

## Estado del motor

El juego empieza en `main.nim`. Los callbacks opcionales son `load()`, `update(dt: float)`, `draw()` y `shutdown()`. La API incluye `nx.log`, `nx.quit`, `nx.keyDown`, `nx.width`, `nx.height`, `nx.clear`, `nx.fillRect`, `nx.len`, `nx.toFloat` y `nx.toInt`. Sin manifiesto, la ventana se titula «Nexum» y mide 800 × 450. Con `nexum.json`, esta versión lee `nexum` (formato `0.1.0`), `title`, `width` y `height`.

El binario vive en `src/`, la API invitada en `guest/`, el lanzador y la integración de Linux en `packaging/linux/` y las pruebas en `tests/`. El soporte de archivos `.nexum` de esta pre-alfa usa un directorio temporal. La hoja de ruta define la transición al contenedor nativo y la sintaxis conforme.

- [Hoja de ruta](docs/hoja-de-ruta.md)
- [Especificación normativa 0.1.0](docs/nexum-0.1.0.md)
- [Validación de la VM y prueba reproducible](docs/viabilidad-vm-0.1.0.md)
