/* SPDX-License-Identifier: GPL-3.0-or-later */
/* hexgen.h - hexgen's parts: the semantics reader (csem.c). */
#ifndef HEXGEN_H
#define HEXGEN_H
#include <setjmp.h>
#include <stddef.h>
#include <stdio.h>

enum { N_SYM, N_LIST };

typedef struct node {
	int kind;
	char *text;             /* N_SYM: the atom as printed */
	struct node **kids;     /* N_LIST */
	int nkids, cap;
} node;

/* TEXT (a semantics body) as a tree, or NULL with ERR set */
node *csem_parse(const char *text, char *err, size_t errlen);
/* N printed as Lisp at column COL, lines kept within WIDTH where it can */
void csem_print(FILE *f, const node *n, int col, int width);

#endif
