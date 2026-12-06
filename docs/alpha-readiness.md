# Verificación previa a Alpha

La 0.0.59 es el borrador Pre-Alpha más reciente. La promoción a Alpha depende de estas comprobaciones en Linux.

La rama de validación `pre-alpha-linux-validation` ejecuta [Linux runtime](../../actions/workflows/linux.yml) en Ubuntu 24.04. El resumen registra por separado lanzador, motor, apps, instalación y aislamiento.

En Linux, después de compilar con `./scripts/build.sh`, ejecuta `./tests/pre-alpha.sh /ruta/a/resultados-nuevos`. El directorio debe ser nuevo. Consulta `summary.tsv` para ver el estado de cada comprobación y los archivos `.log` para diagnosticar fallos. La suite requiere Bubblewrap y conserva el bundle usado para comprobar el aislamiento. Las pruebas de escritorio y de audio real se realizan aparte.

| Área | Comprobación pendiente |
|---|---|
| Runtime | Compilar la rama más reciente, ejecutar `tests/pre-alpha.sh`, resolver los fallos y repetir las suites. |
| Escritorio | Arrancar con una sesión X11 y otra Wayland. Crear Target Trail y Read Pages desde el lanzador. Revisar el icono y la escala del lanzador, el teclado, el touchpad, los mandos y los diálogos de Zenity. |
| Multimedia | Abrir imágenes JPEG, PNG, BMP, WebP y SVG desde paquetes. Probar WAV, MP3, Ogg Vorbis y FLAC con una salida de audio real. |
| Distribución | Instalar en un entorno limpio, usar `neomink doctor --project Aplicacion.mink`, verificar un ZIP portátil con `neomink verify-export`, extraerlo con `neomink extract-export`, abrirlo y comprobar el cambio entre versiones sin perder estado. |
| Compatibilidad | Crear un proyecto con `import mink` y abrir paquetes anteriores con los imports históricos. Revisar instalación y actualización de VS Code. |
| Ejecución aislada | Verificar el aislamiento de archivos, red y servicios del host previsto en el perfil 0.1. La 0.0.40 añade una prueba básica con Bubblewrap en modo sin pantalla. Comprobar el arranque con `neomink doctor --json --sandbox` y ejecutar `tests/isolation.sh /ruta/al/bundle` en un anfitrión compatible y verificar por separado los servicios del host en el modo gráfico. |

La compilación y las pruebas de los borradores desde la 0.0.24 siguen pendientes. La primera Alpha se prepara cuando se cumplan los requisitos del [perfil 0.1](neomink-0.1.0.md) y puedan abrirse proyectos reales con el flujo de instalación y distribución probado.
