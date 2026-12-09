/* asio.c - the ASIO audio host (tools/ctil/resolute/win32/asio.c) with no kit, against a driver: under wine, the
 * stub of tests/audio/asiostub.c.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 *   asio list                      the drivers registered (HKEY_LOCAL_MACHINE\SOFTWARE\ASIO)
 *   asio refuse NAME               NAME is not a driver: the open says so, naming those there are
 *   asio play NAME PERIODS [SIZE] [OUT]
 *                                  PERIODS periods of a signal of our own written as the audio state's mixer writes
 *                                  them (src/lib/audout.lisp): a ring of one period, each frame stored into the
 *                                  driver's buffers (asio_store), each period committed, the writer waiting for the
 *                                  driver when its period is not given back; then, with OUT (the stub's
 *                                  ASIOSTUB_OUT), what the driver played compared with the signal in the driver's
 *                                  format, period by period. Says the time taken against the periods' time.
 *
 * The signal: the left a ramp through the whole s16 range (37 a frame), the right another (101 a frame, and 1237
 * more every 65536 frames, so no period of it comes again). The
 * expected bytes of each format are worked here from their definitions, not by asio_put.
 */
#include "asio.h"

#include <math.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int32_t sig(uint64_t f, unsigned c)
{
	int32_t l = (int32_t)((f * 37u) & 0xFFFFu) - 32768;
	if (c == 0)
		return l;
	/* the right: never the same frame twice in 2^32 (a period replayed is told from a later one) */
	return (int32_t)((f * 101u + (f >> 16) * 1237u) & 0xFFFFu) - 32768;
}

/* the bytes of sample X in TYPE, by its definition */
static unsigned want(int32_t x, asio_long type, unsigned char *b)
{
	uint32_t u;
	unsigned n, k;
	switch (type) {
	case ASIOST_INT16LSB: u = (uint32_t)x; n = 2; break;
	case ASIOST_INT24LSB: u = (uint32_t)(x * 256); n = 3; break;
	case ASIOST_INT32LSB: u = (uint32_t)(x * 65536); n = 4; break;
	case ASIOST_INT32LSB24: u = (uint32_t)(x * 256); n = 4; break;
	case ASIOST_FLOAT32LSB: {
		float f = (float)ldexp((double)x, -15);
		memcpy(&u, &f, 4);
		n = 4;
		break;
	}
	case ASIOST_FLOAT64LSB: {
		double d = ldexp((double)x, -15);
		memcpy(b, &d, 8);
		return 8;
	}
	default: return 0;
	}
	for (k = 0; k < n; k++)
		b[k] = (unsigned char)(u >> (8 * k));
	return n;
}

static int cmd_list(void)
{
	struct asio_driver d[32];
	int n = asio_list(d, 32), i;
	printf("%d drivers\n", n);
	for (i = 0; i < n && i < 32; i++)
		printf("  %s\n", d[i].name);
	return 0;
}

/* each period the driver played, matched to the signal's: in order, none twice; the ones not played counted */
static int verify(const char *path, const struct asio_out *o, uint64_t periods)
{
	FILE *f = fopen(path, "rb");
	size_t fb = 0, pb, got;
	unsigned char *buf, *exp;
	uint64_t next = 0, played = 0, silent = 0, bad = 0, missing = 0, after = 0, k;
	unsigned char b[8];
	unsigned c;
	if (!f) {
		printf("%s: not there\n", path);
		return 1;
	}
	for (c = 0; c < o->chans; c++)
		fb += want(0, o->type[c], b);
	pb = fb * (size_t)o->size;
	buf = (unsigned char *)malloc(pb);
	exp = (unsigned char *)malloc(pb);
	while ((got = fread(buf, 1, pb, f)) == pb) {
		int found = 0;
		size_t z;
		for (z = 0; z < pb && buf[z] == 0; z++)
			;
		if (z == pb) {          /* silence: before the first period, or after the last */
			silent++;
			continue;
		}
		for (k = next; k < periods && !found; k++) {
			size_t at = 0;
			asio_long i;
			for (i = 0; i < o->size; i++)
				for (c = 0; c < o->chans; c++) {
					int32_t x = o->chans == 1 ? (sig(k * o->size + i, 0) + sig(k * o->size + i, 1)) >> 1
								  : sig(k * o->size + i, c);
					at += want(x, o->type[c], exp + at);
				}
			if (memcmp(buf, exp, pb) == 0) {
				missing += k - next;
				next = k + 1;
				found = 1;
			}
		}
		if (found)
			played++, bad += after, after = 0;
		else
			after++;        /* not the signal's: an underrun's half, or what the driver plays again after the end */
	}
	fclose(f);
	free(buf);
	free(exp);
	printf("played %llu periods of %llu in order, %llu not played, %llu silent, %llu not the signal's, %llu "
	       "after the last\n", (unsigned long long)played, (unsigned long long)periods,
	       (unsigned long long)(missing + periods - next), (unsigned long long)silent, (unsigned long long)bad,
	       (unsigned long long)after);
	/* in order by construction; under wine the writer is not real-time, and a period it finishes between the switch
	   and the switch's callback is lost without its underrun being seen: up to 1 in 20 may be lost */
	return played == 0 || (missing + periods - next) * 20 > periods;
}

