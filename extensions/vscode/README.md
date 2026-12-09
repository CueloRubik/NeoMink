# NeoMink for VS Code

Language tools for NeoMink projects written in Nim. The extension uses NeoMink artwork in the Extensions view, language metadata, and the editor's Run Project action.

- Syntax highlighting, API completion and signature help.
- Callback snippets and diagnostics for signatures and exported callbacks.
- Symbols, local definitions, and navigation to project imports.
- Key, modifier, and mouse button completions.
- Run, package, verify, and installation check commands.

Open the folder with `main.nim`. A manifest is optional. The extension detects `import mink` and also recognizes the legacy imports `neomink` and `neoferret`. Run **NeoMink: Set language mode** for a standalone file. Completions and hover help cover textures, audio, file dialogs and input.

To install from this repository:

```sh
./scripts/build-vsix.py ./NeoMink-0.0.17.vsix
code --install-extension ./NeoMink-0.0.17.vsix
```

The extension looks for `mink` in `~/.local/bin` and PATH, then falls back to `neomink` for earlier installations. Set `neomink.executablePath` to use a custom binary. Running project commands requires workspace trust. Project analysis reports recognizable local constructs, and the runtime reports compiler diagnostics.
