/* SPDX-License-Identifier: GPL-3.0-or-later
   win/sys/wait.h: the status macros on Windows, where a status is the exit code (proc.c) */
#ifndef GUI_WIN_WAIT_H
#define GUI_WIN_WAIT_H

#define WIFEXITED(s) 1
#define WEXITSTATUS(s) ((s) & 0xff)
#define WIFSIGNALED(s) 0
#define WTERMSIG(s) 0

#endif
