const helpSections* = [
  (title: "Start a project", lines: [
    "Create a template project from New, or open a folder with main.nim.",
    "Open source and New source work within the selected project.",
    "Opening a package or folder does not execute Nim.",
    "Use the Examples catalog to copy a bundled project."
  ]),
  (title: "Minkify", lines: [
    "Ctrl+S saves one tab. Ctrl+Shift+S saves all tabs.",
    "Ctrl+F finds text. Ctrl+H replaces a match. Ctrl+Space offers completions.",
    "Ctrl+P opens a project file. Ctrl+G jumps to a line.",
    "Use Reload if the source has changed outside NeoMink."
  ]),
  (title: "Run and export", lines: [
    "Ctrl+Enter runs a project after you confirm that you trust it.",
    "Shift+Esc stops the worker. Click a diagnostic to open its source.",
    "Use the Console prompt for mink check ., mink build and mink --help.",
    "Export creates a portable Linux ZIP for Ubuntu 24.04 amd64."
  ]),
  (title: "Mink SDK", lines: [
    "Import mink in main.nim to draw, play sound and handle input.",
    "Put project assets under assets/ and load them by relative path.",
    "Load assets in load() and isolate graphics calls in draw().",
    "Choose an example for a runnable lesson and an API reference."
  ]),
]
