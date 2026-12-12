/* stub.c - the dos resolute's parts that ops.lisp's paths call, for a FreeBSD/i386 process that i486ops.sh traces.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The program's lowered C (ctil --emit -R dos) is compiled as for MS-DOS (-m32 -march=i486 -O2); the back end's
 * keyboard decoder and queue are the real ones (hiddos.c, hid.c, included as dos.c includes them). Only the loader's
 * calls are stubs: X_KBREAD gives no byte (the raw run: the pattern's bytes), X_IRQ is refused, and the clock (X_CLOCK: a software interrupt into the
 * loader, which reads the PIT) is a counter, so the trace counts the clock's arithmetic but not the interrupt (the
 * 86Box run, dos_kbdpath, has it). main(argv: path, n) runs one entry; the tracer runs it with n and with 0.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#define CTIL_PREFIX kit
#include "ctilrt.h"
#include "../hid/hid.h"

#define DOS_X_IRQ 0x6F360019u
#define DOS_X_KBREAD 0x6F36001Bu
uint32_t clock_hz;
static int raw_bytes;
static uint64_t clock_units;

int32_t dos_sys(uint32_t n, uint32_t a0, uint32_t a1, uint32_t a2, uint32_t a3)
{
	static const unsigned char pat[8] = {0x1E, 0x9E, 0x30, 0xB0, 0xE0, 0x48, 0xE0, 0xC8};
	uint32_t i;
	(void)a2, (void)a3;
	if (n != DOS_X_KBREAD)
		return -1;
	if (!raw_bytes)
		return 0;
	for (i = 0; i < a1; i++)                        /* the raw path's run: the pattern's bytes, a buffer full */
		((unsigned char *)(uintptr_t)a0)[i] = pat[i & 7];
	return (int32_t)a1;
}

uint64_t dos_clock(void) { return clock_units += 37; }
const char *dos_getenv(const char *name) { (void)name; return NULL; }

static uint64_t usec_now(void)
{
	uint64_t t = dos_clock();
	return t / clock_hz * 1000000u + t % clock_hz * 1000000u / clock_hz;
}

uint64_t CTIL_N(hid_clock_ns)(void) { return clock_hz ? usec_now() * 1000u : 0; }

#define CTIL_INPUT_EXTERN
#include "../dos/hiddos.c"
#include "../hid/hid.c"

void CTIL_N(trap)(const char *what, const char *where) { fprintf(stderr, "trap %s %s\n", what, where); exit(3); }
void CTIL_N(host_newline)(void) {}
void CTIL_N(host_write_string)(const char *s) { (void)s; }
void CTIL_N(host_write_buf)(const char *s, uint32_t n) { (void)s, (void)n; }
void CTIL_N(host_fresh_line)(void) {}
void CTIL_N(host_write_dec)(int64_t v) { (void)v; }
void CTIL_N(host_write_udec)(uint64_t v) { (void)v; }
void CTIL_N(host_write_hex)(uint64_t v, uint32_t w) { (void)v, (void)w; }
uint64_t CTIL_N(host_real_usec)(void) { return 0; }

uint32_t kit_run_direct(uint32_t n);
uint32_t kit_run_decode(uint32_t n);
uint32_t kit_run_event(uint32_t n);
uint32_t kit_run_floor(uint32_t n);
uint32_t kit_run_raw(uint32_t n);
uint32_t kit_run_nes_direct(uint32_t n);
uint32_t kit_run_nes_struct(uint32_t n);
uint32_t kit_run_nes_floor(uint32_t n);

int main(int argc, char **argv)
{
	uint32_t n = argc > 2 ? (uint32_t)atoi(argv[2]) : 0, h;
	CTIL_N(hidb_pump)();            /* opens the back end with no clock: no gameport probe */
	clock_hz = 1193182u;
	switch (argc > 1 ? argv[1][0] : 'f') {
	case 'd': h = kit_run_direct(n); break;
	case 'c': h = kit_run_decode(n); break;
	case 'e': h = kit_run_event(n); break;
	case 'r': raw_bytes = 1; h = kit_run_raw(n); break;
	case 'n': h = kit_run_nes_direct(n); break;
	case 's': h = kit_run_nes_struct(n); break;
	case 'm': h = kit_run_nes_floor(n); break;
	default: h = kit_run_floor(n); break;
	}
	printf("%08X\n", h);
	return 0;
}
