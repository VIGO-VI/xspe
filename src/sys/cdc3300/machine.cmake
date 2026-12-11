# SPDX-License-Identifier: GPL-3.0-or-later
# CDC 3300 (and the 3100, 3200, 3500 of the 3000 lower series): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "CDC 3300")
set(XSPE_MACHINE_MAKER "Control Data")
set(XSPE_MACHINE_KIND computer)
message(FATAL_ERROR "XSPE_MACHINE=cdc3300 (CDC 3300 (and the 3100, 3200, 3500 of the 3000 lower series)) is a skeleton, not buildable yet "
    "(the ISA is not in xspe). First missing: Read [C3200RM] (60043800 H) and [C3300RM] (60157000 K): a 24-bit model of src/isa/cdc48 (`:width 24`, its m and its codes). "
    "See src/sys/cdc3300/README.md.")
