"use strict";

const api = {
  log: [["message: string"], "", "Todos", "Escribe una línea en stderr. Admite hasta 8192 bytes."],
  quit: [[], "", "Vivo", "Solicita el cierre normal después del callback actual."],
  width: [[], "int", "Todos", "Ancho lógico de la ventana."],
  height: [[], "int", "Todos", "Alto lógico de la ventana."],
  keyDown: [["key: string"], "bool", "Vivo", "Devuelve si la tecla física sigue pulsada."],
  modifierDown: [["name: string"], "bool", "Vivo", "Estado de shift, ctrl o alt en el último evento de teclado con foco."],
  textCursorX: [["text: string", "index: int", "scale: int"], "float", "Vivo", "Posición lógica del cursor en un límite UTF-8."],
  textIndexAt: [["text: string", "x: float", "scale: int"], "int", "Vivo", "Índice UTF-8 más próximo a la posición X."],
  setDrawClip: [["x: int", "y: int", "w: int", "h: int"], "", "draw", "Limita el dibujo posterior al rectángulo indicado."],
  resetDrawClip: [[], "", "draw", "Quita el recorte de dibujo."],
  mouseInside: [[], "bool", "Vivo", "Indica si el puntero está en el área lógica con foco."],
  mouseX: [[], "float", "Vivo", "Coordenada X lógica o -1.0 fuera del área del juego."],
  mouseY: [[], "float", "Vivo", "Coordenada Y lógica o -1.0 fuera del área del juego."],
  mouseDown: [["button: string"], "bool", "Vivo", "Indica si se mantiene pulsado left, middle o right."],
  mousePressed: [["button: string"], "bool", "Vivo", "Indica si el botón se pulsó en este cuadro."],
  mouseReleased: [["button: string"], "bool", "Vivo", "Indica si el botón se liberó en este cuadro."],
  isApplication: [[], "bool", "Todos", "Indica si el manifiesto declara kind: app."],
  loadState: [[], "string", "load, update", "Lee hasta 64 KiB de estado persistente de la aplicación."],
  saveState: [["text: string"], "", "load, update, shutdown", "Guarda estado UTF-8 para el identificador de la aplicación."],
  setTextInput: [["enabled: bool"], "", "load, entrada, update", "Habilita o deshabilita la entrada de texto del sistema."],
  setTextInputArea: [["x: int", "y: int", "w: int", "h: int", "cursor: int"], "", "load, entrada, update", "Posiciona la composición del método de entrada en coordenadas lógicas."],
  drawText: [["text: string","x: float","y: float","scale: int","r: int","g: int","b: int","a: int"], "", "draw", "Dibuja una línea Unicode con escala entera de 1 a 8."],
  len: [["text: string"], "int", "Todos", "Cuenta bytes UTF-8."],
  toFloat: [["value: int"], "float", "Todos", "Convierte un entero a float."],
  toInt: [["value: float"], "int", "Todos", "Trunca hacia cero y valida el rango de int64."],
  clear: [["r: int", "g: int", "b: int", "a: int"], "", "draw", "Limpia el fondo con canales de 0 a 255."],
  fillRect: [["x: float","y: float","w: float","h: float","r: int","g: int","b: int","a: int"], "", "draw", "Dibuja un rectángulo, con mezcla alfa."],
  readText: [["path: string"], "string", "Vivo", "Lee un recurso UTF-8 de assets/, hasta 1 MiB."],
  loadTexture: [["path: string"], "Texture", "load, update", "Carga un BMP BI_RGB de 24 o 32 bits desde assets/."],
  freeTexture: [["texture: Texture"], "", "load, update, shutdown", "Libera la textura e invalida las copias de su identificador."],
  textureWidth: [["texture: Texture"], "int", "Vivo", "Ancho original en píxeles."],
  textureHeight: [["texture: Texture"], "int", "Vivo", "Alto original en píxeles."],
  drawTexture: [["texture: Texture","x: float","y: float","w: float","h: float"], "", "draw", "Dibuja y escala la textura completa."],
  drawTextureRegion: [["texture: Texture","sx: int","sy: int","sw: int","sh: int","x: float","y: float","w: float","h: float"], "", "draw", "Dibuja una región del atlas. La región debe caber en la textura."],
};

const callbacks = {
  load: ["", "Carga inicial, después de abrir la ventana."],
  keyPressed: ["key: string", "Recibe una pulsación física sin repetición automática."],
  keyRepeated: ["key: string", "Recibe la repetición automática de una tecla mantenida con foco."],
  keyReleased: ["key: string", "Recibe una liberación física o al perder el foco."],
  textEntered: ["text: string", "Recibe texto UTF-8 confirmado por el sistema."],
  textEditing: ["text: string", "Recibe el texto provisional del método de entrada."],
  update: ["dt: float", "Actualiza el estado. dt se mide en segundos."],
  draw: ["", "Dibuja antes de presentar el cuadro."],
  shutdown: ["", "Libera recursos durante un cierre normal."],
};

const keys = [..."abcdefghijklmnopqrstuvwxyz0123456789","space","enter","escape","tab","backspace","delete","home","end","left","right","up","down"];
const modifiers = ["shift","ctrl","alt"];
const mouseButtons = ["left","middle","right"];
const signature = (name, item) => `neoferret.${name}(${item[0].join(", ")})${item[1] ? ": " + item[1] : ""}`;

module.exports = {api, callbacks, keys, modifiers, mouseButtons, signature};
