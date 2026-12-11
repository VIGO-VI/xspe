# SPDX-License-Identifier: GPL-3.0-or-later
# CDC 1604 (1604-A, 1604-C): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "CDC 1604")
set(XSPE_MACHINE_MAKER "Control Data")
set(XSPE_MACHINE_KIND computer)
message(FATAL_ERROR "XSPE_MACHINE=cdc1604 (CDC 1604 (1604-A, 1604-C)) is a skeleton, not buildable yet "
    "(the CPU is in xspe). First missing: The buffer channels and the interrupt on their ends, the console typewriter and paper tape reader. "
    "See src/sys/cdc1604/README.md.")
