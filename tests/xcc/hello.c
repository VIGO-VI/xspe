/* SPDX-License-Identifier: GPL-3.0-or-later */
/* a program that xcc links with its own C library (tools/xcc/README.md, "The
 * link"): printf, malloc and its arguments, and a status of its own */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

int
main(int argc, char **argv)
{
	char *s = malloc(32);

	if (s == NULL)
		return 2;
	strcpy(s, "xcc");
	printf("hello from %s, %d argument%s\n", s, argc - 1, argc == 2 ? "" : "s");
	free(s);
	return 7;
}
