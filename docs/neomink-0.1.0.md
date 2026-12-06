# NeoMink 0.1.0 profile draft

This draft specifies a future constrained language, game profile and Linux distribution format. The current pre-alpha runtime is documented separately in the [API reference](api-reference.md). The initial distribution target is Debian 13 amd64, a graphical session, glibc and SDL 3.2 or later in the SDL 3 series. The [VM feasibility note](vm-feasibility.md) records the embedding experiment.

## Architecture

The native host is written in Nim with a small typed C bridge for SDL3. It owns the CLI, package reader, virtual filesystem, frontend, VM adapter, frame loop, and the window and renderer on the main thread. Guest values and resources cross a typed, bounded local protocol with one outstanding request. The host checks phase, arguments and handles on each call.

The frontend validates the full reachable graph, resolves names, types and phases, and emits a controlled subset of Nim for the pinned 2.2.4 VM. Code generation starts from validated nodes, with injective names, escaped literals and source mapping. The worker retains one interpreter and one guest state per launch. The guest does not emit native machine code. A worker failure invalidates its resources. A different VM adapter must pass the same conformance suite.

## Text and lexical rules

- UTF-8 source has no BOM and a 1 MiB per-module limit. Normalize CRLF to LF and reject bare CR, NUL, and tabs outside strings and comments. EOF completes the final line.
- Indentation grows by two spaces. Significant logical lines end in `NL`. The lexer emits `INDENT` and dedents only to open levels, and emits final dedents before EOF. Blank and comment-only lines are skipped.
- Parentheses and brackets allow implicit continuation. Outside them the longest token wins, with a decimal point requiring digits on both sides. `1..3` is a range.
- `#` starts a line comment. `#[` is excluded. Identifiers are ASCII, case- and underscore-sensitive, at most 63 characters, and may not start with two underscores.
- Strings fit on one physical line and support backslash, quote, newline, carriage-return and tab escapes. Literal characters start at U+0020, excluding DEL, quote and backslash. Decoded UTF-8 strings are limited to 1 MiB.
- Numbers are decimal without suffixes and separators. Signs are operators. Leading zeros are invalid outside an exponent, except for zero itself. Floating literals round to nearest, ties to even, and must be finite.

Reserved words include Nim forms excluded by the profile:

```text
addr and as asm bind block break case cast concept const continue converter
defer discard distinct div do elif else end enum except export false finally
for from func if import in include interface is isnot iterator let macro method
mixin mod nil not notin object of or out proc ptr raise ref return shl shr
static template true try tuple type using var when while xor yield
```

## EBNF

Quoted strings are tokens. Brackets mark optional forms and braces repeat a form zero or more times. `NL`, `INDENT`, `DEDENT`, and `EOF` are synthetic tokens. Static checks restrict valid derivations. A name followed by parentheses resolves to a routine call or a constructor. Constructors use named fields, and routine calls use positional arguments.

