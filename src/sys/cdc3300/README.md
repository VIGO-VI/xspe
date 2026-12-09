<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cdc3300: CDC 3300 (and the 3100, 3200, 3500 of the 3000 lower series) (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cdc3300` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the ISA is not in xspe.

## The hardware

- CPU: 24-bit words, one instruction a word, character and field instructions, optional floating point; the 3300 adds paging (MASTER) *(to check)*
- Memory: up to 262144 words
- I/O: the 3000 series data channels and peripherals

## What xspe has for it

- `src/isa/cdc48`: its one's complement adders, the f/b/m word and the assembler are written to take a 24-bit model

## What is missing, in order

1. Read [C3200RM] (60043800 H) and [C3300RM] (60157000 K): a 24-bit model of src/isa/cdc48 (`:width 24`, its m and its codes)
2. The data channels, then MASTER or SCOPE from a tape

## Quirks to keep in mind

- The lower 3000 series is not a 1604 cut down: its codes differ; share the adders and the word, not the table

## Inputs

- MASTER and SCOPE tapes (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
