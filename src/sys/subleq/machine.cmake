# SPDX-License-Identifier: GPL-3.0-or-later
# SUBLEQ as a machine (src/sys/subleq/README.md): the first model of
# XSPE_SUBLEQ_MODELS runs a program of number files ([SQRUN]'s form), its
# output the binary's standard output, its input a file. No GPU, no display,
# no HLE, no recompiler: the interpreter runs it.
set(XSPE_GUESTS subleq)
set(XSPE_MACHINE_MODES lle)
set(XSPE_MACHINE_MAIN ${CMAKE_CURRENT_LIST_DIR}/main.lisp)
