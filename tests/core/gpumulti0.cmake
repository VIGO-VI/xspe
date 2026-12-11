# SPDX-License-Identifier: GPL-3.0-or-later
# cmake/gpuslots.cmake without a build: a build of one slot pays nothing (XSPE_GPU_MULTI off, no gen/gpuslots.lisp),
# and XSPE_GPUS=auto on the dynamic build model (CI's) gives sw and the XSPE_GPU host, both priced at run time.
# cmake -DSRC=<source tree> -DOUT=<a scratch folder> -P gpumulti0.cmake
set(PROJECT_SOURCE_DIR ${SRC})
set(CMAKE_BINARY_DIR ${OUT})
file(REMOVE_RECURSE ${OUT}/gen)
file(MAKE_DIRECTORY ${OUT}/gen)

# one slot
set(XSPE_GPUS vk CACHE STRING "" FORCE)
set(XSPE_GPU_MODEL native)
set(XSPE_CPU_MODEL native)
include(${SRC}/cmake/gpuslots.cmake)
if(XSPE_GPU_MULTI OR XSPE_GPU_SLOT_FILES OR EXISTS ${OUT}/gen/gpuslots.lisp)
    message(FATAL_ERROR "XSPE_GPUS=vk: the slots are loaded in a build of one slot")
endif()

# auto, dynamic: sw and vk, each :dynamic
set(XSPE_GPUS auto CACHE STRING "" FORCE)
set(XSPE_GPU_MODEL dynamic)
set(XSPE_CPU_MODEL dynamic)
include(${SRC}/cmake/gpuslots.cmake)
file(STRINGS ${OUT}/gen/gpuslots.lisp got REGEX "^\\(defgpuslot")
set(want "(defgpuslot 0 :host :sw :cost :cpu :dynamic t :uses (:dram));(defgpuslot 1 :host :vk :cost generic-gpu :dynamic t :uses (:dram))")
if(NOT XSPE_GPU_MULTI OR NOT got STREQUAL want)
    message(FATAL_ERROR "XSPE_GPUS=auto, dynamic: got ${got}, want ${want}")
endif()
message(STATUS "gpu_multi_zero: one slot loads nothing; auto on dynamic gives sw and vk, priced at run time")
