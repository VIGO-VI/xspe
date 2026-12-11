# SPDX-License-Identifier: GPL-3.0-or-later
# Commodore 64: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# its programs follow no calling convention (hand-written assembly): src/core/abi.lisp's none, no facts
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "Commodore 64")
set(XSPE_MACHINE_MAKER "Commodore")
set(XSPE_MACHINE_KIND computer)
set(XSPE_MACHINE_ABI none)
message(FATAL_ERROR "XSPE_MACHINE=c64 (Commodore 64) is a skeleton, not buildable yet "
    "(the CPU is in xspe). First missing: The memory map and its banking (the 6510's port, the PLA). "
    "See src/sys/c64/README.md.")
