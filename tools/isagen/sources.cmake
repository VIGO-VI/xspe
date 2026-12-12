# sources.cmake: each generator of isagen, its settings and the committed file it writes (isagen.cmake).

# The generators that read only the repository: each build has their tests.

# the generic GPU cost model of each API family, the mean of the committed models (docs/cost.md, "Generic models")
foreach(m vkdesk vkmobile applegpu)
    xspe_isagen(cost_mean_${m} SOURCE costmean.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/spirv/cost/generic/${m}.lisp
        SETTINGS dir=${PROJECT_SOURCE_DIR}/src/isa/spirv/cost name=${m})
endforeach()

# the Opus decoder's tables: the source of RFC 6716's Appendix A, which -DXSPE_OPUS_VECTORS=ON extracts
# (cmake/opus.cmake); the target opus_gen writes both
if(XSPE_OPUS_REF_DIR)
    foreach(p silk celt)
        xspe_isagen(opus_${p} SOURCE opusgen.lisp OUT ${PROJECT_SOURCE_DIR}/src/lib/opus/gen/${p}tab.lisp TARGET opus_gen
            SETTINGS dir=${XSPE_OPUS_REF_DIR} part=${p})
    endforeach()
endif()

# The generators that read another project's files: only with -DXSPE_REGEN=ON.
if(NOT XSPE_REGEN)
    return()
endif()

# RISC-V: riscv-opcodes (cmake/deps.cmake). The extensions read, in order: RV64G (I, M, A, F, D, Zicsr,
# Zifencei); add one here and regenerate to describe more of RISC-V.
file(READ ${PROJECT_SOURCE_DIR}/cpmfile.json xspe_cpm_json)
string(JSON xspe_rv_version GET "${xspe_cpm_json}" riscv-opcodes version)
xspe_isagen(rv64 SOURCE rv64.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/rv64/gen/opcodes.lisp
    SETTINGS dir=${XSPE_RISCV_OPCODES_DIR} version=${xspe_rv_version}
        exts=rv_i,rv64_i,rv_m,rv64_m,rv_a,rv64_a,rv_f,rv64_f,rv_d,rv64_d,rv_zicsr,rv_zifencei)

# the PSP's VFPU: PPSSPP's fitted coefficients (cmake/deps.cmake), its arrays alone
xspe_isagen(mips_vfpu SOURCE vfpu.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/mips/gen/vfputab.lisp TARGET vfpu-regen
    SETTINGS in=${XSPE_PPSSPP_VFPU_UTILS} version=${XSPE_PPSSPP_VFPU_VERSION})

# Horizon's SVC table: ScarletNX's hos.svc (cmake/horizon.cmake, XSPE_SCARLETNX_DIR)
if(XSPE_SCARLETNX_DIR)
    xspe_isagen(horizon_svc SOURCE svcgen.lisp OUT ${XSPE_SVC_LISP} TARGET horizon_svc_gen
        SETTINGS in=${XSPE_HOS_SVC})
endif()
