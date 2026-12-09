/* trace.c - run a FreeBSD/i386 program one instruction at a time (ptrace PT_STEP) and write every EIP it executes,
 * as 32-bit words, to a file: i486ops.sh's dynamic trace.
 * SPDX-License-Identifier: GPL-3.0-or-later
 * trace OUT PROG ARG... */
#include <sys/types.h>
#include <sys/ptrace.h>
#include <sys/wait.h>
#include <machine/reg.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	FILE *out;
	pid_t pid;
	int st;
	struct reg r;
	unsigned long n = 0;
	if (argc < 3)
		return 2;
	out = fopen(argv[1], "wb");
	if (!out)
		return 2;
	pid = fork();
	if (pid == 0) {
		ptrace(PT_TRACE_ME, 0, 0, 0);
		execv(argv[2], argv + 2);
		_exit(127);
	}
	waitpid(pid, &st, 0);
	while (WIFSTOPPED(st)) {
		uint32_t eip;
		if (ptrace(PT_GETREGS, pid, (caddr_t)&r, 0) < 0)
			break;
		eip = (uint32_t)r.r_eip;
		fwrite(&eip, 4, 1, out);
		n++;
		if (ptrace(PT_STEP, pid, (caddr_t)1, 0) < 0)
			break;
		waitpid(pid, &st, 0);
	}
	fclose(out);
	fprintf(stderr, "trace: %lu steps\n", n);
	return 0;
}
