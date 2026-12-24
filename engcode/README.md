# ENGCODE

ENGCODE is an English-first, compiled programming language. Programs use readable instructions rather than symbolic expressions or variable declarations. The compiler parses `.eng` source, generates C as a native-code backend, then invokes a system C compiler to produce a standalone executable. The generated executable does not need the ENGCODE compiler or a language interpreter at runtime.

## Build the compiler

Requires Go 1.23+ and a C compiler (`cc`, GCC, or Clang).

```sh
cd engcode
go build -o bin/engcode ./cmd/engcode
```

## Run source directly in the ENGCODE runtime

Use `run` to parse and execute `.eng` instructions directly in the ENGCODE runtime. This path does not generate C, JavaScript, or HTML. It is the initial interpreter/runtime path; the separate `build` command remains the C-backed native executable backend for now.

```sh
./bin/engcode run examples/hello.eng
```

## Compile a program

```sh
./bin/engcode check examples/hello.eng
./bin/engcode build examples/hello.eng -o hello
./hello
```

Set `CC=clang` to select Clang, or `CC=gcc` to select GCC.

## Language guide

Each instruction occupies one line. Text must be quoted. Blank lines and lines beginning with `#` are ignored.

| Instruction | Meaning |
|---|---|
| `say "Hello"` | Print text |
| `ask "Your name? "` | Print a prompt and read one line |
| `say the answer` | Print the most recent answer |
| `if the answer is yes` | Run a block when the last answer begins with yes |
| `otherwise` | Alternative branch |
| `finish if` | End a conditional |
| `repeat 3 times` | Repeat a block a fixed number of times |
| `finish repeat` | End a repeat block |

There are intentionally no variable declarations, assignment syntax, or algebraic operators in the core language. The most recent response is an implicit language feature.

## Example

```eng
say "Would you like to continue?"
ask "Answer yes or no: "
if the answer is yes
    say "Great!"
    repeat 3 times
        say "Hello from a compiled program."
    finish repeat
otherwise
    say "Goodbye."
finish if
```

## Compiler contract

- Deterministic parsing with line-numbered diagnostics.
- Bounded repeat counts (0 through 1,000,000).
- Native executable output through a selectable C toolchain.
- No network access, package downloads, or runtime dependency for compiled programs.
- CI builds the compiler, checks examples, compiles both example programs, and runs an integration test.

ENGCODE is an initial language release. Its syntax and compiler are versioned together; future syntax additions will be covered by parser and compiler tests.

## Web, 2D and 3D projects

The web target is a separate browser export: it turns an ENGCODE `.eng` project into a Vite web app containing HTML, JavaScript, and a browser runtime. It is not native execution. It includes a small 2D rectangle renderer and animated 3D cube primitive. React can be enabled with `use React`.

Example source:

```eng
use Web
use Graphics2D
use Graphics3D

window "My first game"
canvas 960 540
background #101820

2d rectangle player 80 120 64 64 #35d7a0
3d cube crystal 120 -20 #ff9a45

on key "ArrowRight" move player 12
```

Build and run it:

```sh
./bin/engcode web build examples/web-game.eng -o my-game
cd my-game
npm install
npm run dev
```

For a React-hosted project, add `use React` to the ENGCODE source. The generated project includes React and React DOM dependencies and mounts the game as a React component. JavaScript and HTML can be extended in the generated Vite project; `use JavaScript` and `use Web` declare the project libraries.

The web runtime now contains ENGCODE-owned renderers: a Canvas 2D renderer for game scenes and a WebGL 1 renderer for 3D cube geometry. The rhythm runner includes gravity, jump buffering, coyote time, velocity integration, obstacle collision checks, and level completion. This is a foundation, not yet a full commercial engine: model loading, skeletal animation, broad-phase physics, joints, rigid-body stacks, and native mobile GPU backends remain future work. Native `engcode build` still targets standalone C executables; the web renderer runs in browsers.

## Build a playable ENGCODE rhythm game

The repository includes **Pulse Runner**, an original side-scrolling rhythm-platformer sample written in ENGCODE. It uses a canvas renderer, keyboard/touch jumping, scrolling obstacles, collision detection, a progress bar, restart flow, and a finish condition.

```eng
use Web
use Game
use Graphics2D

window "Pulse Runner"
canvas 960 540
game rhythm runner
level "Neon Run"
background #101735
speed 370
ground 455
jump 710
finish 3800

spike 520 0
spike 760 0
block 1080 0 64 68
```

