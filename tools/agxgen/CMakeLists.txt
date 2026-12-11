# SPDX-License-Identifier: GPL-3.0-or-later
# agxgen: the Mesa fork's AGX2.xml and cmdbuf.xml ([MESAAGX]) -> src/isa/agx/gen/{isa,cmds}.lisp.
# Built only with -DXSPE_REGEN=ON and XSPE_AGX_MESA_SRC set (a checkout of the fork at XSPE_AGX_MESA_COMMIT).
add_executable(agxgen agxgen.c ${PROJECT_SOURCE_DIR}/tools/xmlr/xmlr.c)
target_include_directories(agxgen PRIVATE ${PROJECT_SOURCE_DIR}/tools/xmlr)
target_compile_options(agxgen PRIVATE -Wall -Wextra)
set(XSPE_AGXGEN_ARGS --mesa ${XSPE_AGX_MESA_SRC} --commit ${XSPE_AGX_MESA_COMMIT} CACHE INTERNAL "agxgen's input")
# rewrite the committed files (then review and commit them)
add_custom_target(agx-regen
    COMMAND agxgen ${XSPE_AGXGEN_ARGS} -o ${PROJECT_SOURCE_DIR}/src/isa/agx/gen
    DEPENDS agxgen
    COMMENT "Regenerating src/isa/agx/gen from the Mesa fork at ${XSPE_AGX_MESA_COMMIT}")
