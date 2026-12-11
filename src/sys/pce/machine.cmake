# SPDX-License-Identifier: GPL-3.0-or-later
# NEC TurboGrafx-16 / PC Engine: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# its programs follow no calling convention (hand-written assembly): src/core/abi.lisp's none, no facts
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "PC Engine / TurboGrafx-16")
set(XSPE_MACHINE_MAKER "NEC")
set(XSPE_MACHINE_KIND home)
set(XSPE_MACHINE_ABI none)
message(FATAL_ERROR "XSPE_MACHINE=pce (NEC TurboGrafx-16 / PC Engine) is a skeleton, not buildable yet "
    "(the ISA is in xspe, this CPU's model is not). First missing: A HuC6280 model of `src/isa/m6502`. "
    "See src/sys/pce/README.md.")
