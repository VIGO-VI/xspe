/* screen.c - the screen resolute: a picture in memory, in a window or offscreen (screen.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "screen.h"

struct ctil_screen CTIL_N(scr);

static struct {
	int open, window;
	uint32_t *own[2];           /* offscreen: two pictures, the one shown last kept whole while the next is put */
	uint32_t own_cap[2], at;    /* their pixels; the one being put */
	const uint32_t *shown;      /* the last picture shown, in its order (shown_bgrx) */
	uint32_t shown_bgrx, width, height;
	uint32_t frames;
} S;

int32_t CTIL_N(host_scr_open)(uint32_t width, uint32_t height, uint32_t mode)
{
	if (S.open)
		return 0;
	memset(&S, 0, sizeof S);
	memset(&CTIL_N(scr), 0, sizeof CTIL_N(scr));
#if CTIL_WIN_HOST != CTIL_WIN_HOST_NONE
	if (mode == 1 || (mode == 0 && CTIL_N(win_available)())) {
		if (CTIL_N(win_open)(0, width, height, CTIL_WIN_OPEN_PICTURE))
			return -2;
		S.window = 1;
		if (getenv(CTIL_ENV("PRESENT_DUMP")))
			fprintf(stderr, "present: --dump-frames (" CTIL_ENV("PRESENT_DUMP") "=%s) writes the frames of a headless "
				"run, and this one shows them in a window: none is written (give --headless)\n",
				getenv(CTIL_ENV("PRESENT_DUMP")));
	}
#else
	(void)width;
	(void)height;
	if (mode == 1) {
		fprintf(stderr, "present: no window (built with no window host, XSPE_WINDOW_HOST=none)\n");
		return -2;
	}
	if (mode == 0 && (getenv("DISPLAY") != NULL || getenv("WAYLAND_DISPLAY") != NULL))
		return -5;
#endif
	S.open = 1;
	return 0;
}

/* own picture K grown to N pixels -> 0, or -1 (no memory: the picture is dropped) */
static int own_room(uint32_t k, uint32_t n)
{
	uint32_t cap = S.own_cap[k] ? S.own_cap[k] : 65536;
	uint32_t *p;
	if (n <= S.own_cap[k])
		return 0;
	while (cap < n)
		cap *= 2;
	p = realloc(S.own[k], (size_t)cap * 4);
	if (!p)
		return -1;
	S.own[k] = p;
	S.own_cap[k] = cap;
	return 0;
}

/* the screen's own picture not shown last, of N pixels at least, as where the pixels go */
static void own_begin(uint32_t n)
{
	uint32_t k = S.shown == S.own[0] && S.own[0] ? 1 : 0;
	S.at = k;
	if (own_room(k, n)) {
		CTIL_N(scr).cap = 0;
		return;
	}
	CTIL_N(scr).pix = S.own[k];
	CTIL_N(scr).cap = S.own_cap[k];
	CTIL_N(scr).bgrx = 0;
}

void CTIL_N(host_scr_begin)(uint32_t width, uint32_t height)
{
	uint32_t n = width * height;
	if (!S.open || n == 0)
		return;
	if (S.window) {
		uint32_t *p = CTIL_N(win_pic_begin)(0, width, height);
		if (p) {
			CTIL_N(scr).pix = p;
			CTIL_N(scr).cap = n;
			CTIL_N(scr).bgrx = CTIL_WIN_PIC_BGRX;
			return;
		}
	}
	own_begin(n);
}

void CTIL_N(scr_put_far)(uint32_t i, uint32_t rgba)
{
	/* a presenter that began no picture, or a pixel past its size: the screen's own memory, grown */
	if (!S.open || i >= 0x10000000u)
		return;
	if (CTIL_N(scr).pix != S.own[S.at] || CTIL_N(scr).pix == NULL)
		own_begin(i + 1);
	if (own_room(S.at, i + 1))
		return;
	CTIL_N(scr).pix = S.own[S.at];
	CTIL_N(scr).cap = S.own_cap[S.at];
	CTIL_N(scr).bgrx = 0;
	CTIL_N(scr).pix[i] = rgba;
}

static int write_ppm(const char *path)
{
	FILE *f;
	uint32_t i, n = S.width * S.height;
	if (!S.shown || n == 0)
		return -1;
	f = fopen(path, "wb");
	if (!f)
		return -1;
	fprintf(f, "P6\n%u %u\n255\n", S.width, S.height);
	for (i = 0; i < n; i++) {
		uint32_t c = S.shown[i];
		if (S.shown_bgrx)
			c = CTIL_WIN_PIC(c);   /* the swap is its own inverse */
		putc((int)(c & 0xFF), f);
		putc((int)((c >> 8) & 0xFF), f);
		putc((int)((c >> 16) & 0xFF), f);
	}
	fclose(f);
	return 0;
}

int32_t CTIL_N(host_scr_show)(uint32_t width, uint32_t height)
{
	uint32_t n = width * height;
	if (!S.open || n == 0 || n > CTIL_N(scr).cap || !CTIL_N(scr).pix)
		return -1;
	S.shown = CTIL_N(scr).pix;
	S.shown_bgrx = CTIL_N(scr).bgrx;
	S.width = width;
	S.height = height;
	S.frames++;
	if (S.window) {
		if (CTIL_N(scr).pix == S.own[S.at]) {
			/* put in the screen's own memory (the window gave none): into the window's, once */
			uint32_t *p = CTIL_N(win_pic_begin)(0, width, height), i;
			if (!p)
				return -1;
			for (i = 0; i < n; i++)
				p[i] = CTIL_WIN_PIC_BGRX ? CTIL_WIN_PIC(S.shown[i]) : S.shown[i];
		}
		return CTIL_N(win_pic_show)(0, width, height);
	}
	{
		const char *dir = getenv(CTIL_ENV("PRESENT_DUMP"));
		if (dir) {
			char path[1024];
			snprintf(path, sizeof path, "%s/frame-%05u.ppm", dir, S.frames);
			write_ppm(path);
		}
	}
	return 0;
}

int32_t CTIL_N(host_scr_poll)(void)
{
	/* every back end's pump, none's too: a script's injected close (host-win-inject) ends a run offscreen */
	CTIL_N(win_pump)();
	return (CTIL_N(host_win_get)(0, CTIL_WIN_GET_FLAGS) & CTIL_WIN_CLOSE) != 0;
}

void CTIL_N(host_scr_title)(uint32_t c)
{
	if (S.window)
		CTIL_N(host_win_title)(0, c);
}

int32_t CTIL_N(host_scr_dump)(const char *path)
{
	return write_ppm(path);
}

void CTIL_N(host_scr_close)(void)
{
	if (S.window)
		CTIL_N(win_close)(0);
	free(S.own[0]);
	free(S.own[1]);
	memset(&S, 0, sizeof S);
	memset(&CTIL_N(scr), 0, sizeof CTIL_N(scr));
}
