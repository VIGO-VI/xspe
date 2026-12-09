<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cy18: CDC Cyber 18 (CDC 1700 line) (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cy18` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the ISA is not in xspe.

## The hardware

- CPU: the 1700's 16-bit one's complement processor, its storage-reference and register instructions, 16 interrupt levels; the Cyber 18 adds a microprogrammed processor *(to check)*
- Memory: up to 65536 words
- I/O: the A/Q channel and direct storage access

## What xspe has for it

- Nothing yet; its one's complement adder is the same arithmetic as src/isel/host-cdc.lisp's axioms

## What is missing, in order

1. A reference manual for the 1700 (not in ~/.cache/cdc yet)
2. A family `src/isa/cdc16`, guest and host, sharing the one's complement forms
3. MSOS from a disk image (local only)

## Quirks to keep in mind

- Decision: a skeleton only for now. The 1700 is a separate 16-bit line, not a member of the 160 to 200 series the work covers

## Inputs

- MSOS disk images (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
