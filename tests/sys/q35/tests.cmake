# SPDX-License-Identifier: GPL-3.0-or-later
# The Q35 machine's tests (src/sys/q35). The firmware is the user's, never in git: XSPE_Q35_BIOS names
# SeaBIOS's bios-256k.bin (QEMU installs one in share/qemu) and registers q35_seabios_post.
xspe_test_input(XSPE_Q35_BIOS FILEPATH "SeaBIOS's bios-256k.bin, as QEMU 11.1.2 installs it ([SEABIOS], docs/refs.md)"
    q35_seabios_post q35_long64)
if(NOT XSPE_MACHINE STREQUAL "q35" OR NOT TARGET ${XSPE_PREFIX})
    return()
endif()
# - q35_seabios_post: SeaBIOS with no disc, 900 frames (15 s of the machine's time) headless: its debugcon
#   lines (post.cmake) from the banner through fw_cfg, PCI, SMM, the PM timer, the VGA BIOS and the PS/2
#   keyboard to "No bootable device"
if(XSPE_Q35_BIOS_GIVEN)
    add_test(NAME q35_seabios_post
        COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}> -DBIOS=${XSPE_Q35_BIOS}
            -P ${CMAKE_CURRENT_LIST_DIR}/post.cmake)
    set_tests_properties(q35_seabios_post PROPERTIES TIMEOUT 300)
endif()
# - q35_long64: a boot sector of the test's own (long64.asm, assembled with nasm when the build finds it)
#   enters 64-bit mode and takes five ticks of the HPET's timer 0 through a 64-bit IDT
find_program(XSPE_NASM nasm)
if(XSPE_Q35_BIOS_GIVEN AND XSPE_NASM)
    add_test(NAME q35_long64
        COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}> -DBIOS=${XSPE_Q35_BIOS} -DNASM=${XSPE_NASM}
            -DSRC=${CMAKE_CURRENT_LIST_DIR}/long64.asm -DOUT=${CMAKE_CURRENT_BINARY_DIR}/q35_long64
            -P ${CMAKE_CURRENT_LIST_DIR}/long64.cmake)
    set_tests_properties(q35_long64 PROPERTIES TIMEOUT 300)
elseif(XSPE_Q35_BIOS_GIVEN)
    message(STATUS "q35_long64 not registered: no nasm to assemble tests/sys/q35/long64.asm")
endif()
