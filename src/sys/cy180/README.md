<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cy180: CDC Cyber 180 (the 800 series in virtual state) (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cy180` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the ISA is not in xspe.

## The hardware

- CPU: 64-bit virtual state: 16 X and 16 A registers, segmented virtual addresses (PVA: ring, segment, byte), the exchange and the trap mechanisms, two-byte and four-byte instructions *(to check against [C180VS])*
- The 170 state on the same CPU (src/isa/cdc60, model `cyber865`)
- PPs of the 800 series and the maintenance channel

## What xspe has for it

- `src/isa/cdc60` and `src/isa/cdc12` for its 170 state, `src/sys/cyber` for the PPs and the console

## What is missing, in order

1. The virtual state ISA from [C180VS] (60458890 G, volume 2): its own family `src/isa/cy180`, guest and host
2. The page table and the segment descriptors, the rings
3. NOS/VE from a disk set (local only)

## Quirks to keep in mind

- One CPU runs both states: an exchange can switch it, so the machine holds the two ISAs' state in one

## Inputs

- NOS/VE and NOS dual-state disk sets (local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
