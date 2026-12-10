# Continuar NeoMink

## 1.1.2

Minkify incorpora iconos vectoriales, edición de archivos de texto y vistas previas de recursos. Véanse las [notas de 1.1.2](releases/1.1.2.md).

## 1.1.1

Inicio de proyectos y espacio de trabajo Minkify renovados, con consola de comandos Mink. Véanse las [notas de 1.1.1](releases/1.1.1.md).

## 1.1.0

La versión estable reúne Minkify, ejecución supervisada, exportación, ayuda y 45 ejemplos. Véanse las [notas de 1.1.0](releases/1.1.0.md) y el [historial oficial](https://cuelorubik.github.io/NeoMink/history/).

## 1.1.0 RC.1

La candidata congela las funciones de 1.1.0. Las [notas de RC.1](releases/1.1.0-rc.1.md) detallan la comprobación del archivo, la instalación sin red y la reversión a la versión oficial 1.0.0.

## 1.1.0 Beta.2

El catálogo llega a 45 ejemplos con nueve proyectos de administración. Las [notas de Beta.2](releases/1.1.0-beta.2.md) describen la validación y la medición del modelo con 10 000 líneas.

## 1.1.0 Beta.1

El escritorio añade ayuda sin conexión, exportación ZIP, panel de archivos y recursos, temas y nueve ejemplos de interfaces. Las [notas de Beta.1](releases/1.1.0-beta.1.md) describen la verificación y la interacción con los archivos.

## 1.1.0 Alpha.3

El escritorio ejecuta proyectos con confirmación de confianza, captura la salida y permite detener el proceso. Minkify añade resaltado léxico y sugerencias. El SDK incorpora fuentes de proyecto y el catálogo suma nueve ejemplos de animación. Véanse las [notas de Alpha.3](releases/1.1.0-alpha.3.md).

## 1.1.0 Alpha.2

Minkify incorpora edición UTF-8, pestañas, búsqueda y guardado seguro de archivos Nim. El catálogo incluye nueve ejemplos de formas. Las [notas de Alpha.2](releases/1.1.0-alpha.2.md) documentan los controles y la verificación. Alpha.3 añade ejecución y consola al escritorio.

## 1.1.0 Alpha.1

El lanzador de escritorio incorpora un espacio de trabajo con apertura pasiva de proyectos, vista previa de `main.nim`, proyectos recientes y nueve ejemplos de fundamentos disponibles sin conexión. Las [notas de Alpha.1](releases/1.1.0-alpha.1.md) registran el inventario del escritorio y las pruebas. [Alpha.2](releases/1.1.0-alpha.2.md) añade la edición.

## Candidata RC.1

RC.1 prepara un archivo Linux auditable con sumas SHA-256 y conserva el instalador nativo por usuario. GitHub Actions prepara el mismo formato para candidatas RC y etiquetas estables. El sitio estático queda preparado para GitHub Pages. La publicación y la actualización del equipo se reservan para 1.0.0.

Las notas de desarrollo quedan reflejadas en [las prioridades de escritorio](roadmap.md#desktop-priorities-after-10). Para la estable se priorizan las regresiones medibles del flujo de Ubuntu. La funcionalidad de AppImage, Minkify, otros formatos estructurados, red y plataformas tiene criterios de aceptación propios.

## Candidata Beta 2

El paquete de Linux compila SDL con PipeWire, PulseAudio y ALSA. El empaquetador valida que SDL incluya alguna salida real. El diagnóstico de Mink informa las salidas compiladas y cualquier selección forzada por `SDL_AUDIO_DRIVER`. El motor registra un mensaje por ejecución si SDL falla al abrir la salida.

La prueba de WAV usa PCM mono de 32 kHz como los recursos de Umbracrypt y comprueba las muestras que entrega el mezclador. Las [notas de Beta.2](releases/1.0.0-beta.2.md) registran la validación. RC.1 queda como el siguiente hito del [plan hasta 1.0.0](plan-1.0.0.md).

## Candidata Beta 1

El comando público del motor es `mink`. El instalador conserva `neomink` para scripts existentes y las dos entradas comparten el selector de versiones. NeoMink continúa como nombre de la aplicación. VS Code selecciona `mink` por defecto y conserva compatibilidad con instalaciones anteriores.

La API existente entra en estabilización. Los proyectos pueden empaquetar fuentes TTF y OTF y leerlas como datos. La carga, el dibujo y la medición con fuentes del proyecto están previstos para 1.1.0. Beta 2 mantiene la validación gráfica y en sistemas limpios.

## Candidata Alpha 26

Alpha 26 añade el formato `.deb` al constructor. Usa un escritor nativo de `ar` y `tar` y genera el paquete para Ubuntu 24.04 amd64 a partir del mismo proyecto y runtime que los formatos portátiles. El paquete añade su entrada del menú, icono y comando, y mantiene la identidad de guardado fuera del árbol instalado.

Las pruebas puntuales validaron la estructura y la reproducción del archivo, y comprobaron instalación, actualización y retirada con una raíz temporal de `dpkg` y un motor de prueba. Siguiente hito, Beta.1. Corresponde ejecutar la validación agrupada del SDK, los proyectos heredados y la distribución.

## Candidata Alpha 25

Alpha 25 incorpora `neomink build` para generar una aplicación Linux portátil en carpeta o en ZIP. El resultado incluye el proyecto, el runtime, un lanzador directo y la identidad de guardado. El usuario puede proporcionar un nombre y un icono PNG. `verify-export` y `extract-export` aceptan las nuevas aplicaciones y los ZIP portátiles anteriores. El ejemplo Work Queue incluye formulario, vistas de tareas, importación y exportación de texto y guardado persistente.

Alpha 26 continuará con la generación de paquetes Debian. Las comprobaciones completas en máquinas limpias siguen agrupadas para las betas.

## Candidata Alpha 24

Alpha 24 unifica la selección de un proyecto desde el lanzador, el historial, la ejecución, la inspección y la creación de paquetes y exportaciones. Las plantillas nuevas guardan su configuración en `main.nim`. Las que usan persistencia generan un ID único que se conserva al renombrar o empaquetar el proyecto. Los manifiestos existentes mantienen su configuración e identidad.

El lanzador usa el selector del portal XDG y conserva el diálogo SDL como respaldo. `doctor` es nativo y puede revisar los archivos del runtime y el proyecto sin ejecutar Nim invitado. La modalidad `doctor --sandbox` permanece en la ruta opcional de aislamiento. Las comprobaciones completas en escritorios limpios siguen previstas en las betas. Alpha 25 continúa con el constructor de aplicaciones.

## Candidata Alpha 23

Alpha 23 parte de Alpha 22 e instala NeoMink con un ejecutable nativo por usuario. Conserva la ruta del lanzador, el registro de la asociación `.mink` y los iconos. Copia cada nueva versión en una carpeta temporal, valida el contenido y cambia la versión activa al final. Las instalaciones anteriores y los datos guardados permanecen disponibles para la reversión.

Se comprobó en directorios temporales con un motor de prueba la instalación sin Python en la ruta, un fallo durante el registro de escritorio, el reintento y la reversión. Alpha 24 continúa con el [plan hasta 1.0.0](plan-1.0.0.md). La validación completa de un paquete oficial en sistemas limpios sigue en el plan de las betas.

## Candidata Alpha 22

Alpha 22 activa la pantalla SDL desde el acceso instalado y las asociaciones de archivos. La entrada nativa conserva los proyectos recientes en el mismo JSON, abre carpetas, `main.nim` y paquetes y conserva la confirmación de ejecución. El selector ofrece Zenity cuando está disponible y un diálogo SDL cuando falta.

Los runtimes instalados anteriormente conservan la entrada gráfica que ya usaban. El instalador de Alpha 22 ya delega en el binario nativo la comprobación del paquete, la validación de la versión y la activación. El instalador en sí, el aislamiento y parte del diagnóstico siguen en Python. Alpha 23 migrará el instalador. Consulta el [plan por versiones hasta 1.0.0](plan-1.0.0.md). La suite completa se reserva para el cierre del bloque.

## Candidata Alpha 21

Alpha 21 instala un selector de versiones nativo. El comando instalado `neomink` puede listar, activar y revertir versiones sin Python. Para los runtimes con entrada nativa certificada por el instalador, deriva también la creación, validación, empaquetado, exportación y ejecución de confianza a esa entrada. Las versiones anteriores conservan su propio lanzador.

El instalador sigue usando Python. También se conserva el flujo gráfico de recientes y las funciones de diagnóstico y aislamiento. El siguiente paso puede migrar los recientes y conectar la entrada gráfica instalada con el lanzador SDL. Las pruebas completas de instalación y escritorio se reservan para el cierre del bloque.

## Candidata Alpha 20

Alpha 20 completa el flujo portátil nativo con `verify-export` y `extract-export`. Reutiliza el lector ZIP de los paquetes de proyecto, conserva el formato JSON de los informes y verifica la copia del paquete antes de publicar la extracción. Acepta exportaciones anteriores con su lanzador original. Los paquetes nuevos ya omiten el ayudante Python de exportación.

El siguiente bloque puede migrar el punto de entrada instalado y el selector de versiones. La validación agrupada debe cubrir exportación, apertura, instalación y reversión entre versiones.

## Candidata Alpha 19

Alpha 19 parte de Alpha 18 y lleva la creación del ZIP portátil al motor. `NeoMink-Desktop export` reutiliza el escritor ZIP de `pack`, verifica la copia del proyecto y publica el archivo de forma atómica. `Run-NeoMink` ejecuta el lanzador nativo incluido. El cálculo SHA-256 usa `sha256sum` del sistema.

`verify-export` y `extract-export` todavía usan Python y aceptan exportaciones que incluyen el lanzador nativo y exportaciones anteriores. El próximo bloque puede migrar la verificación y extracción, y después integrar el instalador y el selector de versiones. Las pruebas completas siguen agrupadas.

## Candidata Alpha 18

Alpha 18 parte de la Alpha 17 y añade supervisión nativa para proyectos de confianza. `run --trusted` ejecuta el motor invitado en un grupo de procesos separado, con límite de tiempo y memoria opcionales. El supervisor reenvía la cancelación, termina el grupo si no responde y mantiene el código de salida del proyecto. Tras recuperar el control, el anfitrión limpia la extracción temporal.

La ruta aislada sigue usando Bubblewrap y el flujo de Python. La validación agrupada debe cubrir el supervisor y el ciclo de extracción completo antes de migrar el resto del lanzador.


## Candidata Alpha 17

Alpha 17 parte del commit local de Alpha 16. `info` y `check --json` funcionan desde la entrada nativa. Ambos pueden leer el manifiesto de un paquete sin extraerlo ni ejecutar el proyecto. `check` conserva los indicadores separados de estructura, integridad del paquete y validez del manifiesto.

Siguiente paso: migrar por separado la supervisión y la exportación portátil, y después integrar la entrada nativa con el instalador. Las pruebas de instalación y escritorio se conservan para el cierre del bloque.


## Candidata Alpha 16

Alpha 16 parte del commit local de Alpha 15. Añade `pack` nativo para carpetas de proyecto o su `main.nim`. El generador comparte las comprobaciones de rutas con el lector, escribe el paquete por bloques y lo publica sin sobrescribir el destino. Los archivos tienen orden y metadatos fijos para reproducir el paquete con los mismos contenidos.

Siguiente cambio: inspección de los manifiestos y recursos de paquetes desde Nim. La exportación portátil, el aislamiento y el instalador se migran por separado. Las pruebas completas se mantienen agrupadas.


## Candidata Alpha 15

Alpha 15 parte del commit local de Alpha 14. `NeoMink-Desktop` puede verificar y abrir paquetes sin Python. El lector nativo usa zlib para ZIP almacenado o deflate, valida rutas y CRC, y extrae en una carpeta temporal privada antes de ejecutar el código. La apertura gráfica pide confirmación y la ejecución directa exige `--trusted`.

Siguiente bloque: llevar la creación de paquetes y la inspección a Nim, unificar el punto de entrada y preservar el supervisor, la instalación y el rollback. Las pruebas completas de las candidatas se ejecutarán en conjunto.


## Candidata Alpha 14

Alpha 14 parte del commit local de Alpha 13 y lleva la creación de proyectos al motor. El menú SDL y el comando `new` usan las mismas cuatro plantillas integradas. La carpeta se prepara completa junto a su destino y se publica con renombrado atómico sin reemplazo.

Hasta la 1.0.0 cada candidata conserva su rama, por ejemplo `alpha-0.1.0-alpha.14`. No se retiran ramas históricas durante esta etapa. La [organización posterior](release-process.md) queda pendiente para el corte estable.


## Candidata Alpha 13

Alpha 13 parte del commit local de Alpha 12. Añade `NeoMink-Desktop` como entrada alternativa del paquete. La pantalla inicial y los proyectos en carpeta o `main.nim` pueden abrirse sin Python; los paquetes y las plantillas todavía pasan por la CLI existente. Los diálogos de texto de aplicaciones disponen de una entrada de ruta SDL cuando falta Zenity.

El siguiente bloque debe unificar el punto de entrada, conservar recientes y trasladar los flujos restantes, incluidos verificación y extracción de paquetes, plantillas, instalación y rollback. Las pruebas de ambos candidatos se agrupan al final del bloque. El plan de ramas, Releases y GitHub Pages está en [el proceso de publicación](release-process.md).


## Candidata Alpha 12

La rama de desarrollo de Alpha 12 continúa desde `dev/new-project-without-zenity`, que desciende de Alpha 11. La creación de proyectos desde el inicio ahora usa un selector SDL de plantillas y una entrada de ruta SDL. El flujo de empaquetado de CI calcula el identificador de la candidata a partir de ramas `alpha-<versión>` y comprueba que coincida con el binario antes de archivar.

La validación del bloque incluye elegir las cuatro plantillas con teclado y ratón, cancelar en cada pantalla y proteger un destino existente. También debe producir y validar el archivo de una candidata desde CI. Después, siguen los diálogos de proyectos y la migración del arranque y del instalador fuera de Python.


La última alfa verificada en este registro es `alpha-0.1.0-alpha.11`, basada en Alpha 10 (`69a2a21efb03c2d420cfd45a0b0e68db70f4101d`). La [ejecución verificada de Alpha 11](https://github.com/CueloRubik/NeoMink/actions/runs/48206325272) corresponde al commit `340858acc911c16322d5521daae987dd757b7faf`. Pasó integración, empaquetado, X11, Wayland, instalación desde el archivo y Ubuntu mínimo sin red. El [paquete de Alpha 11](https://github.com/CueloRubik/NeoMink/actions/runs/48206325272/artifacts/16238319388) incluye el archivo para Ubuntu 24.04 amd64, `SHA256SUMS` y `dependencies.json`. Consulta las [notas de Alpha 11](releases/0.1.0-alpha.11.md). La [ejecución verificada de Alpha 10](https://github.com/CueloRubik/NeoMink/actions/runs/47888795496) pasó X11, Wayland, instalación desde el archivo y Ubuntu mínimo sin red. El [paquete de Alpha 10](https://github.com/CueloRubik/NeoMink/actions/runs/47888795496/artifacts/16089503877) incluye el archivo para Ubuntu 24.04 amd64, SHA-256 e inventario de dependencias. Los artefactos de Actions tienen caducidad.

| Bloque | Estado y dónde continuar |
|---|---|
| Proyecto sin JSON | Alpha 3 abrió `main.nim` directamente y añadió la plantilla básica de un archivo. Alpha 4 añadió `configure()`. Quedan los títulos por defecto derivados del origen y migrar las plantillas especiales conservando sus IDs de guardado. Revisar `packaging/linux/neomink`, `src/neomink/project/config.nim` y `src/neomink/runtime/session.nim`. |
| Dependencias privadas | Alpha 10 incluye una fuente de respaldo y documenta la [política de dependencias Linux](linux-runtime-dependencies.md). La prueba en `tests/minimal-ubuntu.sh` comprueba texto y SVG en un contenedor sin fuentes del sistema. Cairo, Pango, Fontconfig y librsvg son requisitos del sistema base en esta línea Alpha. El próximo bloque de autonomía es quitar Python y Zenity del flujo habitual. |
| Instalación y selector | Alpha 11 añade entrada de ruta en SDL para abrir paquetes, `main.nim` y carpetas si falla o falta Zenity. La creación gráfica y los diálogos de los proyectos todavía usan Zenity. El instalador, el lanzador instalado y la CLI todavía usan Python. Mantener regresiones para rollback, guardado y apertura en X11 y Wayland. Entradas: `packaging/linux/`, `tests/bundle.sh` y `tests/desktop.sh`. |
| Distribución de apps | El archivo portátil ya tiene lanzador propio y verificación y extracción nativas. Entregar también un directorio directamente desde el flujo de construcción. Después generar Debian y verificar instalación y desinstalación sin tocar el estado. |
| Validación final | La prueba de contenedor usa SDL con vídeo y audio simulados. Falta validar la instalación y exportación en un Ubuntu 24.04 de escritorio limpio, con X11 o Wayland y audio real. También queda repetir la prueba sin Python cuando el instalador y el lanzador ya no lo necesiten. |
| Historial de instaladores | Después de estabilizar la instalación, adjuntar a cada GitHub Release los instaladores por sistema y arquitectura junto con sus sumas SHA-256. Crear en GitHub Pages una página de descarga con la versión recomendada y un historial enlazado a cada Release, para que se puedan seguir instalando versiones anteriores. Mantener los instaladores versionados en Releases y usar Pages como índice. |

Para seguir desde otro chat, abre primero el README de la rama vigente y su especificación. Prioriza cambios del motor y la distribución. Usa una ejecución completa de GitHub Actions por candidata cuando sea posible y revisa el paso que falla antes de relanzar. La 1.0.0 queda pendiente de los criterios de esa especificación.

## Punto de reanudación de Alpha 11

1. Usa la ejecución enlazada como referencia al desarrollar la siguiente versión. Si falla una prueba nueva, empieza por el paso y el log exactos. `tests/home.sh` cubre texto Unicode y cancelación del diálogo, y `tests/bundle.sh` cubre la selección del diálogo alternativo sin Zenity y el retorno al cancelar.
2. Continúa en `packaging/linux/neomink`, función `create_project_from_home()`. Añade selección de plantilla y ruta de destino sin Zenity, reutilizando `new_command()` y su validación de destino. Coordina el diálogo con `src/neomink.nim`, `src/neomink/platform/display.nim` y `src/neomink/platform/sdl_bridge.c`. Comprueba que cancelar deja intacto el destino y que se conservan las plantillas actuales.
3. Después, revisa los selectores y diálogos de proyectos, y migra por partes el instalador y el dispatcher que hoy usan Python. Conserva las comprobaciones de instalación, rollback y asociación de archivos.
