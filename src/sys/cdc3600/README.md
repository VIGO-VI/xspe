<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cdc3600: CDC 3600 (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cdc3600` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the ISA is in xspe, this CPU's model is not.

## The hardware

- CPU: the 3600, a 48-bit successor of the 1604 with more instructions (byte, field and storage-protect forms) *(to check: [C3600RM] has no text layer)*
- Memory: up to 262144 words in modules of 32768, bank registers
- I/O: the 3600 data channels and the 3000 series peripherals

## What xspe has for it

- `src/isa/cdc48` (the 1604 model; the 3600 is a model to come on it)

## What is missing, in order

1. A text of [C3600RM] (60021300 K): read the instruction list, then a `cdc3600` model in src/isa/cdc48
2. The bank registers and the storage protect
3. The data channels and the SCOPE monitor's load

## Quirks to keep in mind

- The 3600 runs most 1604 programs; its own instructions take codes the 1604 left as faults *(to check)*

## Inputs

- SCOPE or DRUM SCOPE tapes (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
