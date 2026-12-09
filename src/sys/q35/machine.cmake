# SPDX-License-Identifier: GPL-3.0-or-later
# A generic PC as QEMU's q35 machine type models it (README.md): the Q35 MCH and ICH9, one IA-32 CPU (src/isa/i386
# as a guest with its system level: real-address and protected mode, paging, interrupts; interpreted), the
# firmware the user gives (SeaBIOS). A full system: lle only. Long mode is not described yet: the CPU is IA-32.
set(XSPE_GUESTS i386)
# the CPU's accesses go through the machine's map (cpu.lisp: paging, then RAM, the BIOS, MMIO) and the system level
set(XSPE_I386_BUS ON)
set(XSPE_I386_SYSTEM ON)
# the CPU model: the P6 family with MMX, FXSR and SSE (src/isa/i386/model/i686.lisp), unless the user's
# -DXSPE_I386_MODELS or -DXSPE_I386_FEATURES says otherwise
if(NOT DEFINED CACHE{XSPE_I386_MODELS})
    set(XSPE_I386_MODELS i686 CACHE STRING
        "i386 CPU models: src/isa/i386/model/<model>.lisp, a list, in load order (the first keeps the names)")
endif()
if(NOT DEFINED CACHE{XSPE_I386_FEATURES})
    set(XSPE_I386_FEATURES mmx fxsr sse CACHE STRING "IA-32 optional features of the model (a list: mmx, sep, fxsr, sse)")
endif()
set(XSPE_MACHINE_MODES lle)
# the firmware runs with no IMAGE (main.lisp's MACHINE-IMAGE-OPTIONAL-P); a run with one needs --bios too
# (tests/run/kitopts.cmake)
set(XSPE_MACHINE_IMAGE_OPTIONAL ON)
set(XSPE_MACHINE_IMAGE_ARGS --bios no-such-bios.bin)
set(XSPE_MACHINE_CPU i686)
# the devices of src/dev the board's glue uses (src/sys/q35/files.cmake)
set(XSPE_MACHINE_DEVICE_AREAS dev/dev dev/pci dev/i8259 dev/i8254 dev/rtc dev/uart dev/fwcfg dev/ioapic dev/lapic
    dev/hpet dev/acpipm dev/blk dev/ata dev/ahci dev/vga dev/ps2 dev/isa dev/opl dev/sb16 dev/gus)
set(XSPE_MACHINE_MAIN ${CMAKE_CURRENT_LIST_DIR}/show.lisp ${CMAKE_CURRENT_LIST_DIR}/main.lisp)
