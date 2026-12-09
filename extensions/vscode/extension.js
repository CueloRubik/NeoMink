"use strict";
const vscode = require("vscode");
const path = require("node:path");
const {access, constants, stat} = require("node:fs/promises");
const {api, callbacks, keys, modifiers, mouseButtons, signature} = require("./catalog");
const {canonical, codeOnly, declarations, imports, isGameSource, callbackIssues, callContext} = require("./model");

const LANGUAGE = "neomink";
const MAX_SOURCE = 256 * 1024;
const selector = {language: LANGUAGE, scheme: "file"};
const callable = new Map(Object.keys(api).map(name => [canonical(name), name]));
const kinds = {
  proc: vscode.SymbolKind.Function, func: vscode.SymbolKind.Function, iterator: vscode.SymbolKind.Function,
  template: vscode.SymbolKind.Function, macro: vscode.SymbolKind.Function, type: vscode.SymbolKind.Struct,
  var: vscode.SymbolKind.Variable, let: vscode.SymbolKind.Variable, const: vscode.SymbolKind.Constant
};

const sourceText = doc => doc.getText().slice(0,MAX_SOURCE);
const exists = async uri => {
  try { return Boolean((await vscode.workspace.fs.stat(uri)).type & vscode.FileType.File); }
  catch { return false; }
};

async function projectRoot(uri) {
  if (uri?.scheme !== "file") return undefined;
  const project = vscode.workspace.getWorkspaceFolder(uri)?.uri.fsPath;
  let folder = path.dirname(uri.fsPath);
  while (true) {
    const root = vscode.Uri.file(folder);
    if (await exists(vscode.Uri.joinPath(root,"main.nim"))) return root;
    const parent = path.dirname(folder);
    if (folder === project || parent === folder) return undefined;
    folder = parent;
  }
}

function docs(name, entry) {
  const value = new vscode.MarkdownString();
  value.appendCodeblock(signature(name,entry), LANGUAGE);
  value.appendText(entry[3]);
  value.appendMarkdown("\n\n**Phase:** ");
  value.appendText(entry[2]);
  return value;
}

const rangeFor = (doc, index, length) =>
  new vscode.Range(doc.positionAt(index),doc.positionAt(index+length));

function apiCompletion() {
  const items = Object.entries(api).map(([name,entry]) => {
    const item = new vscode.CompletionItem(name,vscode.CompletionItemKind.Function);
    item.detail = signature(name,entry);
    item.documentation = docs(name,entry);
    const snippet = new vscode.SnippetString(name + "(");
    entry[0].forEach((arg,index) => {
      if (index) snippet.appendText(", ");
      snippet.appendPlaceholder(arg.split(":")[0]);
    });
    snippet.appendText(")");
    item.insertText = snippet;
    item.command = {command:"editor.action.triggerParameterHints",title:"Show parameters"};
    return item;
  });
  for (const [name,kind] of [["Texture",vscode.CompletionItemKind.Class],["noTexture",vscode.CompletionItemKind.Constant]]) {
    const item = new vscode.CompletionItem(name,kind);
    item.detail = name === "Texture" ? "Texture handle" : "Empty texture handle";
    items.push(item);
  }
  return items;
}

