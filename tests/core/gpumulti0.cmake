# SPDX-License-Identifier: GPL-3.0-or-later
# A build of one GPU device pays nothing for the slots of docs/multigpu.md: its kit's ctil input names neither
# src/core/gpuslot.lisp nor gen/gpuslots.lisp, nor a cost model of another device.
# cmake -DRSP=<build>/gen/kit.rsp -P gpumulti0.cmake
if(NOT EXISTS ${RSP})
    message(FATAL_ERROR "no ${RSP}: build the kit's response file first")
endif()
file(READ ${RSP} text)
if(text MATCHES "gpuslot")
    message(FATAL_ERROR "${RSP} loads the GPU slots in a build of one device (XSPE_GPUS empty)")
endif()
message(STATUS "gpu_multi_zero: no slot file in the kit's input")
