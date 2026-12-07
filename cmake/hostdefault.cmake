# SPDX-License-Identifier: GPL-3.0-or-later
# Default CPU host ISA (XSPE_HOST, src/files.cmake) from CMAKE_SYSTEM_PROCESSOR.
# tests/core/hostdefault.cmake holds xspe_default_host to its cases.
function(xspe_default_host out processor)
    if(processor MATCHES "^(amd64|AMD64|x86_64)$")
        set(host x86)
    elseif(processor MATCHES "^(arm64|ARM64|aarch64|AARCH64)$")
        set(host a64)
    elseif(processor MATCHES "^(riscv64|RISCV64)$")
        set(host rv64)
    elseif(processor MATCHES "^(i[3-6]86|x86)$")
        set(host i386)
    else()
        set(host x86)
    endif()
    set(${out} "${host}" PARENT_SCOPE)
endfunction()
