# SPDX-License-Identifier: GPL-3.0-or-later
# The devicetree tools (README.md), each a program lowered by ctil from the shared Lisp of src/lib/fdt and a main of
# its own here, with the unix resolute: xdtc (dts and dtb, either way), xfdtdump (a blob's tokens and offsets),
# xfdtget and xfdtput (a blob's values read and written).
if(NOT XSPE_PLATFORM STREQUAL "unix" OR WIN32)
    return()
endif()
set(fdt_gen ${CMAKE_CURRENT_BINARY_DIR})
set(fdt_base ${XSPE_CORE} ${XSPE_LIB} ${PROJECT_SOURCE_DIR}/src/run/package.lisp
    ${PROJECT_SOURCE_DIR}/src/run/hosts.lisp ${XSPE_FDT} ${CMAKE_CURRENT_SOURCE_DIR}/package.lisp
    ${CMAKE_CURRENT_SOURCE_DIR}/cli.lisp)
set(fdt_tool_xdtc dtc)
set(fdt_tool_xfdtdump dump)
set(fdt_tool_xfdtget get)
set(fdt_tool_xfdtput put)
set(XSPE_FDT_TOOLS)
foreach(t xdtc xfdtdump xfdtget xfdtput)
    set(lisp ${fdt_base})
    foreach(f ${fdt_tool_${t}})
        list(APPEND lisp ${CMAKE_CURRENT_SOURCE_DIR}/${f}.lisp)
    endforeach()
    add_custom_command(OUTPUT ${fdt_gen}/${t}.c
        COMMAND $<TARGET_FILE:ctil> --emit ${fdt_gen}/${t}.c ${xspe_ctil_cache_args} --prefix ${XSPE_PREFIX} ${lisp}
        DEPENDS ctil ${lisp} ${PROJECT_SOURCE_DIR}/tools/ctil/lisp/prelude.lisp
        COMMENT "ctil: ${t} to C"
        VERBATIM)
    add_executable(${t} ${fdt_gen}/${t}.c ${xspe_rt}/unix/unix.c ${xspe_rt}/unix/media.c ${xspe_rt}/unix/oss.c)
    target_compile_definitions(${t} PRIVATE CTIL_PREFIX=${XSPE_PREFIX})
    target_include_directories(${t} PRIVATE ${xspe_rt}/common ${xspe_rt}/unix ${XSPE_GEN_DIR})
    target_compile_options(${t} PRIVATE ${XSPE_HOST_C_FLAGS})
    find_package(Threads REQUIRED)
    target_link_libraries(${t} PRIVATE m Threads::Threads xspe_state)
    set_source_files_properties(${fdt_gen}/${t}.c PROPERTIES COMPILE_OPTIONS
        "-Wno-unused-variable;-Wno-unused-label;-Wno-unused-parameter;-Wno-unused-function;-Wno-unused-but-set-variable")
    list(APPEND XSPE_FDT_TOOLS ${t})
endforeach()
set(XSPE_FDT_TOOLS ${XSPE_FDT_TOOLS} PARENT_SCOPE)
