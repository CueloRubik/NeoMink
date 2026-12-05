"use strict";
const vscode = require("vscode");
const assert = require("node:assert/strict");
const fs = require("node:fs/promises");
const path = require("node:path");

async function eventually(operation) {
  for (let step=0;step<100;step++) {
    const result = await operation();
    if (result) return result;
    await new Promise(resolve=>setTimeout(resolve,50));
  }
  throw new Error("The editor condition was not met");
}

async function run() {
  const root = vscode.workspace.workspaceFolders[0].uri.fsPath;
  const project = path.join(root,"game");
  await fs.mkdir(project);
  await fs.writeFile(path.join(project,"neomink.json"),'{"neomink":"0.1.0"}');
  await fs.writeFile(path.join(project,"movement.nim"),"proc nextX*(): float = 3.0\n");
  await fs.writeFile(path.join(project,"main.nim"),[
    "import mink",
    "import movement",
    "proc load() = discard",
    "proc update*(dt: int) = discard",
    "proc draw*() =",
    "  let x = movement.nextX()",
    "  mink.clear(1, 2, 3, 255)",
    "  mink.",
    '  discard mink.keyDown("le',
    '  discard mink.mousePressed("ri',
    ""
  ].join("\n"));
  await fs.writeFile(path.join(root,"plain.nim"),"let example = 3\n");
  const foreign = await vscode.workspace.openTextDocument(path.join(root,"plain.nim"));
  assert.notEqual(foreign.languageId,"neomink");

  const uri = vscode.Uri.file(path.join(project,"main.nim"));
  await vscode.window.showTextDocument(uri);
  const doc = await eventually(()=>vscode.workspace.textDocuments.find(item=>item.uri.toString()===uri.toString() && item.languageId==="neomink"));
  const issue = await eventually(()=>vscode.languages.getDiagnostics(uri).find(item=>item.message.includes("dt: float")));
  assert.equal(issue.source,"NeoMink");

  const pos = (line,column)=>new vscode.Position(line,column);
  const get = (which,where)=>vscode.commands.executeCommand(`vscode.execute${which}Provider`,uri,where);
  const hint = await get("Hover",pos(6, doc.lineAt(6).text.indexOf("clear") + 1));
  assert.ok(hint.some(item=>item.contents.some(value=>(typeof value==="string" ? value : value.value).includes("mink.clear"))),JSON.stringify(hint));
  const list = await get("CompletionItem",pos(7, doc.lineAt(7).text.length));
  assert.ok(list.items.some(item=>item.label==="drawTextureRegion"));
  const keyList = await get("CompletionItem",pos(8,doc.lineAt(8).text.length));
  assert.ok(keyList.items.some(item=>item.label==="left"));
  const buttons = await get("CompletionItem",pos(9,doc.lineAt(9).text.length));
  assert.ok(buttons.items.some(item=>item.label==="right"));
  assert.ok(!buttons.items.some(item=>item.label==="escape"));
  const signatures = await get("SignatureHelp",pos(6, doc.lineAt(6).text.indexOf("(") + 1));
  assert.ok(signatures.signatures[0].label.includes("mink.clear"));
  assert.ok(signatures.activeParameter>0);
  const definitions = await get("Definition",pos(5,20));
  assert.ok(definitions.some(item=>(item.uri||item.targetUri).fsPath.endsWith("movement.nim")));
  const symbols = await vscode.commands.executeCommand("vscode.executeDocumentSymbolProvider",uri);
  assert.ok(symbols.some(item=>item.name==="draw"));
  const commands = await vscode.commands.getCommands(true);
  assert.ok(commands.includes("neomink.runProject"));
  assert.notEqual(foreign.languageId,"neomink");

  const executable = process.env.NEOMINK_TEST_EXECUTABLE;
  if (executable) {
    if (executable !== "default") {
      await vscode.workspace.getConfiguration("neomink").update("executablePath",executable,vscode.ConfigurationTarget.Workspace);
    }
    const playable = path.join(root,"playable");
    await fs.mkdir(playable);
    await fs.writeFile(path.join(playable,"neomink.json"),'{"neomink":"0.1.0","title":"Juego de prueba","width":320,"height":240}');
    await fs.writeFile(path.join(playable,"main.nim"),"import mink\nproc load*() =\n  mink.quit()\n");
    await vscode.window.showTextDocument(vscode.Uri.file(path.join(playable,"main.nim")));
    const code = new Promise(resolve => {
      const subscription = vscode.tasks.onDidEndTaskProcess(event => {
        if (event.execution.task.source === "NeoMink") { subscription.dispose(); resolve(event.exitCode); }
      });
    });
    await vscode.commands.executeCommand("neomink.runProject");
    assert.equal(await Promise.race([code,new Promise(resolve=>setTimeout(()=>resolve(-1),10000))]),0);
  }
  await fs.writeFile(path.join(root,".verified"),"OK");
  console.log("Language mode, completion, keys, diagnostics, hover, symbols, and definitions verified in VS Code");
}
module.exports = {run};
