# Evidence and maintenance

Alpha.11 source references:
- https://github.com/CueloRubik/NeoMink/blob/alpha-0.1.0-alpha.11/docs/api-reference.md
- https://github.com/CueloRubik/NeoMink/blob/alpha-0.1.0-alpha.11/docs/programming-guide.md
- https://github.com/CueloRubik/NeoMink/tree/alpha-0.1.0-alpha.11/examples
- https://github.com/CueloRubik/NeoMink/blob/alpha-0.1.0-alpha.11/docs/releases/0.1.0-alpha.11.md

Replace the ref and release filename with the selected version. Read SDK implementations, runtime bindings, tests and examples if docs disagree. The alpha.11 API reference heading says alpha.5 and the guide mentions 0.0.40, so headings alone are not reliable.

Minimal alpha.11 project from README:
```nim
import mink
proc draw*() =
  mink.clear(25, 25, 35, 255)
  mink.drawText("Hello, NeoMink!", 20.0, 20.0, 2, 255, 255, 255, 255)
```

Release checklist: carry AGENTS.md and this skill forward, update API and guide with actual SDK changes, add release notes, run runtime regression tests and record results. Keep release refs immutable after publication. The skill resolves current reference files dynamically, so routine API changes need no duplicate skill rewrite. Update skill instructions when lifecycle, tooling or project conventions change.

CLI example for alpha.11:
```sh
neomink --version
neomink check MyProject
neomink run --trusted MyProject
neomink pack MyProject -o MyProject.mink
neomink verify MyProject.mink
```
No claim that these commands have been executed by the author of this skill.