```ebnf
module       = { importDecl } , { topDecl } , EOF ;
importDecl   = "import" , modulePath , NL ;
modulePath   = ident , { "/" , ident } ;
topDecl      = global | recordDecl | procDecl ;
global       = binding , NL ;
binding      = bindKind , ident , [ ":" , typeExpr ] , "=" , expr ;
bindKind     = "const" | "let" | "var" ;
recordDecl   = "type" , ident , [ "*" ] , "=" , "object" , NL ,
               INDENT , field , { field } , DEDENT ;
field        = ident , ":" , typeExpr , NL ;
procDecl     = "proc" , ident , [ "*" ] , "(" , [ params ] , ")" ,
               [ ":" , typeExpr ] , "=" , suite ;
params       = param , { "," , param } , [ "," ] ;
param        = ident , ":" , typeExpr ;
typeExpr     = qualified | "array" , "[" , integer , "," , typeExpr , "]" ;
qualified    = ident , [ "." , ident ] ;
suite        = NL , INDENT , stmt , { stmt } , DEDENT ;
stmt         = simple , NL | ifStmt | whileStmt | forStmt ;
simple       = binding | assign | callStmt | discardStmt | returnStmt
             | "break" | "continue" ;
assign       = place , ( "=" | "+=" | "-=" | "*=" | "/=" ) , expr ;
place        = ident , { "." , ident | "[" , expr , "]" } ;
callStmt     = qualified , "(" , [ arguments ] , ")" ;
discardStmt  = "discard" , [ expr ] ;
returnStmt   = "return" , [ expr ] ;
ifStmt       = "if" , expr , ":" , suite ,
               { "elif" , expr , ":" , suite } , [ "else" , ":" , suite ] ;
whileStmt    = "while" , expr , ":" , suite ;
forStmt      = "for" , ident , "in" , expr , ( ".." | "..<" ) , expr , ":" , suite ;
expr         = disjunction ;
disjunction  = conjunction , { "or" , conjunction } ;
conjunction  = compare , { "and" , compare } ;
compare      = sum , [ ( "==" | "!=" | "<" | "<=" | ">" | ">=" ) , sum ] ;
sum          = product , { ( "+" | "-" | "&" ) , product } ;
product      = unary , { ( "*" | "/" | "div" | "mod" ) , unary } ;
unary        = ( "-" | "+" | "not" ) , unary | postfix ;
postfix      = atom , { "." , ident | "[" , expr , "]" } ;
atom         = integer | decimal | string | "true" | "false" | ident
             | callStmt | "(" , expr , ")" | arrayLiteral ;
arguments    = argument , { "," , argument } , [ "," ] ;
argument     = [ ident , ":" ] , expr ;
arrayLiteral = "[" , expr , { "," , expr } , [ "," ] , "]" ;
ident        = letter , { letter | digit | "_" } ;
integer      = "0" | nonzero , { digit } ;
decimal      = integer , ( "." , digit , { digit } , [ exponent ] | exponent ) ;
exponent     = ( "e" | "E" ) , [ "+" | "-" ] , digit , { digit } ;
string       = '"' , { stringChar | escape } , '"' ;
escape       = '\' , ( '\' | '"' | "n" | "r" | "t" ) ;
letter       = "A"…"Z" | "a"…"z" ;
digit        = "0"…"9" ;
nonzero      = "1"…"9" ;
```

## Types and scopes

| Type | Representation |
|---|---|
| `int` | Checked signed 64-bit integer. |
| `float` | Finite IEEE 754 binary64, round to nearest with ties to even. |
| `bool` | `true` and `false`. |
| `string` | Immutable UTF-8, byte equality, no indexing. |
| `array[N, T]` | Fixed value array, literal 1–65,535 length, zero-based indexing. |
| `object` | Nominal record by value. |
| `mink.Texture` | Opaque copyable handle with identity equality. |

No nil, uninitialized values, subtyping, reflection, unions, or implicit conversions. Equality requires matching types, and aggregates compare structurally in order. An aggregate has at most 65,535 scalar leaves. Record fields are unique, constructor arguments cover each field exactly once, and evaluation follows the written argument order. Recursive value types are excluded. Arrays infer their element type from consistent members and evaluate left to right.

Declarations require initializers. `let` is immutable and `var` is mutable. `const` and all global initializers use literal expressions, checked operators, aggregates, field and index access, previously declared constants, and `mink.noTexture`. Procedure calls are excluded from initializers. Assignment, argument passing and returning aggregates copy their value. Mutation requires a `var` root. Parameters and loop variables are immutable.

Modules and blocks have lexical scope. Types, routines, values and imports share a namespace. Overloading and shadowing are excluded. Intrinsics, `main`, `mink`, and callback names in the main module are reserved. All module signatures and types are available when checking bodies. Local bindings become visible after their initializer.

## Evaluation

