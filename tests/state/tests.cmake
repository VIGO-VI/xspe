# SPDX-License-Identifier: GPL-3.0-or-later
# Where persistent state goes (tools/state/state.c, #1798; the macOS row is #1800): the portable and spec builds on
# macOS, and the XDG bases on Linux and the BSDs (#1799). Each with a temporary HOME and TMPDIR.
if(APPLE)
    add_executable(state_portable ${CMAKE_CURRENT_LIST_DIR}/state_test.c
        ${PROJECT_SOURCE_DIR}/tools/state/state.c)
    target_include_directories(state_portable PRIVATE ${PROJECT_SOURCE_DIR}/tools/state)
    target_compile_definitions(state_portable PRIVATE XSPE_FILE_SPEC_COMPLIANT=0)
    add_test(NAME state_portable COMMAND state_portable)

    add_executable(state_spec ${CMAKE_CURRENT_LIST_DIR}/state_test.c
        ${PROJECT_SOURCE_DIR}/tools/state/state.c)
    target_include_directories(state_spec PRIVATE ${PROJECT_SOURCE_DIR}/tools/state)
    target_compile_definitions(state_spec PRIVATE XSPE_FILE_SPEC_COMPLIANT=1)
    add_test(NAME state_spec COMMAND state_spec)
elseif(UNIX)
    add_executable(state_unix ${CMAKE_CURRENT_LIST_DIR}/state_unix.c
        ${PROJECT_SOURCE_DIR}/tools/state/state.c)
    target_include_directories(state_unix PRIVATE ${PROJECT_SOURCE_DIR}/tools/state)
    target_compile_definitions(state_unix PRIVATE XSPE_FILE_SPEC_COMPLIANT=0)
    add_test(NAME state_unix COMMAND state_unix)
endif()
