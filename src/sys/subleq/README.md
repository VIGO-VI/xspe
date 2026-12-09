<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# SUBLEQ (src/sys/subleq)

A build with `-DXSPE_MACHINE=subleq` runs SUBLEQ programs on the first model of
`XSPE_SUBLEQ_MODELS` (src/isa/subleq/README.md; sq32 by default):

    kit.subleq.sq32.lle [options] IMAGE [-- FILES...]

- IMAGE and FILES are number files, the form of Mazonka's sqrun ([SQRUN],
  docs/refs.md): decimal numbers, a minus sign allowed, anything else a
  separator. They load one after another from cell 0, so
  `kit si -- hw3` runs hw3 under Clive Gifford's self-interpreter, as
  `sqrun si hw3` does ([MZSQ]).
- Output: the model's I/O convention writes bytes to standard output.
- Input: `--input FILE`, its bytes and then the end of the input (-1). With
  no `--input`, the first read gives the end. Standard input is not a source
  yet: the platform reads files by offset (pread), which a pipe does not take.
- A jump to a negative address halts: exit status 0. An address outside the
  memory stops the run as a fault, with the pc and the address.
- No display: the run is as with `--no-gpu`. `--deterministic` makes the
  pacing line go away (SUBLEQ has no timing; the clock is a nominal 1000
  instructions a microsecond).

<!-- modes -->
Modes: `lle` (the only one: the program runs on the modelled memory, nothing is answered).

<!-- options -->
| Option | Default | |
|---|---|---|
| `--input FILE` | none | the program's input: FILE's bytes, then the end of the input (-1) |
| `--no-idioms` | off | step every instruction: no idiom (src/isa/subleq/idiom.lisp) done in one go |
| `--cells ADDR` | none | at the end: the 64 cells from ADDR, as signed numbers |
| `-- FILES` | none | more programs, loaded after IMAGE |

Tests: tests/sys/subleq/tests.cmake (`ctest -R subleq` in this build).
`tests/sys/subleq/fetch.sh` gets [MZSQ]'s programs to ~/.cache/subleq; they are
not in git (no licence is given).
