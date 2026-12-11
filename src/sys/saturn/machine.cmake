# SPDX-License-Identifier: GPL-3.0-or-later
# Sega Saturn: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "Sega Saturn")
set(XSPE_MACHINE_MAKER "Sega")
set(XSPE_MACHINE_KIND home)
message(FATAL_ERROR "XSPE_MACHINE=saturn (Sega Saturn) is a skeleton, not buildable yet "
    "(the CPU is in xspe). First missing: The memory map of both SH-2s (the cache-through mirrors), the SH7604's on-chip devices (DMA, the division unit, FRT, WDT). "
    "See src/sys/saturn/README.md.")
