# Continuar NeoMink

La rama de trabajo de esta entrega es `alpha-0.1.0-alpha.6`, basada en Alpha 5. Consulta el [PR y su ejecución de Linux](https://github.com/CueloRubik/NeoMink/pulls?q=is%3Apr+head%3Aalpha-0.1.0-alpha.6) y las [notas de Alpha 6](releases/0.1.0-alpha.6.md). En cada entrega actualiza esta página con la rama, el resultado de CI, la descarga y las decisiones que cambien el orden de trabajo.

| Bloque | Estado y dónde continuar |
|---|---|
| Proyecto sin JSON | Alpha 3 abrió `main.nim` directamente y añadió la plantilla básica de un archivo. Alpha 4 añadió `configure()`. Quedan los títulos por defecto derivados del origen y migrar las plantillas especiales conservando sus IDs de guardado. Revisar `packaging/linux/neomink`, `src/neomink/project/config.nim` y `src/neomink/runtime/session.nim`. |
| Dependencias privadas | Alpha 6 añade PNG y JPEG con sus avisos. Ver `scripts/bundle-linux.sh`, `scripts/audit-linux-deps.py` y `tests/alpha-archive.sh`. Siguiente entrega: abrir `dependencies.json` del artefacto, separar ABI base y códecs, y ampliar la prueba a un Ubuntu 24.04 mínimo con Python y sin códecs PNG/JPEG del sistema. Mantener después un inventario de los códecs de audio, WebP y la cadena de SVG. Verificar licencias y cargas dinámicas antes de añadirlos. |
| Instalación y selector | Sigue pendiente independizar el instalador, el selector y la CLI de Python, y poner un selector de archivos con alternativa a Zenity. Mantener regresiones para rollback, guardado y apertura en X11 y Wayland. Entradas: `packaging/linux/`, `tests/bundle.sh` y `tests/desktop.sh`. |
| Distribución de apps | Partir de `packaging/linux/neomink_export.py` cuando el runtime privado esté listo. Entregar directorio y archivo portátil con lanzador propio. Después generar Debian y verificar instalación y desinstalación sin tocar el estado. |
| Validación final | Probar instalación offline y exportación en un Ubuntu 24.04 amd64 limpio. La suite actual comprueba un directorio de usuario vacío en GitHub, mientras que el inventario refleja las bibliotecas instaladas en el runner. Verificar formatos multimedia, archivado y licencias antes de declarar autónomo el producto. |

Para seguir desde otro chat, abre primero el README de la rama vigente y su especificación. Prioriza cambios del motor y la distribución. Usa una ejecución completa de GitHub Actions por candidata cuando sea posible y revisa el paso que falla antes de relanzar. La 1.0.0 queda pendiente de los criterios de esa especificación.
