# Continuar NeoMink

La rama de trabajo de esta entrega es `alpha-0.1.0-alpha.7`, basada en Alpha 6. Consulta el [PR y su ejecución de Linux](https://github.com/CueloRubik/NeoMink/pulls?q=is%3Apr+head%3Aalpha-0.1.0-alpha.7) y las [notas de Alpha 7](releases/0.1.0-alpha.7.md). En cada entrega actualiza esta página con la rama, el resultado de CI, la descarga y las decisiones que cambien el orden de trabajo.

| Bloque | Estado y dónde continuar |
|---|---|
| Proyecto sin JSON | Alpha 3 abrió `main.nim` directamente y añadió la plantilla básica de un archivo. Alpha 4 añadió `configure()`. Quedan los títulos por defecto derivados del origen y migrar las plantillas especiales conservando sus IDs de guardado. Revisar `packaging/linux/neomink`, `src/neomink/project/config.nim` y `src/neomink/runtime/session.nim`. |
| Dependencias privadas | Alpha 6 añadió PNG y JPEG con avisos. Alpha 7 añade una prueba sin red en Ubuntu 24.04 con Python 3 y sin SDL3, libpng ni TurboJPEG del sistema. Seguir en `scripts/bundle-linux.sh` y `tests/minimal-ubuntu.sh`. Clasificar las bibliotecas restantes de audio, WebP, texto y SVG en `dependencies.json` antes de ampliar el paquete. |
| Instalación y selector | Sigue pendiente independizar el instalador, el selector y la CLI de Python, y poner un selector de archivos con alternativa a Zenity. Mantener regresiones para rollback, guardado y apertura en X11 y Wayland. Entradas: `packaging/linux/`, `tests/bundle.sh` y `tests/desktop.sh`. |
| Distribución de apps | Partir de `packaging/linux/neomink_export.py` cuando el runtime privado esté listo. Entregar directorio y archivo portátil con lanzador propio. Después generar Debian y verificar instalación y desinstalación sin tocar el estado. |
| Validación final | La prueba de contenedor usa SDL con vídeo simulado. Falta validar la instalación y exportación en un Ubuntu 24.04 de escritorio limpio, con X11 o Wayland y audio real. También queda repetir la prueba sin Python cuando el instalador y el lanzador ya no lo necesiten. |

Para seguir desde otro chat, abre primero el README de la rama vigente y su especificación. Prioriza cambios del motor y la distribución. Usa una ejecución completa de GitHub Actions por candidata cuando sea posible y revisa el paso que falla antes de relanzar. La 1.0.0 queda pendiente de los criterios de esa especificación.