- Tap the game or press **Space**, **Up**, or **W** to jump.
- Avoid spikes and blocks.
- Reach the end of the level to win; collisions let you restart.

Compile and run locally:

```sh
go build -o bin/engcode ./cmd/engcode
./bin/engcode web build examples/pulse-runner.eng -o pulse-runner
cd pulse-runner
npm install
npm run dev
```

GitHub Actions performs the same steps on every relevant push: builds the Go compiler, validates the game source, generates the Vite project, runs `npm install`, runs `npm run build`, starts `npm run dev`, and checks that the dev server serves the game page. The job stops the temporary server afterward and uploads the generated project as an artifact.

## Geometry-style game and English vocabulary

The original **Neon Geometry Run** sample is a `.eng` side-scrolling rhythm platformer. It is inspired by the broad one-button obstacle-runner genre, but uses its own name, art, level layout, and implementation.

```eng
use Web
use Game
use Graphics2D

window "Neon Geometry Run"
canvas 960 540
game rhythm runner
level "First Light"
speed 370
gravity 1900
ground 455
jump 710
finish 4200

spike 520 0
block 1080 0 64 68
```

Build and launch it:

```sh
cd engcode
go test ./...
go build -o bin/engcode ./cmd/engcode
./bin/engcode web build examples/geometry-runner.eng -o geometry-runner
cd geometry-runner
npm install
npm run dev
```

The CI workflow runs those same build stages on GitHub's Ubuntu runner: Go tests, `go build`, `.eng` validation, web project generation, `npm install`, `npm run build`, then starts `npm run dev` and checks the served HTML before stopping the server. It uploads the compiler and generated game as an Actions artifact.

### English syntax dictionary

See `language/english-lexicon.txt`. It documents the supported command vocabulary and synonyms. ENGCODE deliberately uses a grammar rather than attempting to scrape every word in an English dictionary: a raw dictionary contains names, inflections, ambiguous words, and words that do not define executable instructions. The compiler must know what each phrase means in a particular instruction pattern. Vocabulary additions therefore need grammar rules and tests.

## Targets and library catalog

Run `./bin/engcode libs` to list the supported/candidate library catalog. Catalog entries are not proof that a binding is implemented; see [LIBRARIES.md](LIBRARIES.md) for backend status and [TARGETS.md](TARGETS.md) for the compiler roadmap.

The existing web compiler is a browser export target. It generates a Vite project and browser-side code; it is not native execution.

GitHub Actions also cross-builds the Go-hosted ENGCODE CLI/runtime for Linux ARM64 and Android ARM64. Those artifacts are **runtime distributions**, not ARM64 machine-code builds of each `.eng` game. The current `engcode build` still uses a C toolchain. A direct ARM64 code generator, native 2D/3D APIs, Android app packaging, and iOS/Xcode integration remain future implementation work. iOS app signing and final packaging require macOS with Xcode.

## ENGCODE-native modules (no npm required)

ENGCODE has a source-module loader for reusable `.eng` files. Use `include "relative/path.eng"` at the top of a program. The loader expands the included ENGCODE source before parsing, so both `engcode run` and `engcode build` consume the original ENGCODE module files. Nested includes are supported and include cycles are rejected.

```eng
include "../stdlib/console/welcome.eng"
say "The application continues after the module."
```

Try it:

```sh
./bin/engcode check examples/module-demo.eng
./bin/engcode run examples/module-demo.eng
./bin/engcode build examples/module-demo.eng -o module-demo
```

The example library at `stdlib/console/welcome.eng` is written entirely in ENGCODE. It is an initial source-module mechanism, not yet a full remote package registry or a function/namespace system. It does not need npm. Web-target JavaScript dependencies remain optional and separate.


## Build THE LAST LIGHT — ENGCODE 3D horror game

The repository includes **THE LAST LIGHT**, a first-person 3D graveyard exploration game authored in `.eng`. Search for three lantern fragments, keep the flashlight nearby, and reach the gate while a ghost wanders through the fog. It supports keyboard/mouse and mobile touch movement.

The source uses ENGCODE scene declarations rather than hand-written JavaScript:

```eng
use Web
use Game
use Graphics3D

window "THE LAST LIGHT"
canvas 1280 720
game first person horror
fog #11151d
speed 4.2
spawn 0 1.7 9
model ghost "https://3d.verdagris.com/assets/character-ghost/model.glb" 1.8 0 -19 2.5
shard -3 1.1 -7
exit 0 0 -39
objective "Find all three lantern fragments, then reach the old gate."
```

