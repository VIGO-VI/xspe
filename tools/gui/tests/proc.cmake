# SPDX-License-Identifier: GPL-3.0-or-later
# make check: execute_process through proc.c (its pipes, its status, a folder, the null device), against what
# cmake prints (proc.txt). sh is the command, so it runs on POSIX systems.
execute_process(COMMAND sh -c "echo out; echo err 1>&2; exit 3" OUTPUT_VARIABLE o ERROR_VARIABLE e RESULT_VARIABLE r)
message("[${o}] [${e}] ${r}")
execute_process(COMMAND sh -c "pwd" WORKING_DIRECTORY / OUTPUT_VARIABLE o RESULT_VARIABLE r)
message("[${o}] ${r}")
execute_process(COMMAND sh -c "cat; echo end" OUTPUT_VARIABLE o)
message("[${o}]")