Precedence descends from access, index and call, to unary operators, multiplication and division, addition and concatenation, comparison, `and`, and `or`. Binary chains associate left and unary operators right. A chain of comparisons requires parentheses. Boolean short-circuiting and operand evaluation are left to right. Out-of-bounds indexing fails. Assignment resolves its target before the RHS and compound assignment reads that resolved target before evaluating the RHS. A failed assignment does not modify the destination.

Arithmetic requires operands of the same numeric type. Operators check range, including unary sign and the special direct literal used for the minimum integer. Float division by signed zero, overflow, infinity and NaN fail. Signed zero and subnormals are supported, and fused multiply-add contraction is excluded. Integer division truncates toward zero, remainder follows the dividend, and division by zero or minimum integer divided by minus one fails. `&` joins strings within the string budget. Ordering is numeric within an identical type. `toFloat` rounds and `toInt` truncates and checks range.

Conditions require bool. A for loop evaluates its bounds once, left to right, increments by one, and terminates without overflow at the maximum integer. Reversed ranges and empty half-open ranges run zero times. Each iteration has a fresh block. Break and continue affect the closest enclosing loop. A procedure call requires exact positional arity. Guest recursion is limited to 128 frames. A value-returning procedure must explicitly return on every path. Loops do not establish that guarantee, and all branches of an if must return with an else for the conditional to qualify. A bare procedure call statement must return void. `discard expr` drops a value and bare `discard` supplies an empty statement.

## Imports

Imports resolve from the project VFS root, using components matching `[a-z][a-z0-9_]*`. `import game/player` loads `game/player.nim` and binds `player`. Use `import mink` to bind the built-in module as `mink`. Reject self-import, `main` imports, cycles, duplicate imports and alias collisions. Traverse dependencies in textual order and initialize each module once in postorder. Reachable modules are limited to 256, including main and excluding the built-in module, with a maximum import depth of 32.

An asterisk exports types and procedures. Private types must not escape in public signatures or exported fields. Imports are not re-exported. Check all reachable procedure bodies, including uncalled routines. Assets, standard Nim packages and environment variables are outside import resolution.

## Lifecycle and profile API

Initialization finishes before opening the window. Optional exported `load`, `keyPressed(key: string)`, `keyReleased(key: string)`, `update(dt: float)`, `draw`, and `shutdown` callbacks maintain shared state. Process keyboard transitions in order, ignore key repeats in this profile, and release held keys in lexical order on focus loss. A first-frame delta of zero is followed by elapsed seconds capped at 0.25. Clear and draw once per frame, aiming for 60 Hz. A quit request finishes its current callback and skips later phases, including presentation. Normal exit calls shutdown once after completed or absent load. Fatal errors skip shutdown. Release textures, renderer, window and SDL in that order.

The baseline exposes `noTexture`, `toFloat`, `toInt`, `len` and `log` in every callback. Before shutdown, it exposes `quit`, `keyDown`, `width`, `height`, `readText`, `textureWidth` and `textureHeight`. Texture loading is available in load and update. Texture release is available in load, update and shutdown. `clear`, `fillRect` and `drawTexture` run in draw. Their runtime signatures are in the [API reference](api-reference.md). Later pre-alpha APIs are outside this historical profile.

Colors are 0–255. Drawing geometry fits within ±1,048,576 with nonnegative extents. Zero extents skip drawing after argument validation. Geometry converts to binary32 at the SDL boundary. Text assets are UTF-8 without BOM or NUL. Texture input is 24- or 32-bit Windows BI_RGB with the fourth byte ignored, dimensions at most 4096 per axis and nearest-neighbor sampling. At most 256 textures and 128 MiB of accounted RGBA pixels may be live. Each load grants a new identity, and freeing a handle revokes all copies. Audio, gamepads, fonts, PNG, IME, pointer input, multiple windows, shaders, 3D, local state, networking and hot reload are outside this profile.

## Package and manifest

