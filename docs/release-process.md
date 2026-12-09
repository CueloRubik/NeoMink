# Ramas y publicación de NeoMink

## Dos ramas permanentes

| Rama | Función |
|---|---|
| `development` | Integrar el trabajo por bloques, incluidos candidatos y compilaciones intermedias. Ejecutar juntos los cambios de un bloque antes de promoverlos. |
| `main` | Mantener el código de la versión estable publicada. Promover únicamente una candidata validada mediante una revisión de integración. |

## Organización hasta la 1.0.0

Mantener una rama por candidata, como `alpha-0.1.0-alpha.13` y `alpha-0.1.0-alpha.14`, con su historial de desarrollo. Conservar las ramas existentes durante esta etapa. La transición a las dos ramas permanentes se prepara y ejecuta durante RC.1, previa comprobación de las referencias históricas. La promoción estable a `main` ocurre con la 1.0.0.

### Transición del repositorio

1. Inventariar las ramas, los commits y las PR abiertas. Crear `development` desde la línea de desarrollo que se confirme como vigente. Integrar allí los cambios útiles que existan solo en ramas anteriores.
2. Etiquetar los hitos históricos que merezca conservar y publicar las etiquetas. Antes de borrar una rama antigua, comprobar que su trabajo quedó integrado o que su último commit tiene una referencia remota permanente. Redirigir las PR activas a `development`.
3. Ajustar CI para usar `development` como integración y `main` como puerta de publicación. Mantener `main` como rama por defecto y proteger ambas contra sobrescrituras y borrados. Las ramas temporales de una tarea se eliminan después de integrarlas. La limpieza de ramas antiguas se ejecutará después de revisar el inventario y las referencias, como una operación separada.
4. Guardar en `main` el primer corte de esta política al publicar 1.0.0. Los planes de promoción no alteran las ramas ni etiquetas existentes por sí solos.

### Inventario de RC.1

La revisión encontró 59 ramas remotas. La línea de RC.1 contiene los commits de 58 de ellas. `neomink-ai-knowledge` contiene documentación y guías para asistentes en una línea distinta. Se registraron además 57 PR abiertas, muchas encadenadas entre ramas históricas. Al preparar el corte estable, revisar cuáles siguen vigentes y preservar las referencias antes de cerrar, redirigir o retirar ramas.

## Versiones y Releases

- Dentro de `development` se pueden producir muchas compilaciones intermedias. Por ejemplo, tras publicar 1.1.0, un bloque puede pasar por varias revisiones internas hasta 1.1.34. Esas compilaciones sirven para integrar y evaluar el bloque.
- Publicar el siguiente bloque estable como 1.2.0, luego 1.3.0 y así sucesivamente. Marcar el commit estable en `main` con una etiqueta `vX.Y.Z` y crear su GitHub Release con notas, paquetes por plataforma y sumas SHA-256. Conservar los paquetes estables anteriores en sus Releases.
- Incrementar el número mayor cuando haya una ruptura de compatibilidad o una nueva generación del producto con un motivo documentado. Una serie como 1.20 puede seguir creciendo sin cambiar automáticamente a 2.0.
- Antes de promover una versión, ejecutar una sola ronda de aceptación del bloque. Para la 1.0.0 incluye arranque e instalación en un Ubuntu limpio, ejecución y exportación, datos guardados, actualización y rollback, asociación de archivos, y comportamiento en X11 y Wayland.

## GitHub Pages para 1.0.0

Publicar al mismo tiempo que la primera Release estable. Usar GitHub Actions para desplegar Pages, de manera que no haga falta mantener una tercera rama permanente. La página tendrá la descarga estable recomendada, requisitos, instrucciones, documentación y un historial que enlace cada versión importante a su Release y sus sumas. GitHub Releases conserva los binarios. Los artefactos temporales de Actions se usan para candidatos y pueden caducar.

Para preparar el artefacto local desde un paquete ensamblado:

```sh
bash scripts/archive-linux.sh /ruta/NeoMink /ruta/resultados 1.0.0-rc.1
```

Para 1.0.0, ejecutar la validación de la etiqueta estable y adjuntar a la Release el archivo generado, `SHA256SUMS` y `dependencies.json` de esa misma ejecución. Seleccionar GitHub Actions como fuente de Pages y ejecutar **NeoMink official website** manualmente desde `main` para la primera activación. Las publicaciones y cambios posteriores en Releases estables vuelven a compilar el catálogo. Los visitantes reciben páginas estáticas y pueden consultar las versiones anteriores sin consultar la API desde el navegador. La página de descarga requiere que estén publicados el archivo Linux, las sumas y el inventario en la misma Release.

Para una vista local, instalar `python3-markdown-it` y ejecutar `/usr/bin/python3 scripts/build-site.py build/site`. Abrir `build/site/index.html`. Para incluir el catálogo, pasar `--releases` con el JSON de la API de GitHub, por ejemplo el generado por el flujo de Pages.

La instalación local de trabajo se actualizará cuando se complete y publique la 1.0.0.
