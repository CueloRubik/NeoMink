"use strict";
const {test} = require("node:test");
const a = require("node:assert/strict");
const fs = require("node:fs");
const {api} = require("../catalog");
const {codeOnly,declarations,imports,isGameSource,callbackIssues,callContext} = require("../model");

test("distingue NeoFerret de código Nim normal y de texto comentado",() => {
  a.equal(isGameSource("import os\n"),false);
  a.equal(isGameSource('#[\nimport neoferret\n]#\nlet a = """\nimport neoferret\n"""'),false);
  a.equal(isGameSource("import neoferret, game/rules"),true);
});
test("conserva los offsets y encuentra imports agrupados",() => {
  const raw = "#[外#[ string ]#]#\nproc draw*() =\n  discard\n";
  a.equal(codeOnly(raw).length,raw.length);
  const [draw] = declarations(raw);
  a.equal(raw.slice(draw.index,draw.index+draw.name.length),"draw");
  a.deepEqual(imports("import game/[rules, board], helpers as tools").map(x=>[x.path,x.alias]),
    [["game/rules","rules"],["game/board","board"],["helpers","tools"]]);
});
test("detecta firmas incompatibles, duplicados y procedimientos sin exportar",() => {
  const issues = callbackIssues("proc draw() = discard\nproc update*(\n dt: int\n) = discard\nproc draw*() = discard\nproc keyPressed*(k: string) = discard");
  a.equal(issues.length,3);
  a.equal(issues[0].warning,true);
  a.match(issues[1].message,/dt: float/);
  a.match(issues[2].message,/Más de un/);
});
test("cuenta solo comas de la llamada activa y enmascara comillas incompletas",() => {
  a.deepEqual(callContext(codeOnly('neoferret.fillRect(f(1, 2), foo[3], ')),{char:"(",name:"fillRect",parameter:2});
  a.equal(codeOnly('neoferret.keyDown("le').trimEnd(),'neoferret.keyDown(');
});
test("el catálogo cubre la API invitada",() => {
  const guest = fs.readFileSync(require("node:path").join(__dirname,"../../../guest/neoferret.nim"),"utf8");
  const exported = [...guest.matchAll(/^proc (\w+)\*/gm)].map(x=>x[1]).sort();
  a.deepEqual(Object.keys(api).sort(),exported);
});
