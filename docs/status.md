# Informe de NeoMink 0.0.18–0.0.30 Pre-Alpha

## Resumen

Este tramo cubre **13 versiones de desarrollo**. La 0.0.18 abrió el trabajo de controles de escritorio y la 0.0.30 completa el ciclo con datos tabulares CSV. La API de los proyectos se consolidó bajo `mink`, y los ejemplos abarcan herramientas de escritorio, gráficos, audio y lectura de recursos.

Las seis versiones de la 0.0.18 a la 0.0.23 pasaron las suites automatizadas en Ubuntu 24.04. Las siete de la 0.0.24 a la 0.0.30 están en borrador con compilación y ejecución pendientes. El código está distribuido en PRs encadenados y la integración en `main` sigue pendiente.

## Cambios por versión

| Versión | Qué se implementó | Estado y referencia |
|---|---|---|
| **0.0.18** | Desplazamiento por rueda y touchpad, tamaño de ventana configurable y Field Log. La escala conserva las coordenadas del puntero. | [PR 1](https://github.com/CueloRubik/NeoMink/pull/1) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47187612082) |
| **0.0.19** | Control `TextArea`, escritura y pegado multilínea, selección por línea, vista previa desplazable y recuperación de notas Unicode. | [PR 2](https://github.com/CueloRubik/NeoMink/pull/2) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47189908227) |
| **0.0.20** | Selector de archivos con Zenity, importación UTF-8 con Ctrl+O y resultados diferenciados al abrir, cancelar o fallar. | [PR 3](https://github.com/CueloRubik/NeoMink/pull/3) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47195319176) |
| **0.0.21** | Exportación de texto con Ctrl+S. Crea un archivo nuevo y protege destinos existentes. | [PR 4](https://github.com/CueloRubik/NeoMink/pull/4) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47196880846) |
| **0.0.22** | Botones accesibles con Tab para importar y exportar, y Av Pág/Re Pág en la vista previa. | [PR 5](https://github.com/CueloRubik/NeoMink/pull/5) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47198123995) |
| **0.0.23** | PNG con transparencia, compatibilidad BMP y PNG Gallery para mostrar la mezcla sobre dos fondos. | [PR 6](https://github.com/CueloRubik/NeoMink/pull/6) · [Ubuntu](https://github.com/CueloRubik/NeoMink/actions/runs/47200516206) |
| **0.0.24** | Audio WAV PCM, voces simultáneas con volumen y parada independientes, y Sound Desk. | [PR 7](https://github.com/CueloRubik/NeoMink/pull/7) · [Notas](releases/0.0.24.md) |
| **0.0.25** | `mink` y `mink_ui` como imports principales, aliases anteriores, registro de la VM separado de la ejecución, y actualización de plantillas y VS Code. | [PR 8](https://github.com/CueloRubik/NeoMink/pull/8) · [Notas](releases/0.0.25.md) |
| **0.0.26** | JPEG en `mink.loadTexture` y Photo Study para inspeccionar una región de una imagen. | [PR 9](https://github.com/CueloRubik/NeoMink/pull/9) · [Notas](releases/0.0.26.md) |
| **0.0.27** | MP3 para clips cortos, pausa y reanudación por voz, y un límite de memoria para audio en cola. | [PR 10](https://github.com/CueloRubik/NeoMink/pull/10) · [Notas](releases/0.0.27.md) |
| **0.0.28** | `mink.readBytes`, lector de enteros con ambos órdenes de bytes, Trail Profile y primera revisión de mantenimiento del tramo. | [PR 11](https://github.com/CueloRubik/NeoMink/pull/11) · [Notas](releases/0.0.28.md) |
| **0.0.29** | Recursos JSON de solo lectura con consultas tipadas y Workshop Board como tablero configurable. | [PR 12](https://github.com/CueloRubik/NeoMink/pull/12) · [Notas](releases/0.0.29.md) |
| **0.0.30** | CSV con comillas, valores multilínea y separadores alternativos. Observatory Log combina una tabla paginada y filtrable con configuración JSON. | Borrador · [Notas](releases/0.0.30.md) |

## Seguimiento posterior al informe

| Versión | Qué se implementó | Estado |
|---|---|---|
| **0.0.31** | Hasta cuatro mandos, conexiones en caliente, ejes normalizados y detección de pulsación y liberación por cuadro. Incluye Pad Lab. | Borrador. Compilación y prueba física pendientes. [Notas](releases/0.0.31.md) |

| **0.0.32** | Rediseño completo del inicio con plantillas y recientes, y texturas WebP estáticas. | Borrador. Compilación, prueba visual y comprobación de WebP pendientes. [Notas](releases/0.0.32.md) |

| **0.0.33** | Audio Ogg Vorbis, sonidos configurables en Sound Desk y pantalla de inicio con el icono oficial y una paleta violeta. | Borrador. Compilación y reproducción pendientes. [Notas](releases/0.0.33.md) |

| **0.0.34** | Audio FLAC mono o estéreo con decodificación acotada y conversión a PCM de 16 bits. | Borrador. Compilación y reproducción pendientes. [Notas](releases/0.0.34.md) |

| **0.0.35** | Texturas SVG rasterizadas a una resolución elegida y ejemplo Vector Plate. | Borrador. Compilación, renderizado y transparencia pendientes. [Notas](releases/0.0.35.md) |

| **0.0.36** | Comando de diagnóstico previo para carpetas y paquetes, con salida JSON y validación del manifiesto compartida con el runtime. | Borrador. Compilación y prueba del comando pendientes. [Notas](releases/0.0.36.md) |

| **0.0.37** | ZIP portátil para Linux con el proyecto, el runtime, licencias y un lanzador. | Borrador. Exportación y ejecución del ZIP pendientes. [Notas](releases/0.0.37.md) |

| **0.0.38** | Selector de versiones instaladas y lanzador estable para volver a una versión anterior. | Borrador. Instalación, migración y cambio de versión pendientes en Linux. [Notas](releases/0.0.38.md) |

| **0.0.39** | Supervisor de procesos con cancelación y límites opcionales de tiempo y espacio de direcciones. | Borrador. Pruebas de señales, límites y ejecución pendientes. [Notas](releases/0.0.39.md) |

| **0.0.40** | Diagnóstico combinado de instalación y proyecto, con salida JSON y lista de requisitos para Alpha. | Borrador. Compilación y verificación pendientes. [Notas](releases/0.0.40.md) |

## Qué falta verificar

1. Compilar la rama de la 0.0.40 y ejecutar `tests/home.sh`, `tests/integration.sh`, `tests/app.sh` y `tests/bundle.sh`. Esa rama reúne los cambios de los diecisiete borradores, incluidos el inicio nuevo y los formatos WebP, SVG, Ogg Vorbis y FLAC.
2. Probar en un escritorio real el touchpad, el cambio de tamaño de ventana y el enfoque por teclado. Los casos automatizados del diálogo simularon las respuestas de Zenity.
3. Verificar WAV, MP3, Ogg Vorbis y FLAC con un dispositivo de salida real, en especial la reproducción simultánea, el volumen por voz, la pausa y el cierre. Probar también JPEG externos, incluidos progresivos y en escala de grises.
4. Abrir un paquete anterior con `import neomink` o `import neoferret`, comprobar un proyecto nuevo con `import mink` y revisar la instalación en un entorno limpio.
5. Confirmar que los ejemplos de binarios, JSON y CSV funcionan desde carpetas y paquetes. Después de corregir los fallos encontrados, volver a validar la cadena antes de integrarla.

## Qué se piensa implementar

- **Audio largo y más formatos.** Reproducción por streaming para pistas largas. Los recursos de fuentes o imágenes escalables siguen como posibilidades según los casos de uso.
- **Aislamiento.** Pasar los proyectos a un proceso separado con límites de recursos y permisos explícitos. El runtime actual se destina a proyectos de confianza.
- **Distribución.** Definir la evolución de manifiestos y paquetes, las actualizaciones de aplicaciones y la conservación de su estado.
- **Integración nativa y Android.** Diseñar una ABI estable para C, y posteriormente un proceso reproducible de empaquetado y pruebas en ARM64.
- **Mantenimiento.** Revisar sintaxis, compatibilidad, estructura y errores aproximadamente cada tres versiones de funciones, o antes de un cambio incompatible o de plataforma.

[Hoja de ruta](roadmap.md) · [Referencia de API](api-reference.md) · [Guía de programación](programming-guide.md)
