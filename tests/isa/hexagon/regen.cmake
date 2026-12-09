# SPDX-License-Identifier: GPL-3.0-or-later
# Regenerate src/isa/hexagon/gen into the build tree and require identical files.
# cmake -DHEXGEN=... -DARGS=... -DOUT=... -DREF=... -P regen.cmake
file(REMOVE_RECURSE ${OUT})
file(MAKE_DIRECTORY ${OUT})
execute_process(COMMAND ${HEXGEN} ${ARGS} -o ${OUT} RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "hexgen failed (${rc})")
endif()
foreach(f insns.lisp hvx.lisp tables.lisp)
    execute_process(COMMAND ${CMAKE_COMMAND} -E compare_files ${OUT}/${f} ${REF}/${f} RESULT_VARIABLE d)
    if(NOT d EQUAL 0)
        message(FATAL_ERROR "src/isa/hexagon/gen/${f} is stale: diff ${OUT}/${f} ${REF}/${f}")
    endif()
endforeach()
