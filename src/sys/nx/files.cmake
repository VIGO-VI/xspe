# SPDX-License-Identifier: GPL-3.0-or-later
# The Switch machine (README.md), after Horizon's shared area
# (src/os/horizon). The entry (main.lisp) is XSPE_MACHINE_MAIN.
list(APPEND XSPE_LISP
    ${CMAKE_CURRENT_LIST_DIR}/package.lisp
    ${CMAKE_CURRENT_LIST_DIR}/gpucomp.lisp)
# the GPU's own interface: Vulkan's (or Vulkan with another compute API), Direct3D 12's, and none for the
# software rasterizer (sw), which draws through src/present's software path
if(XSPE_GPU STREQUAL "dx12")
    list(APPEND XSPE_LISP ${CMAKE_CURRENT_LIST_DIR}/gpudx12.lisp)
elseif(XSPE_GPU MATCHES "^vk" OR XSPE_GPU STREQUAL "adreno")
    list(APPEND XSPE_LISP ${CMAKE_CURRENT_LIST_DIR}/gpuvk.lisp)
endif()
