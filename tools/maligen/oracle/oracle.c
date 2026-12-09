/* SPDX-License-Identifier: GPL-3.0-or-later */
/* Mesa's Bifrost disassembler as an oracle (bifrost-oracle.sh): "f HEX" / "a HEX" print one FMA / ADD word's text
   with a fixed register block; "c W0 W1 ..." (64-bit words, low first) disassembles a clause, verbose. */
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <stdint.h>
#include <stdbool.h>
#include "bifrost.h"
#include "bifrost/bi_disasm.h"
#include "bifrost/disassemble.h"

int main(void)
{
	char line[8192];
	struct bifrost_regs r = {0};
	struct bi_constants k;
	memset(&k, 0, sizeof k);
	r.fau_idx = 0; r.reg0 = 1; r.reg1 = 2; r.reg2 = 3; r.reg3 = 4; r.ctrl = 1;
	while (fgets(line, sizeof line, stdin)) {
		if (line[0] == 'f' || line[0] == 'a') {
			unsigned w = (unsigned)strtoul(line + 2, NULL, 16);
			if (line[0] == 'f')
				bi_disasm_fma(stdout, w, &r, &r, 0, 0, &k, false);
			else
				bi_disasm_add(stdout, w, &r, &r, 0, 0, &k, false);
		} else if (line[0] == 'c') {
			uint64_t w[64];
			int n = 0;
			char *p = line + 1, *e;
			for (;;) {
				unsigned long long v = strtoull(p, &e, 16);
				if (e == p)
					break;
				w[n++] = v;
				p = e;
			}
			w[n] = 0;
			w[n + 1] = 0;
			disassemble_bifrost(stdout, w, (size_t)(n + 2) * 8, true);
		}
		fflush(stdout);
	}
	return 0;
}
