# SPDX-License-Identifier: GPL-3.0-or-later
# The direct-stack switch (cmake/switch.cmake): on in hle, off in mle and lle, -DXSPE_DIRECT_STACK overriding the
# mode's either way; off, the build model has no stack's RAM
# cmake -DSRC=<source tree> -DOUT=<scratch dir> -P stackswitch.cmake
cmake_minimum_required(VERSION 3.28)
set(proj ${SRC}/tests/core/stackswitch)
set(failed "")
macro(check name args want)
    set(dir ${OUT}/${name})
    file(REMOVE_RECURSE ${dir})
    file(MAKE_DIRECTORY ${dir})
    execute_process(COMMAND ${CMAKE_COMMAND} -S ${proj} -B ${dir} -DXSPE_SRC=${SRC} ${args}
        OUTPUT_VARIABLE out ERROR_VARIABLE err RESULT_VARIABLE rc)
    set(all "${out}${err}")
    string(REGEX REPLACE "[ \t\n]+" " " flat "${all}")
    if(NOT rc EQUAL 0)
        string(APPEND failed "\n  ${name}: configure failed (${rc}): ${all}")
    elseif(NOT flat MATCHES "${want}")
        string(APPEND failed "\n  ${name}: no \"${want}\" in: ${all}")
    endif()
    message(STATUS "${name}: done")
endmacro()

check(hle "" "direct-stack ON, from the hle preset; stack-ram ..#x80000000 . #x200000..")
check(mle "-DXSPE_MODE=mle" "direct-stack OFF, from the mle preset; stack-ram nil")
check(lle "-DXSPE_MODE=lle" "direct-stack OFF, from the lle preset; stack-ram nil")
check(hle-off "-DXSPE_DIRECT_STACK=OFF" "direct-stack OFF, from -DXSPE_DIRECT_STACK; stack-ram nil")
check(lle-on "-DXSPE_MODE=lle;-DXSPE_DIRECT_STACK=ON"
    "direct-stack ON, from -DXSPE_DIRECT_STACK; stack-ram ..#x80000000 . #x200000..")
if(failed)
    message(FATAL_ERROR "the direct-stack switch:${failed}")
endif()
message(STATUS "the direct-stack switch: every case as wanted")
