import std/[json, os, unicode]
import ./[config, package_format, package_writer, packages, selection]

proc locate(source: string): ProjectSource =
  result = locateProject(source)
  if result.kind == missingSource:
    reject("Open main.nim, a folder containing it, or a .mink package.")
  if result.kind == folderSource: result.path = expandFilename(result.path)

proc description(kind: SourceKind): string =
  if kind == folderSource: "folder" else: "package"

proc contents(source: ProjectSource): ProjectContents =
  case source.kind
  of folderSource: inspectProjectFolder(source.path, manifestLimit)
  of packageSource: inspectPackage(source.path, manifestLimit)
  of missingSource: reject("Missing project.")

proc manifestText(snapshot: ProjectContents): string =
  if snapshot.manifestOversized: reject("Project manifest exceeds 16 KiB")
  if validateUtf8(snapshot.manifest) != -1:
    reject("Project manifest must be UTF-8")
  snapshot.manifest

proc inspectProject*(source: string): JsonNode =
  let project = locate(source)
  let snapshot = contents(project)
  var manifest = newJNull()
  if snapshot.manifestName.len != 0:
    manifest = parseJson(snapshot.manifestText())
    if manifest.kind != JObject: reject("Project manifest must contain a JSON object.")
  %*{"kind": project.kind.description(), "files": snapshot.count, "manifest": manifest}

proc checkProject*(source: string): JsonNode =
  result = %*{
    "ok": false, "source": source, "kind": nil, "files": nil,
    "manifestName": nil, "project": nil,
    "checks": {"layout": false, "packageIntegrity": nil, "manifest": nil},
    "diagnostic": nil, "executed": false
  }
  let checks = result["checks"]
  var snapshot: ProjectContents
  try:
    let project = locate(source)
    result["kind"] = %project.kind.description()
    if project.kind == packageSource: checks["packageIntegrity"] = %false
    snapshot = contents(project)
    checks["layout"] = %true
    if project.kind == packageSource: checks["packageIntegrity"] = %true
    result["files"] = %snapshot.count
    if snapshot.manifestName.len != 0:
      result["manifestName"] = %snapshot.manifestName
  except CatchableError as err:
    result["diagnostic"] = %err.msg
    return

  try:
    var project = defaultProject()
    if snapshot.manifestName.len != 0:
      project.applyManifest(snapshot.manifestText(), snapshot.manifestName.splitFile.name)
    result["project"] = project.projectMetadata()
    checks["manifest"] = %true
    result["ok"] = %true
  except CatchableError as err:
    checks["manifest"] = %false
    result["diagnostic"] = %err.msg
