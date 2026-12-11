/* SPDX-License-Identifier: GPL-3.0-or-later
   win/sys/stat.h: Windows' own, then mkdir with POSIX's two arguments (the mode is not Windows'). io.h and
   direct.h, which declare Windows' one-argument mkdir, come first, so the macro is never in their way. */
#ifndef GUI_WIN_STAT_H
#define GUI_WIN_STAT_H

#include_next <sys/stat.h>
#include <direct.h>
#include <io.h>

#define mkdir(path, mode) _mkdir(path)

#endif
