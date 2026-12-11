# SPDX-License-Identifier: GPL-3.0-or-later
# SNK Neo Geo (MVS / AES): a skeleton (README.md), future planning work. Nothing of the machine
# is written yet, so a build of it stops here and names what is missing first. Replace
# this file with the machine's own when its first area exists (src/sys/ps5/machine.cmake
# is a small one to follow). tests/sys/skeleton.cmake checks that it stops.
# its programs follow no calling convention (hand-written assembly): src/core/abi.lisp's none, no facts
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "SNK Neo Geo")
set(XSPE_MACHINE_MAKER "SNK")
set(XSPE_MACHINE_KIND arcade)
set(XSPE_MACHINE_ABI none)
message(FATAL_ERROR "XSPE_MACHINE=neogeo (SNK Neo Geo (MVS / AES)) is a skeleton, not buildable yet "
    "(the CPU's ISA is not in xspe). First missing: The Z80 (a new ISA area; the Game Boy's GBSM83 is a cousin, `src/sys/gb`). "
    "See src/sys/neogeo/README.md.")
