# Nexum

Nexum es un motor 2D para Linux amd64 escrito en Nim, con un puente en C para SDL3. **Pre-Alfa 0.0.1** abre proyectos locales de confianza desde una carpeta. El motor carga `main.nim` y sus módulos en la VM de Nim, mantiene el estado entre llamadas y gestiona la ventana, el teclado y el renderizado.

## Compilar y ejecutar

Se requieren Nim **2.2.4** con sus fuentes de compilador, un compilador C y SDL3 **3.2.0 o posterior** con sus archivos de desarrollo. Coloca la distribución oficial de Nim en `.deps/nim-2.2.4` o configura `NEXUM_NIM_ROOT`. Para una instalación local de SDL3 con directorios `include` y `lib`, configura `NEXUM_SDL_ROOT` o usa `.deps/sdl3`. El script también detecta SDL3 mediante `pkg-config`.

```sh
./scripts/build.sh
./build/nexum --version
./build/nexum run --trusted ./examples/marker
./tests/integration.sh
```

Mueve el marcador con las flechas y sal con Escape. El ejecutable de desarrollo usa el árbol de bibliotecas de Nim y el directorio `guest/` de la ubicación de compilación.

Un proyecto empieza en `main.nim`. Sin manifiesto, la ventana se titula «Nexum» y mide 800 × 450. Si incluyes `nexum.json`, esta versión lee `nexum` (formato `0.1.0`), `title`, `width` y `height`.

## Motor y API

| Ubicación | Responsabilidad |
|---|---|
| `src/nexum.nim` | Entrada CLI y códigos de salida |
| `src/nexum/project/` | Carga de carpetas y configuración de ventana |
| `src/nexum/runtime/` | Adaptador VM, estado de sesión y bucle de juego |
| `src/nexum/platform/` | Puente nativo, ventana, teclado y renderizador SDL3 |
| `guest/` | Firmas de la API `nx` que importa el juego |
| `tests/` | Pruebas de integración con el renderizador software |

Los callbacks opcionales de la pre-alfa son `load()`, `update(dt: float)`, `draw()` y `shutdown()`. Cada frame procesa eventos, actualiza, limpia, dibuja y presenta. La API incluye `nx.log`, `nx.quit`, `nx.keyDown`, `nx.width`, `nx.height`, `nx.clear` y `nx.fillRect`. Las operaciones de dibujo están limitadas a `draw`.

`--trusted` habilita el uso de Nim en la VM dentro del mismo proceso, exclusivamente para código local de confianza. El frontend restringido, los callbacks de teclado, las texturas, el aislamiento del trabajador, los archivos `.nexum` y la distribución ELF/DEB quedan pendientes de implementación.

- [Especificación normativa 0.1.0](docs/nexum-0.1.0.md)
- [Validación de la VM y prueba reproducible](docs/viabilidad-vm-0.1.0.md)
