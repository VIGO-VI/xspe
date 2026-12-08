# SPDX-License-Identifier: GPL-3.0-or-later
# ia64gen: binutils' opcodes/ia64-opc-*.c and bfd/cpu-ia64-opc.c -> src/isa/ia64/gen/opcodes.lisp.
# Built only with -DXSPE_REGEN=ON, where cmake/deps.cmake provides binutils.
# The tables are compiled into the generator as they are (bfd.h and operands.c are ours).
add_executable(ia64gen ia64gen.c operands.c ${XSPE_IA64_OPC})
target_include_directories(ia64gen PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${XSPE_BINUTILS_DIR}/include
    ${XSPE_BINUTILS_DIR}/bfd ${XSPE_BINUTILS_DIR}/opcodes)
target_compile_options(ia64gen PRIVATE -Wall -Wextra)
set_source_files_properties(${XSPE_IA64_OPC} operands.c PROPERTIES COMPILE_OPTIONS "-w")

file(READ ${PROJECT_SOURCE_DIR}/cpmfile.json xspe_cpm_json)
string(JSON XSPE_BINUTILS_VERSION GET "${xspe_cpm_json}" binutils version)
set(XSPE_IA64GEN_ARGS -v ${XSPE_BINUTILS_VERSION} CACHE INTERNAL "")

# rewrite the committed file (then review and commit it)
add_custom_target(ia64-regen
    COMMAND ia64gen ${XSPE_IA64GEN_ARGS} -o ${PROJECT_SOURCE_DIR}/src/isa/ia64/gen/opcodes.lisp
    COMMENT "Regenerating src/isa/ia64/gen from binutils ${XSPE_BINUTILS_VERSION}")
