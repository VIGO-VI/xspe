# spec.cmake - the W3C spec vectors of the wasm interpreter, for ctest -P.
#
# -DCTIL the ctil binary, -DLISP the Lisp files (a list), -DSPEC the spec's
# test/core directory, -DWORK a scratch directory, -DGOLDEN the golden file,
# -DRUNNER tests/isa/wasm/spec.lisp, -DSPECGEN tests/isa/wasm/specgen.py,
# -DFILES the wast files to run, -DXSPE_ACCEPT=ON to write the golden.
#
# For each file: wasm-tools converts it (JSON plus binary modules), specgen.py
# turns that into one Lisp source file, and the interpreter runs it. Its output
# is collected under a heading; the golden holds all of it.

find_program(WASM_TOOLS wasm-tools)
find_program(PYTHON3 python3)
if(NOT WASM_TOOLS OR NOT PYTHON3)
    message(STATUS "wasm_spec: wasm-tools or python3 is not on the machine")
    return()
endif()

file(REMOVE_RECURSE ${WORK})
file(MAKE_DIRECTORY ${WORK})
set(out "")
foreach(f ${FILES})
    get_filename_component(name ${f} NAME_WE)
    file(COPY ${f} DESTINATION ${WORK})
    execute_process(COMMAND ${WASM_TOOLS} json-from-wast ${WORK}/${name}.wast -o ${WORK}/${name}.json
        WORKING_DIRECTORY ${WORK} RESULT_VARIABLE r OUTPUT_QUIET ERROR_QUIET)
    if(NOT r EQUAL 0)
        string(APPEND out "${name}: wasm-tools failed\n")
        continue()
    endif()
    execute_process(COMMAND ${PYTHON3} ${SPECGEN} ${WORK}/${name}.json ${WORK}/${name}-data.lisp
        RESULT_VARIABLE r OUTPUT_QUIET ERROR_QUIET)
    if(NOT r EQUAL 0)
        string(APPEND out "${name}: specgen failed\n")
        continue()
    endif()
    execute_process(COMMAND ${CTIL} --eval ${LISP} ${WORK}/${name}-data.lisp ${RUNNER}
        RESULT_VARIABLE r OUTPUT_VARIABLE runout ERROR_VARIABLE runerr TIMEOUT 900)
    string(APPEND out "== ${name} ==\n${runout}")
    if(NOT r EQUAL 0)
        string(APPEND out "exit ${r}\n")
        string(APPEND out "${runerr}")
    endif()
endforeach()

if(XSPE_ACCEPT)
    file(WRITE ${GOLDEN} "${out}")
    message(STATUS "wasm_spec: golden written to ${GOLDEN}")
else()
    file(READ ${GOLDEN} ref)
    if(NOT ref STREQUAL out)
        string(LENGTH "${ref}" rn)
        string(LENGTH "${out}" on)
        message(FATAL_ERROR "wasm_spec: the output differs from ${GOLDEN} (${rn} vs ${on} bytes); configure with -DXSPE_ACCEPT=ON to take it")
    endif()
endif()
