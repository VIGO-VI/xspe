# SPDX-License-Identifier: GPL-3.0-or-later
# Commodore Amiga (500, OCS): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "Commodore Amiga")
set(XSPE_MACHINE_MAKER "Commodore")
set(XSPE_MACHINE_KIND computer)
message(FATAL_ERROR "XSPE_MACHINE=amiga (Commodore Amiga (500, OCS)) is a skeleton, not buildable yet "
    "(the CPU is in xspe). First missing: The memory map and the custom chip registers at 0xDFF000. "
    "See src/sys/amiga/README.md.")
