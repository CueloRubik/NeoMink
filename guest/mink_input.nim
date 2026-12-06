import mink, mink_csv

type
  InputSource = enum
    inputKey, inputButton, inputAxis
  InputBinding = object
    source: InputSource
    control: string
    direction: float
  InputAction = object
    name: string
    bindings: seq[InputBinding]
    previous, current: float
  ActionMap* = object
    actions: seq[InputAction]

const
  extraKeys = ["space", "enter", "escape", "tab", "backspace", "delete", "home", "end",
               "pageup", "pagedown", "left", "right", "up", "down"]
  padButtons = ["south", "east", "west", "north", "back", "guide", "start", "leftstick",
                "rightstick", "leftshoulder", "rightshoulder", "dpadup", "dpaddown",
                "dpadleft", "dpadright"]
  padAxes = ["leftx", "lefty", "rightx", "righty", "lefttrigger", "righttrigger"]

proc actionIndex(map: ActionMap; name: string): int =
  for index, action in map.actions:
    if action.name == name:
      return index
  -1

proc actionCount*(map: ActionMap): int = map.actions.len

proc hasAction*(map: ActionMap; name: string): bool =
  map.actionIndex(name) >= 0

proc validName(name: string): bool =
  if system.len(name) < 1 or system.len(name) > 32 or name[0] notin {'a'..'z'}:
    return false
  for ch in name:
    if ch notin {'a'..'z', '0'..'9', '-'}:
      return false
  true

proc parseBinding(source, control: string): InputBinding =
  case source
  of "key":
    doAssert (system.len(control) == 1 and control[0] in {'a'..'z', '0'..'9'}) or control in extraKeys,
      "Unknown action key: " & control
    InputBinding(source: inputKey, control: control)
  of "button":
    doAssert control in padButtons, "Unknown action button: " & control
    InputBinding(source: inputButton, control: control)
  of "axis":
    doAssert system.len(control) >= 2 and control[^1] in {'+', '-'},
      "An action axis needs a + or - suffix"
    let axis = control[0 ..< system.len(control) - 1]
    doAssert axis in padAxes, "Unknown action axis: " & axis
    doAssert control[^1] == '+' or axis notin ["lefttrigger", "righttrigger"],
      "Gamepad triggers only support the positive direction"
    InputBinding(source: inputAxis, control: axis,
                 direction: (if control[^1] == '+': 1.0 else: -1.0))
  else:
    doAssert false, "Unknown action source: " & source
    InputBinding()

proc parseActions*(csv: string): ActionMap =
  let table = parseCsv(csv)
  doAssert table.ok(), "Action CSV: " & table.error
  doAssert table.columnCount() == 3 and table.rowCount() <= 257 and
    table.cell(0, 0) == "action" and table.cell(0, 1) == "source" and
    table.cell(0, 2) == "control", "Expected action,source,control (up to 256 bindings)"
  for row in 1 ..< table.rowCount():
    let name = table.cell(row, 0)
    doAssert validName(name), "Invalid action name: " & name
    let binding = parseBinding(table.cell(row, 1), table.cell(row, 2))
    var index = result.actionIndex(name)
    if index < 0:
      doAssert result.actions.len < 64, "Too many input actions"
      index = result.actions.len
      result.actions.add(InputAction(name: name))
    for existing in result.actions[index].bindings:
      let duplicate = existing.source == binding.source and existing.control == binding.control and
        existing.direction == binding.direction
      doAssert not duplicate, "Duplicate binding for action: " & name
    result.actions[index].bindings.add(binding)

proc loadActions*(path: string): ActionMap =
  parseActions(mink.readText(path))

proc actionAxisValue*(value, deadzone: float): float =
  doAssert deadzone >= 0.0 and deadzone < 1.0, "Action deadzone must be in [0, 1)"
  doAssert value >= -1.0 and value <= 1.0, "Action axis value must be in [-1, 1]"
  max(0.0, (value - deadzone) / (1.0 - deadzone))

proc updateActions*(map: var ActionMap; slot = 1; deadzone = 0.2) =
  doAssert slot >= 1 and slot <= 4, "Gamepad slot must be between 1 and 4"
  doAssert deadzone >= 0.0 and deadzone < 1.0, "Action deadzone must be in [0, 1)"
  let connected = mink.gamepadConnected(slot)
  for index in 0 ..< map.actions.len:
    var current = 0.0
    for binding in map.actions[index].bindings:
      case binding.source
      of inputKey:
        if mink.keyDown(binding.control): current = 1.0
      of inputButton:
        if connected and mink.gamepadDown(binding.control, slot): current = 1.0
      of inputAxis:
        if connected:
          let directed = mink.gamepadAxis(binding.control, slot) * binding.direction
          current = max(current, actionAxisValue(directed, deadzone))
      if current == 1.0:
        break
    map.actions[index].previous = map.actions[index].current
    map.actions[index].current = current

proc actionValue*(map: ActionMap; name: string): float =
  let index = map.actionIndex(name)
  if index < 0: 0.0 else: map.actions[index].current

proc actionDown*(map: ActionMap; name: string): bool =
  map.actionValue(name) > 0.0

proc actionPressed*(map: ActionMap; name: string): bool =
  let index = map.actionIndex(name)
  index >= 0 and map.actions[index].previous == 0.0 and map.actions[index].current > 0.0

proc actionReleased*(map: ActionMap; name: string): bool =
  let index = map.actionIndex(name)
  index >= 0 and map.actions[index].previous > 0.0 and map.actions[index].current == 0.0
