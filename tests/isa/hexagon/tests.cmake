# SPDX-License-Identifier: GPL-3.0-or-later
# Hexagon (src/isa/hexagon): semantics and packet rules on hand-worked values;
# every encoding against llvm-mc's text (encref.lisp, made by encref.py from
# encgen.lisp's packets; the test itself needs no llvm-mc); small programs
# (qprog/) against qemu-system-hexagon's final registers (qemuref.lisp).
set(hexagon_t ${CMAKE_CURRENT_LIST_DIR})
xspe_eval_test(hexagon_sem ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/sem.lisp)
xspe_eval_test(hexagon_enc ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/encref.lisp ${hexagon_t}/enc.lisp)
xspe_eval_test(hexagon_qemu ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp ${hexagon_t}/qemuref.lisp ${hexagon_t}/qemu.lisp)
# the element pairs QEMU aborts on (tests/sys/cdsp/qfabort.lisp, qfgen.py) are those qfloat.lisp refuses
xspe_eval_test(hexagon_qfabort ${XSPE_CORE} ${XSPE_HEXAGON} ${hexagon_t}/run.lisp
    ${PROJECT_SOURCE_DIR}/tests/sys/cdsp/qfabort.lisp ${hexagon_t}/qfabort.lisp)
# the instructions refused at each arch level of qfloat and the gathers (hex-refusal-count, printed)
foreach(v v68 v73 v79)
    xspe_hexagon_files(hexagon_refusals_${v}_l "${v}")
    xspe_eval_test(hexagon_refusals_${v} ${XSPE_CORE} ${hexagon_refusals_${v}_l} ${hexagon_t}/refusals.lisp)
endforeach()
# which version has which instruction: v5, v66 and v79 (vers.lisp)
xspe_hexagon_files(hexagon_vers_l "v5;v66;v79")
xspe_eval_test(hexagon_vers ${XSPE_CORE} ${hexagon_vers_l} ${hexagon_t}/run.lisp ${hexagon_t}/vers.lisp)
# the regenerated gen/ equals the committed one (tools/hexgen)
if(XSPE_REGEN AND TARGET hexgen)
    add_test(NAME hexagon_regen
        COMMAND ${CMAKE_COMMAND} -DHEXGEN=$<TARGET_FILE:hexgen> "-DARGS=${XSPE_HEXGEN_ARGS}"
            -DREF=${PROJECT_SOURCE_DIR}/src/isa/hexagon/gen -DOUT=${CMAKE_CURRENT_BINARY_DIR}/hexagon_regen
            -P ${hexagon_t}/regen.cmake)
endif()