function activate(context) {
  const diagnostics = vscode.languages.createDiagnosticCollection(LANGUAGE);
  const output = vscode.window.createOutputChannel("NeoMink");
  context.subscriptions.push(diagnostics,output);
  const pending = new Map();

  function check(doc) {
    if (doc.languageId !== LANGUAGE || path.basename(doc.fileName) !== "main.nim") {
      diagnostics.delete(doc.uri);
      return;
    }
    diagnostics.set(doc.uri,callbackIssues(sourceText(doc)).map(issue => {
      const entry = new vscode.Diagnostic(rangeFor(doc,issue.index,issue.name.length),issue.message,
        issue.warning ? vscode.DiagnosticSeverity.Warning : vscode.DiagnosticSeverity.Error);
      entry.source = "NeoMink";
      return entry;
    }));
  }

  async function detect(doc) {
    if (doc.isClosed || doc.uri.scheme !== "file" || !doc.fileName.endsWith(".nim")) return;
    if (doc.languageId === LANGUAGE) { check(doc); return; }
    if (!["nim","plaintext"].includes(doc.languageId)) return;
    if (vscode.workspace.getConfiguration(LANGUAGE,doc.uri).get("autoDetect",true) &&
        (isGameSource(sourceText(doc)) || await projectRoot(doc.uri))) {
      if (!doc.isClosed && doc.languageId !== LANGUAGE) {
        check(await vscode.languages.setTextDocumentLanguage(doc,LANGUAGE));
      }
    }
  }

  const failures = error => output.appendLine(String(error));
  context.subscriptions.push(
    vscode.workspace.onDidOpenTextDocument(doc => { detect(doc).catch(failures); }),
    vscode.workspace.onDidChangeTextDocument(({document}) => {
      if (document.languageId !== LANGUAGE && !document.fileName.endsWith(".nim")) return;
      const key = document.uri.toString();
      clearTimeout(pending.get(key));
      pending.set(key,setTimeout(() => {
        pending.delete(key);
        detect(document).catch(failures);
      },160));
    }),
    vscode.workspace.onDidCloseTextDocument(doc => {
      const key = doc.uri.toString();
      clearTimeout(pending.get(key));
      pending.delete(key);
      diagnostics.delete(doc.uri);
    }),
    {dispose: () => { for (const timer of pending.values()) clearTimeout(timer); }}
  );
  for (const doc of vscode.workspace.textDocuments) detect(doc).catch(failures);

  context.subscriptions.push(
    vscode.languages.registerCompletionItemProvider(selector,{
      provideCompletionItems(doc,pos) {
        const offset = doc.offsetAt(pos);
        if (offset > MAX_SOURCE) return [];
        const raw = sourceText(doc).slice(0,offset);
        const masked = codeOnly(raw);
        if (/\b(?:mink|neomink|neoferret)\s*\.\s*[\w_]*$/i.test(masked) && /\S$/.test(raw)) return apiCompletion();
        const fragment = /\b(?:mink|neomink|neoferret)\s*\.\s*(keyDown|modifierDown|mouseDown|mousePressed|mouseReleased)\s*\(\s*"([a-z0-9_]*)$/i.exec(raw);
        const active = fragment && callContext(masked)?.name.toLowerCase();
        if (fragment && active === fragment[1].toLowerCase() && masked.trimEnd().endsWith("(")) {
          const options = active === "keydown" ? keys : active === "modifierdown" ? modifiers : mouseButtons;
          return options.map(name => {
            const item = new vscode.CompletionItem(name,vscode.CompletionItemKind.Value);
            item.range = rangeFor(doc,offset-fragment[2].length,fragment[2].length);
            return item;
          });
        }
        if (raw !== masked && !/\S$/.test(masked) && /\S$/.test(raw)) return [];
        if (/^\s*proc\s+\w*$/i.test(doc.lineAt(pos.line).text.slice(0,pos.character))) {
          return Object.entries(callbacks).map(([name,[args,description]]) => {
            const item = new vscode.CompletionItem(name,vscode.CompletionItemKind.Snippet);
            item.detail = `proc ${name}*(${args})`;
            item.documentation = description;
            item.insertText = new vscode.SnippetString(`${name}*(${args}) =\n  \${1:discard}`);
            return item;
          });
        }
        const symbols = declarations(sourceText(doc)).filter(symbol => !symbol.indent && symbol.index < offset);
        return [...new Map(symbols.map(symbol => [symbol.name,symbol])).values()].map(symbol =>
          new vscode.CompletionItem(symbol.name,symbol.kind==="proc" ? vscode.CompletionItemKind.Function : vscode.CompletionItemKind.Variable));
      }
    },".","\""),
    vscode.languages.registerHoverProvider(selector,{
      provideHover(doc,pos) {
        const word = doc.getWordRangeAtPosition(pos, /[A-Za-z_][A-Za-z0-9_]*/);
        if (!word) return;
        const token = doc.getText(word);
        const prefix = doc.lineAt(pos.line).text.slice(0,word.start.character);
        if (/\b(?:mink|neomink|neoferret)\s*\.\s*$/.test(prefix)) {
          const name = callable.get(canonical(token));
          if (name) return new vscode.Hover(docs(name,api[name]),word);
          if (token === "Texture" || token === "noTexture") {
            return new vscode.Hover(token === "Texture"
              ? "Texture handle. Load it with loadTexture and release it with freeTexture."
              : "Reserved handle for a variable without a texture.",word);
          }
        }
        if (/^\s*proc\s+$/.test(prefix) && callbacks[token]) {
          const value = new vscode.MarkdownString();
          value.appendCodeblock(`proc ${token}*(${callbacks[token][0]})`,LANGUAGE);
          value.appendText(callbacks[token][1]);
          return new vscode.Hover(value,word);
        }
      }
    }),
    vscode.languages.registerSignatureHelpProvider(selector,{
      provideSignatureHelp(doc,pos) {
        const offset = doc.offsetAt(pos);
        if (offset > MAX_SOURCE) return;
        const context = callContext(codeOnly(sourceText(doc).slice(0,offset)));
        if (!context) return;
        const name = callable.get(canonical(context.name));
        if (!name) return;
        const entry = api[name];
        const item = new vscode.SignatureInformation(signature(name,entry),docs(name,entry));
        item.parameters = entry[0].map(arg => new vscode.ParameterInformation(arg));
        const help = new vscode.SignatureHelp();
        help.signatures = [item];
        help.activeSignature = 0;
        help.activeParameter = Math.max(0,Math.min(context.parameter,item.parameters.length-1));
        return help;
      }
    },"(",","),
    vscode.languages.registerDocumentSymbolProvider(selector,{
      provideDocumentSymbols(doc) {
        const top = declarations(sourceText(doc)).filter(symbol => !symbol.indent);
        return top.map((symbol,index) => {
          const word = rangeFor(doc,symbol.index,symbol.name.length);
          const endLine = index+1 < top.length ? Math.max(word.end.line,doc.positionAt(top[index+1].index).line-1) : doc.lineCount-1;
          return new vscode.DocumentSymbol(symbol.name,symbol.kind+(symbol.exported?" *":""),kinds[symbol.kind],
            new vscode.Range(doc.lineAt(word.start.line).range.start,doc.lineAt(endLine).range.end),word);
        });
      }
    }),
    vscode.languages.registerDefinitionProvider(selector,{provideDefinition})
  );

  const command = (name,fn) => context.subscriptions.push(vscode.commands.registerCommand(`neomink.${name}`,async () => {
    try { await fn(); }
    catch (error) { vscode.window.showErrorMessage(`NeoMink: ${error.message}`); }
  }));
  command("selectLanguage", async () => {
    const doc = vscode.window.activeTextEditor?.document;
    if (doc?.fileName.endsWith(".nim")) check(await vscode.languages.setTextDocumentLanguage(doc,LANGUAGE));
    else vscode.window.showInformationMessage("Open a .nim file to use NeoMink mode.");
  });
  command("runProject",async () => {
    const root = await activeRoot();
    if (root) await startTask("Run project",["run","--trusted",root.fsPath],root);
  });
  command("packProject",async () => {
    const root = await activeRoot();
    if (!root || !allowed()) return;
    const target = await vscode.window.showSaveDialog({
      defaultUri:vscode.Uri.file(path.join(path.dirname(root.fsPath),path.basename(root.fsPath)+".mink")),
      filters:{"NeoMink package":["mink"]}
    });
    if (target) await startTask("Package project",["pack",root.fsPath,"-o",target.fsPath],root);
  });
  command("verifyPackage",async () => {
    if (!allowed()) return;
    const target = await vscode.window.showOpenDialog({canSelectMany:false,filters:{"NeoMink package":["mink"]}});
    if (target?.length) await startTask("Verify package",["verify",target[0].fsPath]);
  });
  command("doctor",async () => startTask("Check installation",["doctor"]));
}

async function provideDefinition(doc,pos) {
  const word = doc.getWordRangeAtPosition(pos, /[A-Za-z_][A-Za-z0-9_]*/);
  if (!word) return;
  const wanted = doc.getText(word);
  const offset = doc.offsetAt(word.start);
  const source = sourceText(doc);
  const qualified = /\b(\w+)\s*\.\s*$/.exec(doc.lineAt(pos.line).text.slice(0,word.start.character))?.[1];
  const imported = imports(source);
  const onImport = imported.find(item => item.index <= offset && offset < item.index + item.path.length &&
    doc.positionAt(item.index).line === pos.line && /^\s*import\b/.test(doc.lineAt(pos.line).text));
  const item = onImport || (qualified && imported.find(candidate => canonical(candidate.alias) === canonical(qualified)));
  if (item && item.path !== "neomink" && !item.path.startsWith("std/") &&
      item.path.split("/").every(component => /^\w+$/.test(component))) {
    const root = await projectRoot(doc.uri);
    const locations = [vscode.Uri.file(path.dirname(doc.uri.fsPath)),root].filter(Boolean);
    for (const base of locations) {
      const uri = vscode.Uri.joinPath(base,item.path+".nim");
      if (!await exists(uri)) continue;
      if (onImport) return new vscode.Location(uri,new vscode.Position(0,0));
      const stat = await vscode.workspace.fs.stat(uri);
      if (stat.size > MAX_SOURCE) continue;
      const text = Buffer.from(await vscode.workspace.fs.readFile(uri)).toString("utf8");
      const match = declarations(text).find(entry => !entry.indent && entry.exported && canonical(entry.name)===canonical(wanted));
      if (match) {
        const before = text.slice(0,match.index).split("\n");
        return new vscode.Location(uri,new vscode.Position(before.length-1,before.at(-1).length));
      }
    }
  }
  if (qualified) return;
  const candidates = declarations(source).filter(entry => canonical(entry.name)===canonical(wanted));
  const match = candidates.find(entry=>!entry.indent);
  if (match) return new vscode.Location(doc.uri,rangeFor(doc,match.index,match.name.length));
}

function allowed() {
  if (vscode.workspace.isTrusted) return true;
  vscode.window.showWarningMessage("NeoMink commands require a trusted workspace.");
  return false;
}

async function activeRoot() {
  if (!allowed()) return;
  const doc = vscode.window.activeTextEditor?.document;
  let root = doc && await projectRoot(doc.uri);
  if (!root && doc?.languageId === LANGUAGE && path.basename(doc.fileName) === "main.nim") {
    root = vscode.Uri.file(path.dirname(doc.uri.fsPath));
  }
  if (!root && vscode.workspace.workspaceFolders?.length === 1) {
    const folder = vscode.workspace.workspaceFolders[0].uri;
    const entry = vscode.Uri.joinPath(folder,"main.nim");
    if (await exists(entry)) {
      const stat = await vscode.workspace.fs.stat(entry);
      if (await exists(vscode.Uri.joinPath(folder,"neomink.json")) ||
          (stat.size <= MAX_SOURCE && isGameSource(Buffer.from(await vscode.workspace.fs.readFile(entry)).toString("utf8")))) {
        root = folder;
      }
    }
  }
  if (root && !await exists(vscode.Uri.joinPath(root,"main.nim"))) root = undefined;
  if (!root) { vscode.window.showInformationMessage("Open a NeoMink project containing main.nim."); return; }
  if (doc?.isDirty && !await doc.save()) {
    vscode.window.showWarningMessage("Save the active file before continuing.");
    return;
  }
  return root;
}

async function startTask(label,args,root) {
  if (!allowed()) return;
  const folder = root && vscode.workspace.getWorkspaceFolder(root);
  const configured = vscode.workspace.getConfiguration(LANGUAGE,root).get("executablePath","");
  let executable = configured;
  if (!executable && process.platform === "linux") {
    const search = [
      ...(process.env.HOME ? [path.join(process.env.HOME, ".local", "bin")] : []),
      ...(process.env.PATH || "").split(path.delimiter).filter(Boolean)
    ];
    for (const name of ["mink", "neomink"]) {
      for (const directory of search) {
        const candidate = path.resolve(directory, name);
        try {
          if (!(await stat(candidate)).isFile()) continue;
          await access(candidate, constants.X_OK);
          executable = candidate;
          break;
        } catch {
          // Keep searching when a candidate is missing or cannot be executed.
        }
      }
      if (executable) break;
    }
  }
  executable ||= "mink";
  const options = root ? {cwd:root.fsPath} : {};
  const task = new vscode.Task({type:"neomink",operation:args[0]},folder || vscode.TaskScope.Workspace,
    label,"NeoMink",new vscode.ProcessExecution(executable,args,options),args[0] === "run" ? ["$neomink"] : []);
  task.presentationOptions = {reveal:vscode.TaskRevealKind.Always};
  await vscode.tasks.executeTask(task);
}

module.exports = {activate};
