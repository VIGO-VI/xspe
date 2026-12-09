# SPDX-License-Identifier: GPL-3.0-or-later
# The Cyber 18 machine (src/sys/cy18), in a build of it (XSPE_MACHINE=cy18): the binary runs
# core images, without a presenter, on the virtual clock alone.
#  - cy18_hello: hello.hex, the enhanced set's LCA (characters by R1), AR1 and the
#    teletypewriter's output, to its SLS;
#  - cy18_echo: echo.hex, the basic set's INP and OUT, its keys a file made at configure
#    time; the Reject with no key left ends it;
#  - cy18_dump: --dump says the words, the registers at the end.
if(XSPE_MACHINE STREQUAL "cy18" AND TARGET ${XSPE_PREFIX})
    set(c18_kit $<TARGET_FILE:${XSPE_PREFIX}> --no-gpu --deterministic --log 1)
    set(c18_t ${CMAKE_CURRENT_LIST_DIR})
    add_test(NAME cy18_hello COMMAND ${c18_kit} ${c18_t}/hello.hex)
    set_tests_properties(cy18_hello PROPERTIES
        PASS_REGULAR_EXPRESSION "22 words loaded\nHELLO, CYBER 18!\nrun: the program ended\nrun: instructions 89\n")
    file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/cy18_keys.txt "abc\n")
    add_test(NAME cy18_echo COMMAND ${c18_kit} --input ${CMAKE_CURRENT_BINARY_DIR}/cy18_keys.txt ${c18_t}/echo.hex)
    set_tests_properties(cy18_echo PROPERTIES
        PASS_REGULAR_EXPRESSION "words loaded\nabc\nrun: the program ended\n")
    add_test(NAME cy18_dump COMMAND ${c18_kit} --dump 13 ${c18_t}/hello.hex)
    set_tests_properties(cy18_dump PROPERTIES
        PASS_REGULAR_EXPRESSION "P 000D A 0000 Q 0090 M 0000 R1 0011 .*words 4845 4C4C 4F2C")
endif()
