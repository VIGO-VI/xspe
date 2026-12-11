/* SPDX-License-Identifier: GPL-3.0-or-later
   win/glob.h: glob() on Windows (winport.c): each name of the pattern matched in turn against the folder's
   entries (FindFirstFile), sorted; flags 0 only */
#ifndef GUI_WIN_GLOB_H
#define GUI_WIN_GLOB_H

#include <stddef.h>

typedef struct {
	size_t gl_pathc;
	char **gl_pathv;
	size_t gl_offs;
} glob_t;

#define GLOB_NOMATCH 3
int glob(const char *pattern, int flags, int (*errfunc)(const char *, int), glob_t *g);
void globfree(glob_t *g);

#endif
