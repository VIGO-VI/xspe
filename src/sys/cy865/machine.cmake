# SPDX-License-Identifier: GPL-3.0-or-later
# CDC Cyber 170-865 and 875 (170 state): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/cdc6600/machine.cmake
# is the CDC one to follow). tests/sys/skeleton.cmake checks that it stops.
message(FATAL_ERROR "XSPE_MACHINE=cy865 (CDC Cyber 170-865 and 875 (170 state)) is a skeleton, not buildable yet "
    "(the CPU is in xspe). First missing: The 800-series PP: the R register, LRD/SRD, relocated addresses ([C170-800HR] 60469290 H has no text layer). "
    "See src/sys/cy865/README.md.")
