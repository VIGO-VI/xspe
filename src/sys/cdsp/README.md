<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# Snapdragon cDSP (src/sys/cdsp)

A build with `-DXSPE_MACHINE=cdsp` runs an ELF32 Hexagon program on the
compute DSP of the QCS6490, the SoC of the aDSP machine (src/sys/adsp):

    kit.cdsp.v68.lle [options] IMAGE

It is the aDSP's machine with this machine's facts: src/sys/adsp's
pkg.lisp and main.lisp, and this directory's params.lisp. The image, the
semihosting calls, the run and the refusals are as src/sys/adsp/README.md
says.

## The facts

From QEMU's `qcs6490-cdsp` board ([QEMUHEX]: hw/hexagon/qcs6490_cdsp.c,
machine_cfg_qcs6490_cdsp.h.inc), which models this DSP:

- a V68 (`XSPE_HEXAGON_MODELS`, default v68), six hardware threads;
- the DDR from 0x80000000, CFGBASE 0x09980000, the L2VIC at 0x0a390000,
  the QTimer at 0x0a3a1000;
- a JTLB of 128 entries;
- HVX with vectors of 128 bytes (`hvx_vec_log_length` 7), *unverified*
  beyond QEMU.

From Linux's device tree [DTS-QCS6490]: the cDSP's firmware region at
0x88900000 (where tests/sys/cdsp links hello.s).

QEMU is the reference here: tests/sys/cdsp/hello.out is what QEMU
11.2.0-rc1's `-M qcs6490-cdsp -kernel hello.elf` prints ([QEMUHEX-RUN]),
and `cdsp_hello` asks for the same bytes and exit status.

<!-- modes -->
Modes: `lle` (the only one: no firmware is answered, the image runs on the modelled core).

<!-- options -->
| Option | Default | |
|---|---|---|
| `--regs` | off | at the end: R0-R31, the pc, SSR and ELR, in decimal |

## Not yet

Only thread 0 runs (start() of another is refused); no L2VIC, QTimer or
HVX yet (src/isa/hexagon/README.md, Next).
