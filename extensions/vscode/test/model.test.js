"use strict";
const {test} = require("node:test");
const a = require("node:assert/strict");
const fs = require("node:fs");
const {api} = require("../catalog");
const {codeOnly,declarations,imports,isGameSource,callbackIssues,callContext} = require("../model");

test("distinguishes NeoMink imports from normal Nim code and comments",() => {
  a.equal(isGameSource("import os\n"),false);
  a.equal(isGameSource('#[\nimport neomink\n]#\nlet a = """\nimport neomink\n"""'),false);
  a.equal(isGameSource("import mink, game/rules"),true);
  a.equal(isGameSource("import neomink"),true);
  a.equal(isGameSource("import neoferret"),true);
});
test("preserves offsets and finds grouped imports",() => {
  const raw = "#[外#[ string ]#]#\nproc draw*() =\n  discard\n";
  a.equal(codeOnly(raw).length,raw.length);
  const [draw] = declarations(raw);
  a.equal(raw.slice(draw.index,draw.index+draw.name.length),"draw");
  a.deepEqual(imports("import game/[rules, board], helpers as tools").map(x=>[x.path,x.alias]),
    [["game/rules","rules"],["game/board","board"],["helpers","tools"]]);
});
test("detects incompatible and duplicate callbacks and missing exports",() => {
  const issues = callbackIssues("proc draw() = discard\nproc update*(\n dt: int\n) = discard\nproc draw*() = discard\nproc keyPressed*(k: string) = discard");
  a.equal(issues.length,3);
  a.equal(issues[0].warning,true);
  a.match(issues[1].message,/dt: float/);
  a.match(issues[2].message,/Multiple procedures/);
});
test("counts current call separators and masks incomplete strings",() => {
  a.deepEqual(callContext(codeOnly('neomink.fillRect(f(1, 2), foo[3], ')),{char:"(",name:"fillRect",parameter:2});
  a.deepEqual(callContext(codeOnly('mink.loadTexture("')), {char:"(",name:"loadTexture",parameter:0});
  a.equal(codeOnly('neomink.keyDown("le').trimEnd(),'neomink.keyDown(');
});
test("the catalog covers the guest API",() => {
  const guest = fs.readFileSync(require("node:path").join(__dirname,"../../../guest/mink.nim"),"utf8");
  const exported = [...guest.matchAll(/^proc (\w+)\*/gm)].map(x=>x[1]).sort();
  a.deepEqual(Object.keys(api).sort(),exported);
});