Build locally:

```sh
go build -o bin/engcode ./cmd/engcode
./bin/engcode check examples/last-light.eng
./bin/engcode web build examples/last-light.eng -o last-light
cd last-light
npm install
npm run dev
```

The generated browser runtime uses **Three.js** and GLTFLoader to render GLB models. The included ghost and skeleton are from Kenney's Graveyard Kit and are listed as **CC0-1.0** by the model catalogue. Model URLs are loaded from the asset host at runtime, so the first play requires an internet connection. This is a browser 3D export, not a native Android/iOS executable.

Asset credits and licences:
- Kenney Graveyard Kit ghost: [model details and CC0 licence](https://3d.verdagris.com/assets/character-ghost)
- Kenney Graveyard Kit skeleton: [model details and CC0 licence](https://3d.verdagris.com/assets/character-skeleton)
- Three.js: [project and licence](https://github.com/mrdoob/three.js)

GitHub Actions validates the ENGCODE source, builds the Three.js/Vite project, and deploys the playable game to GitHub Pages on pushes to `main`.


## ENGCODE procedures, record types, and package manager

ENGCODE modules now support reusable parameterless procedures and typed record schemas. Procedures are declared with function / finish function and invoked with call. A procedure may call another procedure; recursive expansion and unknown calls are rejected.

~~~eng
function greet
say "Hello from a reusable procedure."
finish function

type Player
field name text
field score number
field online boolean
finish type

call greet
~~~

Record schemas currently support text, number, and boolean fields. The compiler validates schema declarations and duplicate fields. This release defines schemas at compile time; creating and mutating record instances is a later language feature. Procedure calls are expanded by the ENGCODE front end before the native C backend or direct source runtime processes the core statements.

### Use the native package manager

No npm registry is used for ENGCODE packages. Packages are folders containing a package.eng entry file. Initialise a project, vendor a package folder, and import it from source:

~~~sh
cd my-engcode-project
engcode pkg init my-project
engcode pkg add ../engcode/stdlib/greetings
engcode pkg install
engcode pkg list
~~~

Then use the package in a program:

~~~eng
use package "greetings"
call welcome
~~~

The package manager records dependencies in engcode.json and copies package source into .engcode/packages/. The install command verifies that the declared packages are present locally; it does not fetch remote packages. This makes the initial package workflow deterministic and usable offline. A signed remote registry, version resolution, checksums, and package publishing are not implemented yet.

Validate and run:

~~~sh
engcode check main.eng
engcode run main.eng
engcode build main.eng -o my-program
~~~

Try examples/procedures-and-types.eng for the procedure and schema syntax.

## 68,000-word Python command executor

ENGCODE includes a separate, safe Python word executor. A GitHub Actions workflow downloads Princeton WordNet 3.0, selects 68,000 unique English lemmas using a reproducible random seed, assigns each word one text operation, and writes the complete word-by-word catalogue below. Every generated word is executable by the Python runner; the action assigned to it is shown beside it.

This is a **random command vocabulary**, not a claim that every word has its normal dictionary meaning as a programming operation. For example, a generated word assigned `uppercase` converts its following text to uppercase. The executor does not run arbitrary Python, shell commands, or downloaded code.

### Generate the 68,000-word catalogue

```sh
python3 tools/engcode_words.py --generate --count 68000 --seed 1007
```

The generator creates `generated/word_actions.json` and inserts the complete list of 68,000 word/action pairs into this README. It downloads Princeton WordNet 3.0 as its English-word source: [WordNet](https://wordnet.princeton.edu/). Review and follow the source dataset's license before redistributing generated datasets.

### Run a word program

Create `hello.words`:

```text
apple Hello from ENGCODE
banana one two three
```

Run it:

```sh
python3 tools/engcode_words.py hello.words
```

Each line starts with one generated word, followed by its text argument. The word selects its assigned operation. Use `python3 tools/engcode_words.py --list-actions` to see the available operations.

GitHub Actions runs the executor tests, generates exactly 68,000 entries, validates the output, and commits the JSON vocabulary plus this full README catalogue. Run it manually from **Actions → ENGCODE 68K English word executor → Run workflow**.

<!-- ENGCODE_GENERATED_WORDS_START -->
<!-- ENGCODE_GENERATED_WORDS_END -->
