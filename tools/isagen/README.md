# isagen

The generators of the committed gen files, in Lisp. Each generator is one file here: it reads a specification,
a manual or a project's tables, and writes one file of `src/` on its standard output. `ctil --eval` runs it as
full Common Lisp. ECL loads the same files as the oracle, and both must write the same bytes.

The gen files stay in git. A build reads them and never runs isagen. Only `-DXSPE_REGEN=ON` gets the inputs
(`cmake/deps.cmake`, pinned in `cpmfile.json`) and makes the targets and tests below.

| File | What it is |
| --- | --- |
| `core/package.lisp`, `core/text.lisp` | The package, the settings, files, lines, tokens, C's integers, the output |
| `isagen.cmake` | `xspe_isagen(NAME SOURCE file OUT committed-file [TARGET group] SETTINGS name=value... [PDFTEXT name=manual.pdf...])`: the target `NAME-regen`, a group target of one generator's files, and the test `NAME_regen` (`NAME_regen_ecl` with the ECL oracle). A `PDFTEXT` is a manual as `pdftotext -layout` gives it |
| `run.cmake` | One run: the manuals' texts, ctil or ECL, then the compare with the committed file |
| `sources.cmake` | Each generator, its settings and the file it writes |
| `core/scan.lisp` | A cursor over a text: spaces, an expected character, a key, C's integers in place |
| `rv64.lisp` | riscv-opcodes to `src/isa/rv64/gen/opcodes.lisp` |
| `vfpu.lisp` | PPSSPP's VFPU coefficients to `src/isa/mips/gen/vfputab.lisp` |

## A generator

A generator reads its settings with `(need-setting "name")` (`--set name=value` on ctil's command line). It
writes with `emit` and `emit-line`, and it refuses an input that it does not understand with `die`. The output
depends only on the input, so that a rerun gives identical bytes.

## Moving a generator here

Port one generator at a time, from `tools/<x>gen`. Its file here must write the committed gen file byte for byte,
from the same pinned input. Only the header line that names the generator changes. The same commit deletes the
old tool. Put a parser that two generators need (XML, JSON, CSV, PDF text, C headers, Sail) in `core/`.
