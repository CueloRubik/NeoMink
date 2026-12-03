# Hoja de ruta de NeoFerret

NeoFerret es un runtime de aplicaciones y juegos. El objetivo a mediano plazo es construir utilidades de escritorio completas y distribuibles. A largo plazo queremos integrar módulos nativos escritos en C y empaquetar aplicaciones Android. Las decisiones de arquitectura se prueban primero con productos de ejemplo que alguien pueda usar.

## Dónde estamos

La pre-alfa ejecuta código Nim 2.2.4 en una VM sobre SDL3. Incluye una aplicación de arranque, empaquetado reproducible `.nfapp`, gráficos 2D, ratón y teclado, documentación y una extensión de VS Code. La edición 0.0.14 añade tipografía Unicode Pango/Cairo, un inicio de escritorio y paquetes de proyecto `.nfp`. Las aplicaciones conservan su estado local. La edición 0.0.15 añade entrada Unicode con composición, un inicio navegable por teclado y una utilidad que guarda texto. La 0.0.16 incorpora controles reutilizables y geometría de texto para editarlos.

El objetivo de escritorio requiere interfaz accesible, controles de edición completos, servicios de sistema y distribución. El runtime actual todavía ejecuta solo proyectos de confianza. Un manifiesto de aplicación identifica su estado, pero aún no establece una frontera de seguridad.

## Cómo organizamos las entregas

Cada versión desarrolla una capacidad de principio a fin. Incluye el contrato de la API, código, una utilidad o escena que use la capacidad, documentación y una prueba de aceptación ejecutada sobre el paquete instalable. Los cambios dentro de un hito pueden tocar varias capas si resuelven el mismo flujo. Los problemas que rompen instalación, compatibilidad o datos tienen prioridad.

Las próximas entregas se priorizan como bloques verticales. Las ventanas de tiempo son prioridades de trabajo, no fechas de publicación garantizadas.

| Hito | Entrega | Prueba de aceptación |
|---|---|---|
| 0.0.13 · Base de aplicaciones | Plantilla de aplicación, identidad, estado local, dibujo de texto y Cuaderno de avance | Crear, abrir, guardar, cerrar y recuperar el estado en carpeta y paquete. Verificar que las aplicaciones con distinto identificador tienen estados separados. |
| 0.0.14 · Tipografía y apertura | Texto Unicode, caché de etiquetas y ventana de inicio con selectores de carpeta y archivo | Dibujar caracteres acentuados, abrir proyectos y migrar sus paquetes a `.nfp` sin perder recursos. |
| 0.0.15 · Formularios y apertura | Entrada Unicode, composición del método de entrada, foco de formulario, inicio navegable por teclado y empaquetado `.nfapp` | Abrir un proyecto, guardar un formulario de texto y recuperar su contenido. Verificar la lectura de paquetes anteriores. |
| 0.0.16 · Controles de escritorio | Campos de una línea, botones compartidos, cursor móvil, selección, desplazamiento horizontal y foco por teclado | Reutilizar botones en dos utilidades y corregir texto con teclado o ratón. Verificar edición, recorte y persistencia. |
| Siguiente bloque · Formularios y servicios | Disposición de controles, navegación entre vistas y portapapeles bajo acciones explícitas | Ampliar una utilidad con varias vistas y probar copia y pegado local. |
| Escritorio utilizable | Catálogo de componentes, navegación entre vistas, accesibilidad, selección de archivos, diálogo y portapapeles bajo acciones explícitas | Migrar una utilidad pequeña de escritorio y comparar un flujo completo con su versión anterior. Probar archivos, errores y recuperación. |
| Ejecución aislada | Ejecutar el código del proyecto en un proceso trabajador con cuotas y acceso explícito a servicios del anfitrión | Un proyecto que falla o se bloquea no cierra el anfitrión. Verificar restricciones de acceso antes de abrir proyectos sin confianza |
| Distribución de escritorio | Manifiesto versionado, recursos empaquetados, instalación y actualización de aplicaciones. Probar una VFS que lea los paquetes sin volcarlos al disco | Instalar, actualizar y desinstalar una utilidad sin perder su estado. Verificar la distribución en una máquina limpia. |
| Integración nativa | SDK con ABI C explícita y versionada, propiedad de búferes, códigos de error y pruebas de compatibilidad. Prototipo de proceso auxiliar para código nativo | Compilar un módulo C y llamarlo desde una aplicación de ejemplo con una interfaz acotada. Comprobar fallos y compatibilidad. |
| Android | Backend SDL/NDK, adaptación del arranque a Activity, eventos táctiles, almacenamiento privado, suspensión y reanudación. Después, cadena reproducible de empaquetado y firmado | Generar un APK de desarrollo, instalarlo en emulador ARM64 y conservar estado tras cerrar o suspender la aplicación. |

En una ventana de **60–90 días**, la prioridad es que salgan varias versiones utilizables de escritorio y que evolucionen a partir de pruebas con aplicaciones reales. La interfaz y la distribución tienen prioridad sobre un APK comercial o una promesa de compatibilidad con Electron.

## Lenguaje y compatibilidad

La [especificación 0.1.0](neoferret-0.1.0.md) conserva el contrato planeado del perfil de juegos. El frontend definido allí sigue siendo un trabajo separado. Las APIs experimentales de escritorio se versionan en la [referencia instalada](referencia-api.md). Los proyectos existentes sin `kind` continúan funcionando como juegos.

Antes de estabilizar la plataforma, definiremos APIs base, servicios de escritorio y adaptadores por plataforma. Una aplicación hecha en NeoFerret podrá portar su lógica y sus datos por etapas. La interfaz HTML/CSS, el DOM, los procesos de Electron y sus dependencias Node requieren evaluar qué se reescribe y qué se integra mediante servicios. El SDK C y Android tienen hitos propios para evitar que detalles de un backend queden ligados al lenguaje del proyecto.
