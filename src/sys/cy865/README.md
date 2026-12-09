<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# src/sys/cy865: CDC Cyber 170-865 and 875 (170 state) (a skeleton)

**Future planning work.** Nothing of this machine is written yet. This README says what the
machine is, what xspe already has for it and where work can start. A build with
`-DXSPE_MACHINE=cy865` stops at configure time (`machine.cmake`) and names what is missing.

The facts below are from general knowledge and the manuals' titles, and are not checked
against a source yet; each becomes a cited entry in `docs/refs.md` when the area that uses it
is written (`CLAUDE.md`). "To check" marks the ones most in doubt.

CPU status: the CPU is in xspe.

## The hardware

- CPU: the 170 state central processor (src/isa/cdc60, model `cyber865`)
- PPs: 10 to 20 of the 800 series, with the R register (LRD, SRD) and 22-bit addresses (src/isa/cdc12, model `pp170` to extend)
- Memory: up to 2 Mi 60-bit words of central memory, unified extended memory, the maintenance channel (17) and the status and control register (16)
- Disks: 885 on 7155 controllers; tapes: 679 on the 7021 controller

## What xspe has for it

- `src/isa/cdc60`, model `cyber865`; `src/isa/cdc12`, model `pp170`
- `src/sys/cyber`: the 6612 console, the 679 tapes, the deadstart panel and the PP loop (the 175 boots NOS 2.8.7's tape to CTI's menu)

## What is missing, in order

1. The 800-series PP: the R register, LRD/SRD, relocated addresses ([C170-800HR] 60469290 H has no text layer)
2. The maintenance channel and the status and control register, which CTI and NOS read on an 865
3. The 885 disks (7155 controller) in src/sys/cyber, then NOS from a DtCyber disk set

## Quirks to keep in mind

- NOS takes the model from the status and control register: a wrong answer gives a 6600-style path

## Inputs

- NOS 2.8.7 deadstart tape and disk set (in ~/.cache/cdc, local only)
- No OS image, deadstart tape, manual or key goes into git; tests take them through
  `xspe_test_input` (`tests/input.cmake`) or are left out (`docs/tests.md`).

## Where to start

- `src/sys/cyber`, `src/sys/cdc6600`: the CDC machines that run (deadstart, PPs, console)
- `src/isa/cdc12`, `src/isa/cdc48`, `src/isa/cdc60`: the CDC ISAs, each a guest and a host
- `docs/isa.md`: how an ISA is described, for a CPU xspe does not have yet
- `docs/machines.md`: every machine and its state