static int cmd_play(const char *name, uint64_t periods, unsigned size, const char *out)
{
	static struct asio_out o;
	char line[512];
	LARGE_INTEGER f, t0, t1;
	uint64_t committed = 0, played = 0, k, waits = 0;
	double secs, want_s;
	if (out)
		DeleteFileA(out);       /* the stub appends */
	if (asio_open(&o, name, 0, size) != 0) {
		printf("refused: %s\n", o.why);
		return 1;
	}
	asio_describe(&o, line, sizeof line);
	printf("ASIO granted %s\n", line);
	QueryPerformanceFrequency(&f);
	QueryPerformanceCounter(&t0);
	for (k = 0; k < periods; k++) {
		asio_long i;
		/* audout's AOUT-FREE and AOUT-WAIT: a ring of one period */
		if (committed > played)
			played = asio_given(&o);
		while (committed > played && !o.stalled) {
			waits++;
			played = asio_wait(&o, committed, 1000);
		}
		for (i = 0; i < o.size; i++)
			asio_store(&o, (uint32_t)i, sig(k * o.size + i, 0), sig(k * o.size + i, 1));
		committed++;
		played = asio_commit(&o);
		asio_poll(&o, line, sizeof line);
		if (line[0])
			printf("%s\n", line);
	}
	QueryPerformanceCounter(&t1);
	/* the last periods sound: two switches */
	Sleep((DWORD)(3000.0 * o.size / o.rate) + 20);
	secs = (double)(t1.QuadPart - t0.QuadPart) / f.QuadPart;
	want_s = (double)periods * o.size / o.rate;
	printf("%llu periods in %.3f s (their time %.3f s, %.0f %%), %llu waits, %llu underruns, %ld overloads, "
	       "%ld switches out of turn%s%s\n",
	       (unsigned long long)periods, secs, want_s, 100.0 * secs / want_s, (unsigned long long)waits,
	       (unsigned long long)o.underruns, (long)o.overloads, (long)o.parity, o.stalled ? ", stalled: " : "",
	       o.stalled ? o.why : "");
	asio_close(&o);
	return out ? verify(out, &o, periods) : 0;
}

int main(int argc, char **argv)
{
	setvbuf(stdout, NULL, _IONBF, 0);
	if (argc >= 2 && !strcmp(argv[1], "list"))
		return cmd_list();
	if (argc >= 3 && !strcmp(argv[1], "refuse")) {
		static struct asio_out o;
		if (asio_open(&o, argv[2], 0, 0) == 0) {
			printf("opened: not refused\n");
			asio_close(&o);
			return 1;
		}
		printf("refused: %s\n", o.why);
		return 0;
	}
	if (argc >= 4 && !strcmp(argv[1], "play"))
		return cmd_play(argv[2], strtoull(argv[3], NULL, 10), argc > 4 ? (unsigned)atoi(argv[4]) : 0,
				argc > 5 ? argv[5] : NULL);
	fprintf(stderr, "usage: asio list | refuse NAME | play NAME PERIODS [SIZE] [OUT]\n");
	return 2;
}
