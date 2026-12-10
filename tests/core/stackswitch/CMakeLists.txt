# SPDX-License-Identifier: GPL-3.0-or-later
# A project with cmake/switch.cmake alone, as a machine with every mode and a stack's RAM, configured by
# stackswitch.cmake
cmake_minimum_required(VERSION 3.28)
project(stackswitch NONE)
set(XSPE_MACHINE test)
set(XSPE_HOST x86)
set(XSPE_MACHINE_MODES hle mle lle)
set(XSPE_MACHINE_STACK_RAM 0x80000000+0x200000)
include(${XSPE_SRC}/cmake/switch.cmake)
message(STATUS "direct-stack ${XSPE_DIRECT_STACK}, from ${XSPE_SWITCH_FROM_direct-stack}; stack-ram ${xspe_stack_ram_lisp}")
