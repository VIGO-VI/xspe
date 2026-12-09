# SPDX-License-Identifier: GPL-3.0-or-later
# CDC Cyber 200 model 205: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
message(FATAL_ERROR "XSPE_MACHINE=cy205 (CDC Cyber 200 model 205) is a skeleton, not buildable yet "
    "(the ISA is not in xspe). First missing: The scalar ISA from [C205HR] (60256020 C), then the vector and string instructions with their sparse and control vectors, as a family `src/isa/cy200` (guest and host). "
    "See src/sys/cy205/README.md.")
