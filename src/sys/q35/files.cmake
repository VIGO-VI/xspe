# SPDX-License-Identifier: GPL-3.0-or-later
# The Q35 machine (README.md), in load order: the sizes and clocks, the physical memory, the attach interface, the
# chipset's functions, the legacy devices, the APICs and the HPET, fw_cfg, the i8042 stub, then the glue files of
# the devices others add (README.md, "The attach interface"), then the board made from every declaration, then the
# CPU's run loop. The devices' models are src/dev's (machine.cmake's XSPE_MACHINE_DEVICE_AREAS); the entry
# (main.lisp) is XSPE_MACHINE_MAIN.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/params.lisp
    ${CMAKE_CURRENT_LIST_DIR}/attach.lisp
    ${CMAKE_CURRENT_LIST_DIR}/mem.lisp
    ${CMAKE_CURRENT_LIST_DIR}/chipset.lisp
    ${CMAKE_CURRENT_LIST_DIR}/legacy.lisp
    ${CMAKE_CURRENT_LIST_DIR}/apic.lisp
    ${CMAKE_CURRENT_LIST_DIR}/fwcfg.lisp
    ${CMAKE_CURRENT_LIST_DIR}/ps2.lisp
    # devices: their glue files here, before board.lisp
    ${CMAKE_CURRENT_LIST_DIR}/board.lisp
    ${CMAKE_CURRENT_LIST_DIR}/cpu.lisp)
