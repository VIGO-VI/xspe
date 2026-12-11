# SPDX-License-Identifier: GPL-3.0-or-later
# CDC 3600: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "CDC 3600")
set(XSPE_MACHINE_MAKER "Control Data")
set(XSPE_MACHINE_KIND computer)
message(FATAL_ERROR "XSPE_MACHINE=cdc3600 (CDC 3600) is a skeleton, not buildable yet "
    "(the ISA is in xspe, this CPU's model is not). First missing: A text of [C3600RM] (60021300 K): read the instruction list, then a `cdc3600` model in src/isa/cdc48. "
    "See src/sys/cdc3600/README.md.")
