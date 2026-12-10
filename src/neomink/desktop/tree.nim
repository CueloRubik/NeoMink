import std/[algorithm, os]
import ../project/config

type
  TreeItem* = tuple[path: string, folder: bool, depth: int]
  ProjectTree* = object
    items*: seq[TreeItem]
    opened*: seq[string]
    resources*: bool
    first*: int
    selected*: string

const treeLimit = 512

proc scan(tree: ProjectTree; root, directory: string; depth: int; items: var seq[TreeItem]) =
  if items.len >= treeLimit or depth > 12: return
  if directory.len > 0 and symlinkExists(root / directory): return
  var children: seq[TreeItem]
  for kind, name in walkDir(root / directory, relative = true):
    if name.len == 0 or name[0] == '.' or kind notin {pcDir, pcFile}: continue
    children.add((directory / name, kind == pcDir, depth))
    if children.len == treeLimit: break
  children.sort(proc(a, b: TreeItem): int =
    result = cmp(b.folder, a.folder)
    if result == 0: result = cmp(a.path, b.path))
  for child in children:
    if items.len >= treeLimit: break
    items.add(child)
    if child.folder and child.path in tree.opened:
      tree.scan(root, child.path, depth + 1, items)

proc refresh*(tree: var ProjectTree; root: string) =
  tree.items.setLen(0)
  let directory = if tree.resources: "assets" else: ""
  if tree.resources and (not dirExists(root / directory) or symlinkExists(root / directory)):
    return
  tree.scan(root, directory, 0, tree.items)
  tree.first = clamp(tree.first, 0, max(0, tree.items.len - 1))

proc select*(tree: var ProjectTree; root: string; index: int): TreeItem =
  result = tree.items[index]
  tree.selected = result.path
  if result.folder:
    let offset = tree.opened.find(result.path)
    if offset < 0: tree.opened.add(result.path)
    else: tree.opened.delete(offset)
    tree.refresh(root)

proc caption*(tree: ProjectTree; item: TreeItem): string =
  let prefix = if not item.folder: "  " elif item.path in tree.opened: "- " else: "+ "
  prefix & windowTitle(item.path.extractFilename)
