# Validación de Alpha en Linux

La primera Alpha se basa en la 0.0.64 y abre la etapa de pruebas del motor y SDK en Ubuntu 24.04 amd64. La [verificación de la 0.0.64](https://github.com/CueloRubik/NeoMink/actions/runs/47669467558) cubrió el runtime, la instalación, los paquetes, X11, Wayland y el modo aislado optativo.

La rama Alpha repite la suite en [GitHub Actions](https://github.com/CueloRubik/NeoMink/actions/workflows/linux.yml) antes de generar el paquete de prueba. La suite de escritorio usa Xvfb y Weston con renderizado por software. La comprobación de aislamiento con ventana cubre Wayland, Bubblewrap y guardado temporal.

Durante Alpha se evaluarán dispositivos físicos, escritorios reales y compatibilidad fuera de Ubuntu 24.04. El [perfil 0.1 en borrador](neomink-0.1.0.md) describe objetivos de conformidad que siguen pendientes para una versión estable.
