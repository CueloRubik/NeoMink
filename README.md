# Nexum

Nexum es el diseño de un runtime 2D para Linux amd64. Un juego empieza en `main.nim`, usa el perfil de lenguaje Nexum y puede abrirse desde una carpeta o desde un ZIP con extensión `.nexum`. El anfitrión ejecuta el juego en una VM y se encarga de la ventana, el dibujo y la entrada mediante SDL3.

- [Especificación normativa 0.1.0](docs/nexum-0.1.0.md)
- [Validación de la VM y prueba reproducible](docs/viabilidad-vm-0.1.0.md)

La prueba local de Nim 2.2.4 confirmó imports, llamadas entre anfitrión y VM y estado persistente entre callbacks. La CLI, la API de juegos y los formatos de distribución están especificados para su implementación. Ejemplo de flujo previsto:

```sh
nexum run ./mi-juego
nexum pack ./mi-juego -o ./mi-juego.nexum
nexum run ./mi-juego.nexum
nexum build ./mi-juego.nexum
```

`build` prepara un ejecutable con runtime y juego integrado, además de un paquete Debian. El juego sigue ejecutándose en la VM. La primera plataforma objetivo es Debian 13 amd64 con sesión gráfica en Linux.

Las especificaciones se guardan por versión en `docs/`. Cada revisión publicada conserva su archivo y su historial Git. El README apunta a la revisión vigente. La extensión `.nim` identifica el formato de fuente inspirado en Nim. La compatibilidad se mide contra el perfil de Nexum y su suite de conformidad.
