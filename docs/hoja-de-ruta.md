# Hoja de ruta de NeoFerret

La [especificación 0.1.0](neoferret-0.1.0.md) define el objetivo de conformidad. Las pre-alfas entregan partes de ese objetivo y conservan su propio número de versión.

| Hito | Entrega | Criterio de aceptación |
|---|---|---|
| Pre-Alfa 0.0.1 | Motor 2D con VM de Nim 2.2.4, SDL3, callbacks de inicio, actualización, dibujo y cierre | Un proyecto local importa módulos, conserva estado y dibuja entre cuadros |
| Pre-Alfa 0.0.2 | Paquete Linux amd64 con SDL3, biblioteca de ejecución de Nim, API invitada, lanzador e instalador por usuario. Diálogo sin proyecto, error para entradas inválidas, plantilla de tareas VS Code y asociación MIME con icono | Probar una copia reubicada con el mismo comando para carpetas y paquetes. Validar el menú de aplicaciones y el lanzamiento con una ruta como argumento |
| Pre-Alfa 0.0.3 | Ventana de inicio con arrastre y comando `pack` | Abrir y cerrar la ventana, simular un archivo arrastrado y verificar que se entrega la ruta. Generar paquetes reproducibles y conservar destinos existentes |
| Pre-Alfa 0.0.4 | Callbacks de pulsación y liberación, estado de teclado ordenado y lectura de recursos UTF-8. Circuito Prisma como único ejemplo | Verificar repeticiones, pérdida de foco, diagnóstico de firmas y lectura de mapas en carpeta y paquete. Probar tres sectores con movimiento, colisiones y reinicio |
| Pre-Alfa 0.0.5 | Identidad visual de NeoFerret y de sus paquetes, verificación de archivos sin ejecución y validación de geometría de dibujo | Instalar iconos distintos para la aplicación y los archivos. Detectar paquetes dañados y rutas incompatibles, y comprobar los límites de `neoferret.fillRect` |
| Pre-Alfa 0.0.6 | Aplicación NeoFerret, extensión `.nfgame`, firma `NFGAME08`, API `neoferret`, iconos de cobre y Snake Brasa | Comprobar los identificadores instalados, el icono de cada tipo de elemento y la ejecución de los dos ejemplos |
| Frontend conforme | Lexer, parser, AST, validación de imports, tipos, fases, inicializadores y semántica exacta | Cada producción admitida tiene pruebas positivas, entradas rechazadas y diagnósticos con ubicación. Los archivos conservan la extensión `.nim` y se programan sin instalar Nim |
| Contenedor nativo | Formato `.nfgame` con identidad propia reconocible por el escritorio. ZIP acotado como estructura interna, con firma de formato y revisión del contrato normativo. VFS de solo lectura, sin extracción al disco, para módulos y recursos | Doble clic abre NeoFerret mediante la asociación del sistema. Carpeta y paquete ejecutan el mismo juego. Un paquete inválido muestra un diagnóstico. La versión documenta cómo abrir los paquetes anteriores |
| Ejecución aislada | Proceso trabajador, cuotas, protocolo local y gestión de errores. Texturas y resto de API 0.1.0 | Pasar el corpus de lenguaje, los casos de aislamiento y las pruebas de renderizado |
| Distribución Linux 0.1.0 | Instalador de aplicación para Debian 13 amd64, comando `neoferret` en PATH, ventana de inicio y arrastrar carpetas o paquetes desde el escritorio y sobre la ventana. Integración MIME e iconos, además de generación de juegos ELF y DEB | Instalar en una máquina limpia sin Nim ni SDL3, ejecutar proyecto desde terminal, VS Code, doble clic y arrastre. Verificar instalación, actualización y desinstalación, además del funcionamiento en X11 y Wayland |

La pre-alfa usa la VM de Nim directamente y admite proyectos de confianza. La versión 0.0.6 escribe la firma `NFGAME08` seguida de una estructura ZIP reproducible y también lee ZIP sin firma con extensión `.nfgame`. La firma es provisional y su función es identificar el formato. Los módulos se cargan desde un directorio temporal privado durante la ejecución hasta integrar la VFS. El lanzador gráfico pide confirmación antes de ejecutar un juego.

La Pre-Alfa 0.0.7 instala los iconos PNG originales de NeoFerret en tamaños de 32 a 256 píxeles y registra un identificador de icono propio para los paquetes.

La Pre-Alfa 0.0.8 añade el contenedor de juego `.nfgame`, la plantilla `new` y la inspección de proyectos y paquetes con `info`.

La Pre-Alfa 0.0.9 añade texturas BMP, gestión de sus identificadores y el juego Estación Lumen como ejemplo completo.

La Pre-Alfa 0.0.10 añade regiones de textura, Atlas Orbital y una guía de sintaxis y API para la versión instalada.

La Pre-Alfa 0.0.11 añade la extensión NeoFerret para VS Code y el diagnóstico de instalación con `doctor`.

La Pre-Alfa 0.0.12 permite consultar el ratón en coordenadas lógicas y las transiciones de botones. Faro de Cristal muestra la API y VS Code completa los nombres de los botones. Estas funciones son una extensión de pre-alfa que no forma parte del perfil normativo 0.1.0.
