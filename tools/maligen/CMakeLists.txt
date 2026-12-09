# SPDX-License-Identifier: GPL-3.0-or-later
# maligen: Mesa's panfrost genxml, Arm's Valhall ISA XML and Mesa's Bifrost ISA XML ->
# src/isa/mali/gen/{genxml,valhall,bifrost}.lisp.
# Built only with -DXSPE_REGEN=ON, where cmake/deps.cmake provides Mesa's release tarball (XSPE_MESA_DIR).
add_executable(maligen maligen.c ${PROJECT_SOURCE_DIR}/tools/xmlr/xmlr.c)
target_include_directories(maligen PRIVATE ${PROJECT_SOURCE_DIR}/tools/xmlr)
target_compile_options(maligen PRIVATE -Wall -Wextra)
set(XSPE_MALIGEN_ARGS --mesa ${XSPE_MESA_DIR} --version ${XSPE_MESA_VERSION} --sha512 ${XSPE_MESA_SHA512}
    CACHE INTERNAL "maligen's input")
# rewrite the committed files (then review and commit them)
add_custom_target(mali-regen
    COMMAND maligen ${XSPE_MALIGEN_ARGS} -o ${PROJECT_SOURCE_DIR}/src/isa/mali/gen
    DEPENDS maligen
    COMMENT "Regenerating src/isa/mali/gen from Mesa ${XSPE_MESA_VERSION}'s panfrost XML")
