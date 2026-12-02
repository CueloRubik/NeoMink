# Hoja de ruta de Nexum

La [especificación 0.1.0](nexum-0.1.0.md) define el objetivo de conformidad. Las pre-alfas entregan partes de ese objetivo y conservan su propio número de versión.

| Hito | Entrega | Criterio de aceptación |
|---|---|---|
| Pre-Alfa 0.0.1 | Motor 2D con VM de Nim 2.2.4, SDL3, callbacks de inicio, actualización, dibujo y cierre | Un proyecto local importa módulos, conserva estado y dibuja entre cuadros |
| Pre-Alfa 0.0.2 | Paquete Linux amd64 con SDL3, biblioteca de ejecución de Nim, API invitada, lanzador e instalador por usuario. Diálogo sin proyecto, error para entradas inválidas, plantilla de tareas VS Code y asociación MIME con icono | Probar una copia reubicada con el mismo comando para carpetas y paquetes. Validar el menú de aplicaciones y el lanzamiento con una ruta como argumento |
| Frontend conforme | Lexer, parser, AST, validación de imports, tipos, fases, inicializadores y semántica exacta | Cada producción admitida tiene pruebas positivas, entradas rechazadas y diagnósticos con ubicación. Los archivos conservan la extensión `.nim` y se programan sin instalar Nim |
| Contenedor nativo | Formato `.nexum` con identidad propia reconocible por el escritorio. ZIP acotado como estructura interna, con firma de formato y revisión del contrato normativo. VFS de solo lectura, sin extracción al disco, para módulos y recursos | Doble clic abre Nexum mediante la asociación del sistema. Carpeta y paquete ejecutan el mismo juego. Un paquete inválido muestra un diagnóstico. La versión documenta cómo abrir los paquetes anteriores |
| Ejecución aislada | Proceso trabajador, cuotas, protocolo local y gestión de errores. Callbacks de teclado, texturas y resto de API 0.1.0 | Pasar el corpus de lenguaje, los casos de aislamiento y las pruebas de renderizado |
| Distribución Linux 0.1.0 | Instalador de aplicación para Debian 13 amd64, comando `nexum` en PATH, ventana de inicio y arrastrar carpetas o paquetes desde el escritorio y sobre la ventana. Integración MIME e iconos, además de generación de juegos ELF y DEB | Instalar en una máquina limpia sin Nim ni SDL3, ejecutar proyecto desde terminal, VS Code, doble clic y arrastre. Verificar instalación, actualización y desinstalación, además del funcionamiento en X11 y Wayland |

La pre-alfa usa la VM de Nim directamente y admite proyectos de confianza. Cargar un paquete de esta versión implica montar sus archivos en un directorio temporal privado durante la ejecución. Hasta completar el frontend y el aislamiento, la ejecución desde el lanzador gráfico requiere confirmación.
