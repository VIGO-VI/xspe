# SPDX-License-Identifier: GPL-3.0-or-later
# The cDSP machine (src/sys/cdsp), in a build of it (XSPE_MACHINE=cdsp): the binary runs an
# ELF32 program from reset, without a presenter.
#  - cdsp_hello: hello.s (built here by LLVM's llvm-mc and ld.lld at the cDSP's region of
#    the device tree, 0x88900000): SYS_WRITE0, SYS_WRITE and Hexagon's EXCEPTION call. Its
#    standard output must be hello.out, byte for byte, and its exit status 3: what QEMU
#    11.2.0-rc1's qcs6490-cdsp gives for the same ELF ([QEMUHEX-RUN]).
#  - cdsp_hvx: hvx.s, which hvxgen.py makes from gen/hvx.lisp: every HVX instruction of v68 the
#    description does not refuse (hvxskip.txt lists those it does), each case's outputs hashed and
#    printed, then loads and stores in packets with .cur, .tmp and .new. hvx.out is what QEMU
#    11.2.0-rc1's qcs6490-cdsp prints for it ([QEMUHEX-RUN]); a change of hvx.lisp, hvxskip.txt
#    or hvxgen.py needs hvx.out made again by that QEMU (src/sys/cdsp/README.md).
#  - cdsp_threads: threads.s, six threads: start, wait and resume, memw_locked on a shared
#    counter, stop; threads.out and the status 5 (thread 0's R2 when all have stopped) are QEMU's.
#  - cdsp_irq: irq.s, the L2VIC and the QTimer (src/sys/adsp/dev.lisp): soft interrupts through
#    the L2VIC and the fast L2VIC, groups 0 and 2, a level interrupt's soft write ignored, the
#    QTimer's constants, timer frame 0 waking a wait; each handler logs VID, VID1, ELR, the cause
#    and the L2VIC's bitmaps, ciad ends it. irq.out and the status 7 are QEMU's.
#  - cdsp_qf: qf.s, which qfgen.py makes: the qfloat instructions of V68-V73 (src/isa/hexagon/qfloat.lisp)
#    on every pair of their types' edge values and random pairs, each case's output vector printed;
#    the pairs QEMU aborts on (qfabort.lisp) left out. qf.out is QEMU's (qfgen.py ref makes both).
#  - cdsp_sg: sg.s, which sggen.py makes: the gathers and scatters on the VTCM (src/isa/hexagon/vtcm.lisp),
#    each case's VTCM, gathered buffer and offsets hashed. sg.out is QEMU's.
#  - cdsp_prio: prio.s, SCHEDCFG.EN: three waiting threads of different priorities (STID.PRIO), three
#    interrupts by swi, each taken by the waiting thread of the lowest priority (src/isa/hexagon/sys.lisp,
#    QEMU's hex_interrupts.c is_lowest_prio). prio.out and the status 9 are QEMU's.
#  - cdsp_fplib: fplib.s, which fplibgen.py makes: the floating-point library instructions
#    (sfrecipa, sfinvsqrta, sffixupn/d/r, sffma and sffms :lib, sffma :scale, dfmpyfix, dfmpyhh)
#    on a table of special and ordinary values, each result and USR's flags printed. fplib.out is
#    QEMU's; a change of fplibgen.py needs it made again.
#    Without llvm-mc and ld.lld (any version, or the suffixed 23) the test is not made.
if(XSPE_MACHINE STREQUAL "cdsp" AND TARGET ${XSPE_PREFIX})
    find_program(XSPE_LLVM_MC NAMES llvm-mc llvm-mc23)
    find_program(XSPE_LD_LLD NAMES ld.lld ld.lld23)
    if(XSPE_LLVM_MC AND XSPE_LD_LLD)
        set(cdsp_d ${CMAKE_CURRENT_BINARY_DIR}/cdsp)
        file(MAKE_DIRECTORY ${cdsp_d})
        add_custom_command(OUTPUT ${cdsp_d}/hello.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${cdsp_d}/hello.o ${CMAKE_CURRENT_LIST_DIR}/hello.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/hello.o -o ${cdsp_d}/hello.elf
            DEPENDS ${CMAKE_CURRENT_LIST_DIR}/hello.s)
        # hvx.s: generated from gen/hvx.lisp (hvxgen.py), every HVX instruction of v68 not refused
        find_package(Python3 COMPONENTS Interpreter)
        if(Python3_FOUND)
            add_custom_command(OUTPUT ${cdsp_d}/hvx.elf
                COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_LIST_DIR}/hvxgen.py
                    ${PROJECT_SOURCE_DIR}/src/isa/hexagon/gen/hvx.lisp 68 ${CMAKE_CURRENT_LIST_DIR}/hvxskip.txt
                    > ${cdsp_d}/hvx.s
                COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -mhvx -mattr=+hvx-ieee-fp -filetype=obj
                    -o ${cdsp_d}/hvx.o ${cdsp_d}/hvx.s
                COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/hvx.o -o ${cdsp_d}/hvx.elf
                DEPENDS ${CMAKE_CURRENT_LIST_DIR}/hvxgen.py ${CMAKE_CURRENT_LIST_DIR}/hvxskip.txt
                    ${PROJECT_SOURCE_DIR}/src/isa/hexagon/gen/hvx.lisp)
            set(cdsp_hvx_elf ${cdsp_d}/hvx.elf)
            add_custom_command(OUTPUT ${cdsp_d}/fplib.elf
                COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_LIST_DIR}/fplibgen.py > ${cdsp_d}/fplib.s
                COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                    -o ${cdsp_d}/fplib.o ${cdsp_d}/fplib.s
                COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/fplib.o -o ${cdsp_d}/fplib.elf
                DEPENDS ${CMAKE_CURRENT_LIST_DIR}/fplibgen.py)
            set(cdsp_fplib_elf ${cdsp_d}/fplib.elf)
            add_custom_command(OUTPUT ${cdsp_d}/qf.elf
                COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_LIST_DIR}/qfgen.py gen ${CMAKE_CURRENT_LIST_DIR}/qfabort.lisp
                    > ${cdsp_d}/qf.s
                COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -mhvx -filetype=obj
                    -o ${cdsp_d}/qf.o ${cdsp_d}/qf.s
                COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/qf.o -o ${cdsp_d}/qf.elf
                DEPENDS ${CMAKE_CURRENT_LIST_DIR}/qfgen.py ${CMAKE_CURRENT_LIST_DIR}/qfabort.lisp)
            add_custom_command(OUTPUT ${cdsp_d}/sg.elf
                COMMAND ${Python3_EXECUTABLE} ${CMAKE_CURRENT_LIST_DIR}/sggen.py > ${cdsp_d}/sg.s
                COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -mhvx -filetype=obj
                    -o ${cdsp_d}/sg.o ${cdsp_d}/sg.s
                COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/sg.o -o ${cdsp_d}/sg.elf
                DEPENDS ${CMAKE_CURRENT_LIST_DIR}/sggen.py)
            set(cdsp_qf_elf ${cdsp_d}/qf.elf ${cdsp_d}/sg.elf)
            add_test(NAME cdsp_qf COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
                -DIMAGE=${cdsp_d}/qf.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/qf.out -DSTATUS=0
                -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
            add_test(NAME cdsp_sg COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
                -DIMAGE=${cdsp_d}/sg.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/sg.out -DSTATUS=0
                -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
            add_test(NAME cdsp_fplib COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
                -DIMAGE=${cdsp_d}/fplib.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/fplib.out -DSTATUS=0
                -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
            add_test(NAME cdsp_hvx COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
                -DIMAGE=${cdsp_d}/hvx.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/hvx.out -DSTATUS=0
                -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
        endif()
        add_custom_command(OUTPUT ${cdsp_d}/threads.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${cdsp_d}/threads.o ${CMAKE_CURRENT_LIST_DIR}/threads.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/threads.o -o ${cdsp_d}/threads.elf
            DEPENDS ${CMAKE_CURRENT_LIST_DIR}/threads.s)
        add_test(NAME cdsp_threads COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
            -DIMAGE=${cdsp_d}/threads.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/threads.out -DSTATUS=5
            -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
        add_custom_command(OUTPUT ${cdsp_d}/irq.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${cdsp_d}/irq.o ${CMAKE_CURRENT_LIST_DIR}/irq.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/irq.o -o ${cdsp_d}/irq.elf
            DEPENDS ${CMAKE_CURRENT_LIST_DIR}/irq.s)
        add_test(NAME cdsp_irq COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
            -DIMAGE=${cdsp_d}/irq.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/irq.out -DSTATUS=7
            -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
        add_custom_command(OUTPUT ${cdsp_d}/prio.elf
            COMMAND ${XSPE_LLVM_MC} -triple=hexagon -mcpu=hexagonv68 -filetype=obj
                -o ${cdsp_d}/prio.o ${CMAKE_CURRENT_LIST_DIR}/prio.s
            COMMAND ${XSPE_LD_LLD} -m hexagonelf -N -Ttext=0x88900000 ${cdsp_d}/prio.o -o ${cdsp_d}/prio.elf
            DEPENDS ${CMAKE_CURRENT_LIST_DIR}/prio.s)
        add_test(NAME cdsp_prio COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
            -DIMAGE=${cdsp_d}/prio.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/prio.out -DSTATUS=9
            -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
        add_custom_target(cdsp_progs ALL DEPENDS ${cdsp_d}/hello.elf ${cdsp_d}/threads.elf ${cdsp_d}/irq.elf ${cdsp_d}/prio.elf
            ${cdsp_hvx_elf} ${cdsp_fplib_elf} ${cdsp_qf_elf})
        add_test(NAME cdsp_hello COMMAND ${CMAKE_COMMAND} -DKIT=$<TARGET_FILE:${XSPE_PREFIX}>
            -DIMAGE=${cdsp_d}/hello.elf -DEXPECT=${CMAKE_CURRENT_LIST_DIR}/hello.out -DSTATUS=3
            -P ${CMAKE_CURRENT_LIST_DIR}/outcmp.cmake)
    endif()
endif()
