# src/isa/agal: the shader programs of Flash Player's Stage3D

A SWF gives `Program3D.upload` two AGAL programs, one for the vertices and
one for the pixels. This area describes them as an instruction set on the
shading machine (`src/core/shade.lisp`).

Package `ISA.AGAL` (uses `CL` and `CORE`). The facts (the fields of a
token, the operations, the checks and their errors) are from `[RUFFLE]`,
`render/naga-agal/src`, and are cited in the files.

| File | Contents |
|---|---|
| `agal.lisp` | the tokens of 192 bits, the operations, the assembler of the tests |
| `check.lisp` | `agal-check`: the errors of an upload, and the state of each sampler |
| `run.lisp` | `agal-run` for one vertex, `agal-run-quad` for four pixels |

## The contract

* The caller sets the inputs and the constants of the machine, and calls
  only with a program that `agal-check` returned 0 for.
* An attribute (vertex) or a varying (fragment) is the input of its number.
  Output 0 is the position or the colour, output `1 + N` is varying N.
* The caller defines `shade-sample`. `run.lisp` defines
  `shade-derivative`, from the four pixels of a quad.

## Gaps

* A program that writes the depth output is refused (error 3749), as
  `[RUFFLE]` does. AGAL 2 allows it.
* `tld` and the other operations that only the later AGAL versions have are
  an invalid opcode (error 3620).
* The checks of a register number out of range and of a block that does not
  match are not in the program check of `[RUFFLE]`. Which limits Flash
  Player has for each AGAL version is *(unverified)*. The check takes the
  largest.
* There is no pair to a host GPU. The programs run in the interpreter.
