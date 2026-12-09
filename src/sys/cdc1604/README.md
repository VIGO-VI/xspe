<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cdc1604: CDC 1604 (1604-A, 1604-C) (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cdc1604` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the CPU is in xspe.

## The hardware

- CPU: the 1604 central processor, 48-bit words, two 24-bit instructions a word, 4.8 us storage cycle (src/isa/cdc48, model `cdc1604`)
- Memory: 32768 words of core
- I/O: six buffered input and six buffered output channels, external function select and sense codes; consoles typewriter, paper tape, 1607 tape units, 160 as a satellite

## What xspe has for it

- `src/isa/cdc48`, model `cdc1604` (guest and host; floating point refused)
- `src/isa/cdc12`, model `cdc160` (the 160 satellite)

## What is missing, in order

1. The floating point instructions (FAD, FSB, FMU, FDV) from [C1604RM]
2. The buffer channels and the interrupt on their ends, the console typewriter and paper tape reader
3. The 1607 tape units and a load from tape (a CO-OP monitor tape, local only)

## Quirks to keep in mind

- The six channels run at the same time as the CPU: their buffers share the storage cycles

## Inputs

- tape images of 1604 programs (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
