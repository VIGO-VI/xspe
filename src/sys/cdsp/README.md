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

Threads (src/sys/adsp/main.lisp): six, thread 0 from reset and the
others from start(), in turn; `cdsp_threads` (threads.s: start, wait,
resume, memw_locked on a shared counter, stop) prints what QEMU prints and
ends with the same status, thread 0's R2 once every thread has stopped.

QEMU is the reference here: tests/sys/cdsp/hello.out is what QEMU
11.2.0-rc1's `-M qcs6490-cdsp -kernel hello.elf` prints ([QEMUHEX-RUN]),
and `cdsp_hello` asks for the same bytes and exit status.

HVX (src/isa/hexagon/hvx.lisp): `cdsp_hvx` runs hvxgen.py's program, a
case for every HVX instruction of v68 the description does not refuse
(hvxskip.txt lists those it does) and 24 cases of loads and stores in
packets with `.cur`, `.tmp` and `.new`; each case prints a hash of its
outputs. tests/sys/cdsp/hvx.out is QEMU's output for it. After a change
of hvxgen.py, hvxskip.txt or gen/hvx.lisp, make it again:

    python3 tests/sys/cdsp/hvxgen.py src/isa/hexagon/gen/hvx.lisp 68 \
        tests/sys/cdsp/hvxskip.txt > hvx.s
    llvm-mc23 -triple=hexagon -mcpu=hexagonv68 -mhvx -mattr=+hvx-ieee-fp \
        -filetype=obj -o hvx.o hvx.s
    ld.lld23 -m hexagonelf -N -Ttext=0x88900000 hvx.o -o hvx.elf
    qemu-system-hexagon -M qcs6490-cdsp -display none -monitor none \
        -serial none -kernel hvx.elf > tests/sys/cdsp/hvx.out

<!-- modes -->
Modes: `lle` (the only one: no firmware is answered, the image runs on the modelled core).

<!-- options -->
| Option | Default | |
|---|---|---|
| `--regs` | off | at the end: R0-R31, the pc, SSR and ELR, in decimal |

The L2VIC and the QTimer are the aDSP machine's (src/sys/adsp/dev.lisp,
README.md): `cdsp_irq` asks for QEMU's output of irq.s (irq.out, status
7). To make irq.out again (QEMU writes the semihosting output to stderr;
a pipe, not a file):

    qemu-system-hexagon -M qcs6490-cdsp -display none -monitor none \
        -serial none -kernel irq.elf 2>&1 | cat > tests/sys/cdsp/irq.out

## Not yet

HVX's floating point, scatters and gathers are refused
(src/isa/hexagon/README.md, Next).
