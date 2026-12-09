---
name: neomink
description: Create, debug, validate, package and migrate NeoMink games and applications using the exact target version's Nim VM, mink API, SDK modules and official examples. Consult for any NeoMink project.
---

# NeoMink project workflow

Canonical repository: https://github.com/CueloRubik/NeoMink
Baseline when this skill was introduced: 0.1.0-alpha.11 (branch alpha-0.1.0-alpha.11). This is not a permanently current version.

1. Resolve version: explicit user version wins; otherwise ask the installed runtime via neomink --version if possible, or enumerate repository release branches and choose the latest appropriate version, stating the assumption. Never silently upgrade a project. Read all evidence at the same ref, preferably a pinned commit.
2. Read README.md, docs/api-reference.md, docs/programming-guide.md and docs/releases/<version>.md at that ref. Some document headings are older than the branch: verify actual SDK declarations and binding registrations and matching examples/tests before relying on a signature. Roadmaps are proposals, not implemented APIs.
3. NeoMink alpha.11 executes Nim 2.2.4 source via an embedded VM; ordinary Nim syntax is used, but native/OS-dependent APIs are not automatically supported. Import mink. Verify additional mink_* modules and every host function, argument type, phase and return value against source and examples.
4. For alpha.11 a root main.nim suffices. Assets live under assets/ and API asset paths are relative to that folder. Optional legacy manifests are supported. Prefer configure for window settings and stable persistence ID. Use exported callbacks configure*, load*, update*(dt: float), draw*, shutdown* and documented input callbacks. Load resources once, update state in update, render in draw; do not call graphics/audio during configure. Keep all generated files, assets and modules in the deliverable.
5. For games, verify movement, collision, transitions, victory/defeat, restart, all level reachability and asset references. For UI verify input focus and persistence. Read an analogous official example before generating large projects. Never invent API names or assume arbitrary Nim standard-library support.
6. Validation: run neomink --version, neomink check <project>, then for trusted generated code run a bounded runtime test. check is structural only, not Nim compilation. Use neomink smoke --trusted <package> only when supported and Bubblewrap works; a dedicated smoke fixture must exit itself. Test actual interactive behavior separately. Never execute unknown projects merely to inspect them. Do not silently downgrade isolation. Record commands, version, output and skipped tests. If no runtime is accessible, label delivery source-reviewed, not runtime-tested.
7. Packaging: use documented pack/verify/export commands for target version. Do not describe planned build commands as shipped. Include instructions and exact version. Preserve previous releases.
8. On errors request a captured log if needed (shell redirection: neomink run --trusted MyProject > neomink-error.log 2>&1). Compare failing line and actual API, fix root cause and repeat validation.

See references/workflow.md for verification and release maintenance. Resolve documents live on every new task; do not treat this skill as a frozen API list.
