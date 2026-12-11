# SPDX-License-Identifier: GPL-3.0-or-later
# CDC Cyber 180 (the 800 series in virtual state): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "CDC Cyber 180")
set(XSPE_MACHINE_MAKER "Control Data")
set(XSPE_MACHINE_KIND computer)
message(FATAL_ERROR "XSPE_MACHINE=cy180 (CDC Cyber 180 (the 800 series in virtual state)) is a skeleton, not buildable yet "
    "(the ISA is not in xspe). First missing: The virtual state ISA from [C180VS] (60458890 G, volume 2): its own family `src/isa/cy180`, guest and host. "
    "See src/sys/cy180/README.md.")
