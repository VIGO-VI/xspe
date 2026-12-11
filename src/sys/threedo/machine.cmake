# SPDX-License-Identifier: GPL-3.0-or-later
# Panasonic 3DO Interactive Multiplayer: a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "3DO Interactive Multiplayer")
set(XSPE_MACHINE_MAKER "Panasonic")
set(XSPE_MACHINE_KIND home)
message(FATAL_ERROR "XSPE_MACHINE=threedo (Panasonic 3DO Interactive Multiplayer) is a skeleton, not buildable yet "
    "(the ISA is in xspe, this CPU's model is not). First missing: An ARMv3 model of `src/isa/a32`. "
    "See src/sys/threedo/README.md.")
