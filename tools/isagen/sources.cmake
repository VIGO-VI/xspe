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

# the Game Boy's SM83: gbdev's Opcodes.json (cmake/deps.cmake)
xspe_isagen(gbsm83 SOURCE gbsm83.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/gbsm83/gen/opcodes.lisp
    SETTINGS json=${XSPE_GB_OPCODES} sha256=${XSPE_GB_OPCODES_SHA256} "version=${XSPE_GB_OPCODES_VERSION}")

# the GameCube's DSP: Duddie's manual, its LaTeX source (cmake/deps.cmake)
xspe_isagen(gcdsp SOURCE gcdsp.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/gcdsp/gen/opcodes.lisp
    SETTINGS tex=${XSPE_GCDSP_TEX} sha256=${XSPE_GCDSP_SHA256} "version=${XSPE_GCDSP_VERSION}")

# AMD's R700 ISA guide, as pdftotext -layout gives it
xspe_isagen(r700 SOURCE r700.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/r700/gen/enc.lisp
    SETTINGS sha256=${XSPE_R700_SHA256} PDFTEXT text=${XSPE_R700_PDF})

# 3dfx's SST-1 and Voodoo2 specifications, the same way; the target vd-regen writes both
xspe_isagen(voodoo_sst1 SOURCE voodoo.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/voodoo/gen/sst1.lisp TARGET vd-regen
    SETTINGS sha256=${XSPE_VD_SST1_SHA256} model=sst1 PDFTEXT text=${XSPE_VD_SST1_PDF})
xspe_isagen(voodoo_v2 SOURCE voodoo.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/voodoo/gen/voodoo2.lisp TARGET vd-regen
    SETTINGS sha256=${XSPE_VD_V2_SHA256} model=voodoo2 PDFTEXT text=${XSPE_VD_V2_PDF})

# SPIR-V: SPIRV-Headers' grammars (cmake/deps.cmake); the target spirv_gen writes the three files
string(JSON xspe_spirv_version GET "${xspe_cpm_json}" spirv-headers version)
get_filename_component(xspe_spirv_dir ${XSPE_SPIRV_GRAMMAR} DIRECTORY)
foreach(p kinds insts glsl450)
    set(in ${XSPE_SPIRV_GRAMMAR})
    if(p STREQUAL "glsl450")
        set(in ${xspe_spirv_dir}/extinst.glsl.std.450.grammar.json)
    endif()
    xspe_isagen(spirv_${p} SOURCE spirv.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/spirv/gen/${p}.lisp TARGET spirv_gen
        SETTINGS in=${in} version=${xspe_spirv_version} part=${p})
endforeach()

# Vulkan: the registry vk.xml (cmake/deps.cmake); the target vk_gen writes its files. gen/limits.lisp is
# vklimits.cmake's, from Vulkan-Profiles (the target vk_limits_gen, the test vk_limits_regen).
string(JSON xspe_vk_version GET "${xspe_cpm_json}" vulkan-headers version)
foreach(p enums types structs cmds dynstate formats)
    xspe_isagen(vk_${p} SOURCE vk.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/vk/gen/${p}.lisp TARGET vk_gen
        SETTINGS in=${XSPE_VK_REGISTRY} version=${xspe_vk_version} part=${p})
endforeach()
string(JSON xspe_vk_profiles_version GET "${xspe_cpm_json}" vulkan-profiles version)
set(XSPE_VKLIMITS_GEN_ARGS -DPROFILE=${XSPE_VK_MIN_PROFILE} -DXML=${XSPE_VK_REGISTRY}
    -DPROFILES_VERSION=${xspe_vk_profiles_version} -DHEADERS_VERSION=${xspe_vk_version} CACHE INTERNAL "")
add_custom_target(vk_limits_gen
    COMMAND ${CMAKE_COMMAND} ${XSPE_VKLIMITS_GEN_ARGS} -DOUT=${PROJECT_SOURCE_DIR}/src/isa/vk/gen/limits.lisp
        -P ${XSPE_ISAGEN_DIR}/vklimits.cmake
    COMMENT "Regenerating src/isa/vk/gen/limits.lisp from Vulkan-Profiles ${xspe_vk_profiles_version}")

# Direct3D 12: DirectX-Headers (cmake/deps.cmake); the target dx12_gen writes its files
if(XSPE_DX12_HEADERS_DIR)
    string(JSON xspe_dx12_version GET "${xspe_cpm_json}" directx-headers version)
    foreach(p enums types structs cmds formats limits)
        xspe_isagen(dx12_${p} SOURCE dx12.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/dx12/gen/${p}.lisp TARGET dx12_gen
            SETTINGS dir=${XSPE_DX12_HEADERS_DIR} version=${xspe_dx12_version} part=${p})
    endforeach()
endif()

# Hexagon: QEMU's target/hexagon (cmake/deps.cmake); the target hexagon-regen writes its files
string(JSON xspe_qemu_version GET "${xspe_cpm_json}" qemu version)
foreach(p insns hvx tables)
    xspe_isagen(hexagon_${p} SOURCE hexagon.lisp OUT ${PROJECT_SOURCE_DIR}/src/isa/hexagon/gen/${p}.lisp
        TARGET hexagon-regen SETTINGS dir=${XSPE_QEMU_HEXAGON_DIR} "version=commit ${xspe_qemu_version}" part=${p})
endforeach()
