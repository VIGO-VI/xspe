/* SPDX-License-Identifier: GPL-3.0-or-later
   win/fnmatch.h: fnmatch() on Windows (winport.c): *, ? and [...] ([!...] too), a backslash quotes */
#ifndef GUI_WIN_FNMATCH_H
#define GUI_WIN_FNMATCH_H

#define FNM_NOMATCH 1
int fnmatch(const char *pattern, const char *string, int flags);

#endif
