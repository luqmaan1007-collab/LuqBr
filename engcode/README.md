# ENGCODE

ENGCODE is an English-first, compiled programming language. Programs use readable instructions rather than symbolic expressions or variable declarations. The compiler parses `.eng` source, generates C as a native-code backend, then invokes a system C compiler to produce a standalone executable. The generated executable does not need the ENGCODE compiler or a language interpreter at runtime.

## Build the compiler

Requires Go 1.23+ and a C compiler (`cc`, GCC, or Clang).

```sh
cd engcode
go build -o bin/engcode ./cmd/engcode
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

The web target turns an ENGCODE `.eng` project into a Vite web app containing HTML, JavaScript, and the ENGCODE browser runtime. It includes a small 2D rectangle renderer and animated 3D cube primitive. React can be enabled with `use React`.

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

The current graphics runtime is an early browser implementation: 2D rectangles, simple animated CSS 3D cubes, and keyboard movement. It is not yet a full game engine, WebGL scene system, physics engine, asset pipeline, or native mobile renderer. Native `engcode build` remains a separate C-backed target.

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
