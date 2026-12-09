<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cy205: CDC Cyber 200 model 205 (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cy205` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the ISA is not in xspe.

## The hardware

- CPU: the STAR-100 line's scalar unit (256 64-bit registers, 32-bit and 64-bit instructions) and memory-to-memory vector pipes (one to four), virtual memory by pages *(to check against [C205HR])*
- Memory: 1 to 16 Mi 64-bit words, bit addressed
- I/O: station processors (an 18-bit minicomputer) on channels

## What xspe has for it

- Nothing yet

## What is missing, in order

1. The scalar ISA from [C205HR] (60256020 C), then the vector and string instructions with their sparse and control vectors, as a family `src/isa/cy200` (guest and host)
2. The station processor's link and a VSOS dead start

## Quirks to keep in mind

- Vector instructions run memory to memory with control vectors: a host must keep the order of every element's store

## Inputs

- VSOS tapes (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
