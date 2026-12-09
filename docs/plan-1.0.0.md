# Plan de NeoMink hasta la 1.0.0

El plan parte de `0.1.0-alpha.22` y tiene **8 hitos de versión**, contando la propia **1.0.0**. RC.1 prepara la publicación. La promoción a **1.0.0** queda sujeta a la validación del artefacto de distribución. Cada candidata se desarrolla por separado. Las correcciones de un bloque se integran en la misma rama de candidata mientras sea viable. Cada promoción depende del criterio de cierre. Una prueba bloqueante aplaza la fase y cualquier cambio del calendario de versiones se registra aquí.

```mermaid
flowchart TD
    A22["Alpha.22 · escritorio e historial nativos"] --> A23["1 · Alpha.23 · instalador nativo implementado"]
    A23 --> A24["2 · Alpha.24 · diagnóstico y flujo de proyectos implementados"]
    A24 --> A25["3 · Alpha.25 · constructor portátil implementado"]
    A25 --> A26["4 · Alpha.26 · paquetes Debian implementados"]
    A26 --> B1["5 · Beta.1 · CLI Mink y estabilización del SDK"]
    B1 --> B2["6 · Beta.2 · audio corregido y validación en Ubuntu"]
    B2 --> RC["7 · RC.1 · preparar publicación"]
    RC --> Stable["8 · 1.0.0 · estable"]
```

| N.º | Versión | Qué se entrega | Criterio de cierre |
|---|---|---|---|
| 1 | `0.1.0-alpha.23` | Instalador nativo por usuario. Instala y actualiza sin sudo, registra el icono y la asociación `.mink`, conserva versiones previas y activa la nueva solo después de validarla. | Instalación nueva, actualización interrumpida y reversión en un directorio de prueba. El estado de las aplicaciones y la versión anterior se conservan. |
| 2 | `0.1.0-alpha.24` | Completar el flujo sin herramientas de desarrollo externas. Unificar selección de proyectos y plantillas de un solo `main.nim`, estabilizar configuración e identidad, añadir diagnósticos nativos, usar portal y diálogo interno según disponibilidad, y cerrar el inventario de bibliotecas, fuentes y licencias del paquete. | Crear, abrir, ejecutar e inspeccionar un proyecto con Unicode y espacios, con bibliotecas privadas localizadas tras mover la carpeta y sin Nim, compilador C, Python ni Zenity en el flujo habitual. |
| 3 | `0.1.0-alpha.25` | `mink build` para una aplicación de escritorio con nombre, icono e identidad de guardado, en carpeta o ZIP portátil. Añadir una aplicación de referencia con varias vistas, formularios, apertura de documentos y guardado. | Construir y abrir la aplicación en un entorno compatible sin NeoMink instalado. Comprobar estado persistente, resultado reproducible y destino protegido. |
| 4 | `0.1.0-alpha.26` | Generar paquetes `.deb` sin depender de un compilador ni de `dpkg-deb` en el equipo de desarrollo del usuario. Incluir versión, arquitectura, iconos, menú y dependencias documentadas. | Instalar, actualizar y retirar el `.deb` con el gestor del sistema, con los datos de usuario intactos. |
| 5 | `1.0.0-beta.1` | Congelar el SDK público. Completar guía, referencia de sintaxis y del API, ejemplos y compatibilidad. Actualizar la extensión de VS Code si cambia el catálogo de símbolos, validación o tareas. Ejecutar la batería agrupada de las alfas. | Crear un proyecto, comprobarlo, ejecutarlo, generar un `.mink`, verificarlo y distribuirlo desde el flujo habitual. Probar paquetes heredados, configuración, estado, límites y limpieza. |
| 6 | `1.0.0-beta.2` | Corregir los fallos del bloque y validar la instalación sin red en Ubuntu 24.04 amd64 limpio. Ejercitar X11, Wayland, audio, archivos, fuentes, teclado, ratón, asociación e iconos. Revisar las garantías y fallos del modo aislado explícito. | Instalar sin herramientas de desarrollo, ejecutar la aplicación en otro sistema limpio, actualizar y volver a una versión previa. Registrar resultados y explicar limitaciones de plataforma. Esta fase admite pruebas directas en el equipo del usuario con entornos o directorios separados. |
| 7 | `1.0.0-rc.1` | Construir la candidata de publicación. Preparar GitHub Pages, notas de migración, binarios, SHA-256, inventario de dependencias y licencias. Inventariar ramas, preservar los hitos históricos y organizar el repositorio con `main` y `development`. Mantener `main` como rama de publicación de estables. | Repetir la aceptación sobre los mismos artefactos que se publicarían y confirmar que las instrucciones funcionan de principio a fin. |
| 8 | `1.0.0` | Publicar en GitHub Releases y activar GitHub Pages como índice de descarga, documentación e historial. Promover la versión aprobada a `main` y usar la rama `development` para el siguiente bloque. Actualizar la instalación local del usuario con la estable. | Publicar solo si la candidata aprobó las pruebas obligatorias y los archivos publicados coinciden con sus sumas. La publicación utiliza la organización de ramas preparada en RC.1. |

## Alcance de la primera estable

NeoMink 1.0.0 será un SDK de escritorio para Ubuntu 24.04 amd64. Un proyecto puede empezar con `main.nim`. El flujo estable incluye crear, abrir, validar, ejecutar, empaquetar y distribuir aplicaciones sin una instalación independiente de Nim, C, Python o Zenity. La ejecución de confianza y el aislamiento solicitado explícitamente conservan sus requisitos y comportamientos documentados.

Las fuentes de proyecto TTF y OTF están previstas para 1.1.0. El primer bloque añadirá carga desde assets/, dibujo y medición con la fuente elegida.

Android APK, una interfaz C pública ampliada y la compilación de Nim a ejecutables nativos independientes del runtime tienen hitos propios posteriores. Otras distribuciones y arquitecturas adquieren soporte cuando superan su propia matriz de pruebas. La 1.0.0 se publica cuando cumple los criterios, sin una fecha fijada por el número de candidatas.

La candidata incorpora las prioridades de las notas de desarrollo al [roadmap](roadmap.md#desktop-priorities-after-10). La estable conserva el alcance de Ubuntu. Los bloqueos reproducibles de instalación, uso o rendimiento para el flujo que se publica se corrigen antes de promover.

[Especificación y matriz de aceptación](../README.md#priority-engineering-specification-standalone-neomink-and-manifest-free-projects) · [Ramas y publicación](release-process.md)
