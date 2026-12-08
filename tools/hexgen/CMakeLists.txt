# SPDX-License-Identifier: GPL-3.0-or-later
# hexgen: QEMU's target/hexagon tables -> src/isa/hexagon/gen/{insns,hvx,tables}.lisp.
# Built only with -DXSPE_REGEN=ON, where cmake/deps.cmake provides QEMU (XSPE_QEMU_HEXAGON_DIR).
# The tables are included as they are; the semantics text is read by csem.c.
add_executable(hexgen hexgen.c csem.c)
target_include_directories(hexgen PRIVATE ${CMAKE_CURRENT_SOURCE_DIR} ${XSPE_QEMU_HEXAGON_DIR})
target_compile_options(hexgen PRIVATE -Wall -Wextra -Wno-macro-redefined)

file(READ ${PROJECT_SOURCE_DIR}/cpmfile.json xspe_cpm_json)
string(JSON XSPE_QEMU_VERSION GET "${xspe_cpm_json}" qemu version)
set(XSPE_HEXGEN_ARGS -v "commit ${XSPE_QEMU_VERSION}" -q ${XSPE_QEMU_HEXAGON_DIR} CACHE INTERNAL "")

# rewrite the committed files (then review and commit them)
add_custom_target(hexagon-regen
    COMMAND hexgen ${XSPE_HEXGEN_ARGS} -o ${PROJECT_SOURCE_DIR}/src/isa/hexagon/gen
    COMMENT "Regenerating src/isa/hexagon/gen from QEMU ${XSPE_QEMU_VERSION}")
