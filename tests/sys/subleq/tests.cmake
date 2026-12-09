# SPDX-License-Identifier: GPL-3.0-or-later
# The SUBLEQ machine (src/sys/subleq), in a build of it (XSPE_MACHINE=subleq): the binary
# runs number files, without a presenter, on the virtual clock alone.
#  - subleq_cat: cat.num (here: "x x; (-1) x; Z x (-1); x (-1); Z Z 0"), its input a
#    file of bytes made at configure time, then without input (it halts at once);
#  - subleq_mul: mul.num, 7 * 50000000 by the product loop ("a Z; Z b; Z Z; one n end;
#    Z Z loop", subleq-assemble's cells), done by the idiom (src/isa/subleq/idiom.lisp):
#    5 * 50000000 - 1 instructions for the loop, 1 for the halt, as the plain run;
#  - subleq_fault: a jump past the memory, an address error with its pc and address;
#  - subleq_hw3, subleq_si: [MZSQ]'s hello world, alone and under Clive Gifford's
#    self-interpreter ("sqrun si hw3": SUBLEQ on SUBLEQ), from XSPE_SUBLEQ_CACHE
#    (tests/sys/subleq/fetch.sh fetches them; not in git, no licence is given). Their
#    output is the string of hw3's last cells, 72 101 108 ... 10: "Hello, World!".
if(XSPE_MACHINE STREQUAL "subleq" AND TARGET ${XSPE_PREFIX})
    set(sq_kit $<TARGET_FILE:${XSPE_PREFIX}> --no-gpu --deterministic --log 1)
    set(sq_t ${CMAKE_CURRENT_LIST_DIR})
    file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/subleq_in.txt "abc\nxyz")
    add_test(NAME subleq_cat COMMAND ${sq_kit} --input ${CMAKE_CURRENT_BINARY_DIR}/subleq_in.txt ${sq_t}/cat.num)
    set_tests_properties(subleq_cat PROPERTIES
        PASS_REGULAR_EXPRESSION "cells loaded\nabc\nxyzrun: the program ended\nrun: instructions 38\n")
    add_test(NAME subleq_cat_eof COMMAND ${sq_kit} ${sq_t}/cat.num)
    set_tests_properties(subleq_cat_eof PROPERTIES
        PASS_REGULAR_EXPRESSION "cells loaded\nrun: the program ended\nrun: instructions 3\n")
    add_test(NAME subleq_mul COMMAND ${sq_kit} ${sq_t}/mul.num)
    set_tests_properties(subleq_mul PROPERTIES
        PASS_REGULAR_EXPRESSION "run: the program ended\nrun: instructions 250000000\n")
    file(WRITE ${CMAKE_CURRENT_BINARY_DIR}/subleq_bad.num "0 0 3 0 0 99999999\n")
    add_test(NAME subleq_fault COMMAND ${sq_kit} ${CMAKE_CURRENT_BINARY_DIR}/subleq_bad.num)
    set_tests_properties(subleq_fault PROPERTIES
        PASS_REGULAR_EXPRESSION "address error at pc 99999999: address 99999999 is outside")

    set(XSPE_SUBLEQ_CACHE "$ENV{HOME}/.cache/subleq" CACHE PATH
        "the folder of [MZSQ]'s programs (tests/sys/subleq/fetch.sh), for subleq_hw3 and subleq_si")
    if(EXISTS ${XSPE_SUBLEQ_CACHE}/mz_hw3 AND EXISTS ${XSPE_SUBLEQ_CACHE}/mz_si)
        add_test(NAME subleq_hw3 COMMAND ${sq_kit} ${XSPE_SUBLEQ_CACHE}/mz_hw3)
        add_test(NAME subleq_si COMMAND ${sq_kit} ${XSPE_SUBLEQ_CACHE}/mz_si -- ${XSPE_SUBLEQ_CACHE}/mz_hw3)
        add_test(NAME subleq_si_plain COMMAND ${sq_kit} --no-idioms ${XSPE_SUBLEQ_CACHE}/mz_si -- ${XSPE_SUBLEQ_CACHE}/mz_hw3)
        set_tests_properties(subleq_hw3 subleq_si subleq_si_plain PROPERTIES
            PASS_REGULAR_EXPRESSION "cells loaded\nHello, World!\nrun: the program ended\n")
    endif()
endif()
