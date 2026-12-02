# Circuito Prisma

Recoge todos los fragmentos dorados de cada sector para activar la salida. Esquiva los drones rojos. Empiezas con tres vidas y cada choque reinicia el sector actual. Completa los tres sectores para ganar.

| Tecla | Acción |
|---|---|
| Flechas | Moverte |
| P | Pausar o continuar |
| R | Reiniciar desde el primer sector |
| Escape | Salir |

En `assets/` están los tres mapas. Los archivos en `game/` separan la lectura del tablero, las reglas y el dibujo. `main.nim` conecta esas partes con los callbacks de NeoFerret.

Abre la carpeta en VS Code y ejecuta la tarea **NeoFerret: ejecutar proyecto**, o arrastra la carpeta a la ventana de inicio de NeoFerret.
