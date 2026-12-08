# SPDX-License-Identifier: GPL-3.0-or-later
# The Q35 machine's tests (src/sys/q35). The firmware is the user's, never in git: XSPE_Q35_BIOS names
# SeaBIOS's bios-256k.bin (QEMU installs one in share/qemu) and registers q35_seabios_post.
xspe_test_input(XSPE_Q35_BIOS FILEPATH "SeaBIOS's bios-256k.bin, as QEMU 11.1.2 installs it ([SEABIOS], docs/refs.md)"
    q35_seabios_post)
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