`main.nim` is the root entry. The manifest is required for distribution builds and optional for running and packing. Its seven fields are schema key `neomink: "0.1.0"`, `id`, `version`, `title`, `width`, `height` and `maintainer`. Validate UTF-8 JSON without BOM, unknown or duplicate keys. The ID is 2–63 ASCII lowercase letters, digits or hyphens and starts with an alphanumeric character. Versions have three decimal components of up to nine digits, no leading zeros or suffixes. Titles contain 1–120 UTF-8 bytes. Dimensions are integer literals from 1 to 4096. The maintainer has the form `Name <address>`, with a 1–120-byte control-free name, and a 3–254-byte ASCII address containing exactly one at-sign and at least two domain labels. Without a manifest, use NeoMink and 800×450 defaults.

The planned VFS accepts a single-disk ZIP payload with stored or deflated regular files and optional directories. Validate central and local headers, disjoint ranges, data descriptors, checksums, and declared and actual lengths. Exclude ZIP64, encryption, duplicate or conflicting paths, and special-file attributes. Limits are 256 MiB on disk and expanded, 64 MiB per expanded entry, 4096 entries and 32 path segments. Segments are 1–63 ASCII letters, digits, dots, hyphens or underscores, starting with a letter, digit or underscore. Full paths are at most 240 bytes. Reject empty or dot segments, backslashes, absolute paths, file/directory conflicts and ASCII case-fold collisions. Lookups preserve exact case. Directory mode uses the same validation with root-relative descriptors, excludes symlinks and hard links, and skips `.git`. Execution and packing use the validated snapshot.

The serializer uses sorted files, ZIP method 0, the DOS epoch, UNIX mode 0644, and no extra fields, directory records or comments. Write outside the input tree and publish atomically without replacing existing files. The pre-alpha wrapper prefix and earlier extensions are described in the installed reference.

## CLI and Linux artifacts

The proposed `build FILE.mink [--format all|exe|deb] [-o DIRECTORY]` validates the project and creates a new output directory. It ships a matched host template with statically linked SDL3, VM and standard-library inputs. The ELF contains a ZIP followed by a 48-byte footer, with the eight-byte profile marker `NFGAME01`, a little-endian ZIP length and SHA-256. Verify bounds and digest before mounting. An executable opens its own image using `/proc/self/exe`. It supports help, version, and opening without operands. Building for Linux retains glibc, loader and graphical-system dependencies.

The Debian package installs the same mode-0755 ELF in `/usr/bin` and third-party notices in `/usr/share/doc`. Its control data includes Package, Version, Architecture, Maintainer, Depends and Description. Use `dpkg-deb --root-owner-group --build` in private staging. It needs neither maintainer scripts nor network access. Pin toolchain, ownership, modes, staging order and `SOURCE_DATE_EPOCH=315532800` for reproducibility.

## Errors, isolation and conformance

Use exit status 0 for success, 2 for usage, 3 for project data, 4 for frontend or signatures, 5 for runtime and quota failures, and 6 for platform or distribution. A located profile diagnostic uses a virtual path, 1-based line and normalized UTF-8 byte column, plus a message. Escape controls and bound the guest trace to 32 frames.

The worker runs separately with read-only pinned inputs and no guest networking, subprocesses, user file access or guest-loaded libraries. Clean its inherited environment and descriptors before source evaluation. Third-party ZIP and image decoding need bounded validation and process isolation. Interpreter flags are defense in depth. A conforming runtime must apply its isolation before enabling execution or distribution.

Limit each callback and initialization to one million semantic steps, 128 guest frames, 1024 host calls per callback, 256 MiB of worker memory and five seconds of wall time. Count conditions, loop tests, expression and statement evaluation and procedure entry. Cover the compiler and native work with a watchdog and validate IPC quotas separately.

Test lexical productions, typing, operator overflow, evaluation order and import boundaries. Verify process restrictions, worker cancellation, frame order, resource cleanup, malformed packages, atomic CLI output and reproducible artifacts. Verify the embedding bridge against its pinned Nim version and test SDL in software, X11 and Wayland. Publish a runnable 0.1 profile after frontend, isolation and clean-host distribution tests pass. The current app roadmap is maintained in [roadmap.md](roadmap.md).
