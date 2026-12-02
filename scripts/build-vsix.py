#!/usr/bin/env python3
from pathlib import Path
import json
import sys
import zipfile
from xml.sax.saxutils import quoteattr

root = Path(__file__).resolve().parents[1] / "extensions" / "vscode"
package = json.loads((root / "package.json").read_text(encoding="utf-8"))
if len(sys.argv) != 2:
    raise SystemExit("Uso: build-vsix.py <archivo.vsix>")
target = Path(sys.argv[1])
if target.suffix != ".vsix":
    raise SystemExit("La salida debe terminar en .vsix")

identity = " ".join(f"{key}={quoteattr(package[field])}" for key, field in (
    ("Id", "name"), ("Version", "version"), ("Publisher", "publisher")))
engine = quoteattr(package["engines"]["vscode"])
manifest = f'''<?xml version="1.0" encoding="utf-8"?>
<PackageManifest Version="2.0.0" xmlns="http://schemas.microsoft.com/developer/vsx-schema/2011">
  <Metadata>
    <Identity {identity} Language="es"/>
    <DisplayName>NeoFerret</DisplayName>
    <Description>Herramientas de edición para juegos NeoFerret.</Description>
    <Icon>extension/icon.png</Icon>
    <Properties><Property Id="Microsoft.VisualStudio.Code.Engine" Value={engine}/></Properties>
  </Metadata>
  <Installation><InstallationTarget Id="Microsoft.VisualStudio.Code"/></Installation>
  <Dependencies/>
  <Assets>
    <Asset Type="Microsoft.VisualStudio.Code.Manifest" Path="extension/package.json" Addressable="true"/>
    <Asset Type="Microsoft.VisualStudio.Services.Icons.Default" Path="extension/icon.png" Addressable="true"/>
    <Asset Type="Microsoft.VisualStudio.Services.Content.Details" Path="extension/README.md" Addressable="true"/>
  </Assets>
</PackageManifest>
'''
types = '''<?xml version="1.0" encoding="utf-8"?>
<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">
  <Default Extension="vsixmanifest" ContentType="text/xml"/>
  <Default Extension="json" ContentType="application/json"/>
  <Default Extension="js" ContentType="application/javascript"/>
  <Default Extension="md" ContentType="text/markdown"/>
  <Default Extension="png" ContentType="image/png"/>
</Types>
'''

files = ["package.json", "README.md", "icon.png", "catalog.js", "model.js", "extension.js",
         "language-configuration.json", "syntaxes/neoferret.tmLanguage.json", "snippets/neoferret.json"]

def add(archive, name, content):
    item = zipfile.ZipInfo(name)
    item.create_system = 3
    item.external_attr = 0o100644 << 16
    archive.writestr(item, content, compress_type=zipfile.ZIP_DEFLATED)

with zipfile.ZipFile(target, "x") as archive:
    add(archive, "[Content_Types].xml", types)
    add(archive, "extension.vsixmanifest", manifest)
    for name in files:
        add(archive, f"extension/{name}", (root / name).read_bytes())
print(target)
