# SPDX-License-Identifier: GPL-3.0-or-later
# Regenerate src/isa/agx/gen (agxgen) into the build tree and require identical files.
# cmake -DAGXGEN=... "-DARGS=..." -DOUT=... -DREF=... -P regen.cmake
file(REMOVE_RECURSE ${OUT})
file(MAKE_DIRECTORY ${OUT})
execute_process(COMMAND ${AGXGEN} ${ARGS} -o ${OUT} RESULT_VARIABLE rc)
if(NOT rc EQUAL 0)
    message(FATAL_ERROR "agxgen failed (${rc})")
endif()
foreach(f isa cmds)
    execute_process(COMMAND ${CMAKE_COMMAND} -E compare_files ${OUT}/${f}.lisp ${REF}/${f}.lisp RESULT_VARIABLE d)
    if(NOT d EQUAL 0)
        message(FATAL_ERROR "src/isa/agx/gen/${f}.lisp is stale: diff ${OUT}/${f}.lisp ${REF}/${f}.lisp")
    endif()
endforeach()
