# SPDX-License-Identifier: GPL-3.0-or-later
# CDC Cyber 18 (CDC 1700 line): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
message(FATAL_ERROR "XSPE_MACHINE=cy18 (CDC Cyber 18 (CDC 1700 line)) is a skeleton, not buildable yet "
    "(the ISA is not in xspe). First missing: A reference manual for the 1700 (not in ~/.cache/cdc yet). "
    "See src/sys/cy18/README.md.")
