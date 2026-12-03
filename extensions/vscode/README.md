# NeoFerret para VS Code

Herramientas de edición para proyectos de NeoFerret escritos en Nim. La extensión funciona desde NeoFerret 0.0.16 para todos los comandos. El resaltado y las sugerencias funcionan aunque el motor no esté instalado.

- Resaltado propio para las llamadas de la API, los callbacks y la sintaxis Nim que se usa en los juegos.
- Autocompletado para `neoferret.`, plantillas de callbacks, nombres de teclas en `keyDown("…")` y botones de ratón y símbolos del archivo.
- Descripciones al pasar el cursor, firmas con indicación del parámetro activo y fases de la API.
- Esquema de símbolos y salto a declaraciones locales o exportaciones de módulos del proyecto.
- Avisos para firmas de callbacks, declaraciones duplicadas y callbacks sin exportar en `main.nim`.
- Fragmentos `nf-game`, `nf-texture`, `nf-region`, `nf-click`, `nf-state` y `nf-input`.
- Comandos para ejecutar, empaquetar y verificar `.nfapp` y diagnosticar la instalación.

## Empezar

Abre la carpeta que contiene `neoferret.json` y `main.nim`. La extensión también detecta un archivo que importa `neoferret`. Para activar el modo manualmente, elige **NeoFerret: activar modo en el archivo** en la paleta. Puedes desactivar la detección con `neoferret.autoDetect`. Los archivos Nim ajenos al proyecto conservan su modo de lenguaje.

Usa el botón ▶ del editor o el comando **NeoFerret: ejecutar proyecto**. La extensión encuentra el motor en `~/.local/bin/neoferret` o en el PATH. Puedes especificar la ruta con `neoferret.executablePath`. Los comandos usan procesos de VS Code y requieren un espacio de trabajo de confianza.

Los fallos Nim con ubicación se muestran en **Problemas** al ejecutar el juego desde VS Code. El análisis local se limita a construcciones locales reconocibles. La resolución de macros, las comprobaciones globales de tipos y los diagnósticos del compilador siguen a cargo del motor. [Documentación de NeoFerret](https://github.com/CueloRubik/NeoFerret/blob/main/docs/guia-programacion.md)
