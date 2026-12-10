# SPDX-License-Identifier: GPL-3.0-or-later
# Horizon's tables, made from a ScarletNX tree and committed (docs/design.md, "Tables of another project"):
#   src/sys/horizon/gen/svc.lisp          the SVC table (tools/svcgen) from src/nx/hle/svc/hos.svc
#   src/sys/horizon/nn/gen/hooks.lisp     the nn hooks' declarations (tools/hookgen) from src/nx/nn/hooks.hook,
#                                         pl.hook and audio.hook
# A build reads the committed files and needs no ScarletNX tree. They are made again only on request: with
# -DXSPE_REGEN=ON and -DXSPE_SCARLETNX_DIR=<a ScarletNX checkout>, the targets horizon_svc_gen and horizon_hook_gen
# rewrite them and the tests horizon_svc_regen and horizon_hook_regen check them (docs/refs.md [SCARLETNX] names the
# commit they were last made from). The IPC interfaces are not made: they are declared in Lisp
# (src/sys/horizon/ipc/README.md, "Declarations").
set(XSPE_SCARLETNX_DIR "" CACHE PATH "a ScarletNX checkout: with XSPE_REGEN, the input of the tables made from it")
set(XSPE_SVC_LISP ${PROJECT_SOURCE_DIR}/src/sys/horizon/gen/svc.lisp)
if(XSPE_REGEN AND XSPE_SCARLETNX_DIR)
    set(XSPE_HOS_SVC ${XSPE_SCARLETNX_DIR}/src/nx/hle/svc/hos.svc)
    if(NOT EXISTS ${XSPE_HOS_SVC})
        message(FATAL_ERROR "XSPE_SCARLETNX_DIR=${XSPE_SCARLETNX_DIR}: no src/nx/hle/svc/hos.svc")
    endif()
    add_subdirectory(${PROJECT_SOURCE_DIR}/tools/svcgen)
    set(XSPE_SVCGEN_ARGS ${XSPE_HOS_SVC} CACHE INTERNAL "")
    add_custom_target(horizon_svc_gen
        COMMAND svcgen --out ${XSPE_SVC_LISP} ${XSPE_SVCGEN_ARGS}
        COMMENT "svcgen: src/sys/horizon/gen/svc.lisp from ScarletNX's hos.svc"
        VERBATIM)
    # the nn hooks (tools/hookgen) from ScarletNX's hooks.hook, pl.hook (nn::pl) and audio.hook (nn::audio's outs,
    # ins and device)
    add_subdirectory(${PROJECT_SOURCE_DIR}/tools/hookgen)
    set(XSPE_HOOKGEN_ARGS --root ${XSPE_SCARLETNX_DIR}/src nx/nn/hooks.hook nx/nn/pl.hook nx/nn/audio.hook
        nx/gpu/nvn/nvn.hook
        CACHE INTERNAL "")
    add_custom_target(horizon_hook_gen
        COMMAND hookgen -o ${PROJECT_SOURCE_DIR}/src/sys/horizon/nn/gen/hooks.lisp ${XSPE_HOOKGEN_ARGS}
        COMMENT "hookgen: src/sys/horizon/nn/gen/hooks.lisp from ScarletNX's hooks.hook, pl.hook, audio.hook and nvn.hook"
        VERBATIM)
endif()
