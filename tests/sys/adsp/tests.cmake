# SPDX-License-Identifier: GPL-3.0-or-later
# The aDSP machine (src/sys/adsp), in a build of it (XSPE_MACHINE=adsp): the binary runs an
# ELF32 program from reset, without a presenter.
#  - adsp_hello: hello.s (built here by LLVM's llvm-mc and ld.lld at the aDSP's firmware
#    address, 0x86100000): EVB, a trap0 vector that returns, then SYS_WRITE0, SYS_WRITE
#    (its r0 0) and Hexagon's EXCEPTION call: the two lines, then the exit status 3.
#  - adsp_irq: the cDSP's irq.s (tests/sys/cdsp), linked where the cDSP's is: the L2VIC and the
#    QTimer at the cDSP's addresses (*unverified* for the aDSP), the same output as QEMU's
#    qcs6490-cdsp (tests/sys/cdsp/irq.out) and the status 7.
#    Without llvm-mc and ld.lld (any version, or the suffixed 23) the test is not made.
if(XSPE_MACHINE STREQUAL "adsp" AND TARGET ${XSPE_PREFIX})
    find_program(XSPE_LLVM_MC NAMES llvm-mc llvm-mc23)
    find_program(XSPE_LD_LLD NAMES ld.lld ld.lld23)
    if(XSPE_LLVM_MC AND XSPE_LD_LLD)
        set(adsp_d ${CMAKE_CURRENT_BINARY_DIR}/adsp)
        file(MAKE_DIRECTORY ${adsp_d})
        add_custom_command(OUTPUT ${adsp_d}/hello.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${adsp_d}/hello.o ${CMAKE_CURRENT_LIST_DIR}/hello.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x86100000 ${adsp_d}/hello.o -o ${adsp_d}/hello.elf
            DEPENDS ${CMAKE_CURRENT_LIST_DIR}/hello.s)
        set(adsp_cdsp ${PROJECT_SOURCE_DIR}/tests/sys/cdsp)
        add_custom_command(OUTPUT ${adsp_d}/irq.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${adsp_d}/irq.o ${adsp_cdsp}/irq.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${adsp_d}/irq.o -o ${adsp_d}/irq.elf
            DEPENDS ${adsp_cdsp}/irq.s)
        add_test(NAME adsp_irq COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
            -DIMAGE=${adsp_d}/irq.elf -DEXPECT=${adsp_cdsp}/irq.out -DSTATUS=7 -P ${adsp_cdsp}/outcmp.cmake)
        add_custom_target(adsp_progs ALL DEPENDS ${adsp_d}/hello.elf ${adsp_d}/irq.elf)
        add_test(NAME adsp_hello COMMAND $<TARGET_FILE:${XSPE_PREFIX}> --no-gpu --deterministic --log 1 --regs
            ${adsp_d}/hello.elf)
        set_tests_properties(adsp_hello PROPERTIES
            PASS_REGULAR_EXPRESSION "hello from the aDSP\nSYS_WRITE: 20 bytes\n.*r2 3\n.*r9 0\n"
            WILL_FAIL OFF)
    endif()
endif()
