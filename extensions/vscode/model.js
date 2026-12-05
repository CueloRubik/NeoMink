"use strict";
const {callbacks} = require("./catalog");

const canonical = name => name[0] + name.slice(1).replace(/_/g, "").toLowerCase();

function codeOnly(source) {
  const token = /#\[|\]#|"""|"(?:\\.|[^"\n\\])*(?:"|$)|'(?:\\.|[^'\n\\])'|#[^\n]*/g;
  // Scan comments and strings separately so a quote or newline inside a block stays masked.
  let depth = 0;
  let multiline = false;
  const output = [];
  for (const line of source.split("\n")) {
    let index = 0;
    let cleaned = "";
    while (index < line.length) {
      if (depth) {
        const pair = line.slice(index,index+2);
        if (pair === "#[") depth++;
        if (pair === "]#") depth--;
        const span = pair === "#[" || pair === "]#" ? 2 : 1;
        cleaned += " ".repeat(span);
        index += span;
      } else if (multiline) {
        const close = line.startsWith('"""', index);
        if (close) multiline = false;
        cleaned += close ? "   " : " ";
        index += close ? 3 : 1;
      } else {
        token.lastIndex = index;
        const match = token.exec(line);
        if (!match) { cleaned += line.slice(index); break; }
        cleaned += line.slice(index, match.index);
        let span = match[0].length;
        if (line.startsWith("#[",match.index)) { depth = 1; span = 2; }
        else if (match[0] === '"""') multiline = true;
        else if (match[0] === "]#") { cleaned += match[0]; index = match.index+span; continue; }
        cleaned += " ".repeat(span);
        index = match.index+span;
      }
    }
    output.push(cleaned);
  }
  return output.join("\n");
}
function declarations(source) {
  const code = codeOnly(source);
  const pattern = /^( *)(proc|func|iterator|template|macro|type|let|var|const)[ \t]+([A-Za-z_]\w*)(\*)?(?=\s|[(:=\[]|$)/gm;
  return Array.from(code.matchAll(pattern), hit => ({
    indent: hit[1].length, kind: hit[2], name: hit[3], exported: Boolean(hit[4]),
    index: hit.index + hit[1].length + hit[2].length + hit[0].slice(hit[1].length+hit[2].length).indexOf(hit[3]),
    after: hit.index + hit[0].length
  }));
}
function imports(source) {
  const items = [];
  for (const hit of codeOnly(source).matchAll(/^\s*import[ \t]+([^\n]+)/gm)) {
    const origin = hit.index + hit[0].indexOf(hit[1]);
    for (const item of hit[1].matchAll(/([\w/]+)\/\[([\w, \t]+)\]|([\w/]+)(?:[ \t]+as[ \t]+(\w+))?/g)) {
      const index = origin + item.index;
      if (item[1]) {
        for (const member of item[2].matchAll(/\w+/g)) {
          items.push({path: item[1] + "/" + member[0], alias: member[0], index: index + item[0].indexOf("[") + 1 + member.index});
        }
      } else {
        items.push({path: item[3], alias: item[4] || item[3].split("/").at(-1), index});
      }
    }
  }
  return items;
}
function isGameSource(source) {
  return imports(source).some(item => ["mink", "neomink", "neoferret"].includes(item.path));
}
function callbackIssues(source) {
  const code = codeOnly(source);
  const aliases = new Map(Object.keys(callbacks).map(name => [canonical(name), name]));
  const seen = new Set();
  const issues = [];
  for (const entry of declarations(source)) {
    if (entry.indent !== 0 || entry.kind !== "proc") continue;
    const name = aliases.get(canonical(entry.name));
    if (!name) continue;
    const tail = code.slice(entry.after);
    const full = /^\s*\(([^()]*)\)\s*(?::\s*(\w+)\s*)?=/.exec(tail);
    if (!full) continue;
    const params = full[1].trim();
    const expected = callbacks[name][0];
    const actual = /^\w+\s*:\s*(\w+)$/.exec(params)?.[1];
    const wanted = expected.split(": ")[1];
    let message;
    let warning = false;
    if (seen.has(name)) message = `Multiple procedures declare the callback ${name}.`;
    else if (full[2] || (wanted ? !actual || canonical(actual) !== wanted : params !== "")) {
      message = `Expected signature: proc ${name}*(${expected})`;
    } else if (!entry.exported) {
      message = `Export ${name} with * so NeoMink can call it.`;
      warning = true;
    }
    seen.add(name);
    if (message) issues.push({...entry, message, warning});
  }
  return issues;
}
function callContext(prefix) {
  // The caller should combine masked code with the raw cursor when suggesting key names.
  const stack = [];
  for (let i = 0; i < prefix.length; i++) {
    const char = prefix[i];
    if ("([{".includes(char)) {
      const name = char === "(" ? /\b(?:mink|neomink|neoferret)\s*\.\s*(\w+)\s*$/.exec(prefix.slice(0,i))?.[1] : undefined;
      stack.push({char, name, parameter: 0});
    } else if (")]}".includes(char)) stack.pop();
    else if (char === "," && stack.length) stack.at(-1).parameter++;
  }
  return stack.reverse().find(frame => frame.name);
}
module.exports = {canonical, codeOnly, declarations, imports, isGameSource, callbackIssues, callContext};
