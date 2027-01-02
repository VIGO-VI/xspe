# SPDX-License-Identifier: GPL-3.0-or-later
# Flash Player (src/sys/flash/README.md): supports both AVM1 (SWF 3..8+)
# and AVM2 (ABC v46.16, SWF 9+). Software rasteriser with shared present:vec2d
# GPU vector offload for fills, strokes, gradients, bitmaps and clip masks.
# the machine's short name, its maker and its kind, for the front ends (docs/machines.md, "The names")
set(XSPE_MACHINE_NAME "Adobe Flash Player")
set(XSPE_MACHINE_MAKER "Adobe")
set(XSPE_MACHINE_KIND program)
set(XSPE_GUESTS avm1 avm2 agal)
set(XSPE_MACHINE_INTERP ON)
set(XSPE_MACHINE_STKREC ON)
set(XSPE_MACHINE_STKREC_FILES ${CMAKE_CURRENT_LIST_DIR}/stkvm.lisp)
# Flat guest heap with no 4 KiB page aliases (no fmem_soft table checks on memory accesses).
set(XSPE_MACHINE_SOFT_ALIAS OFF)
set(XSPE_MACHINE_MODES hle lle)
set(XSPE_MACHINE_AREAS sys/flash/hle)
set(XSPE_MACHINE_HLE_AREAS sys/flash/hle)
set(XSPE_MACHINE_MAIN ${CMAKE_CURRENT_LIST_DIR}/main.lisp)
