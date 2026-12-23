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
