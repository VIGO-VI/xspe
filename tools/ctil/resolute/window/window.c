/* window.c - the window resolute's common part: the state, its transitions, the injected events; and the none back
 * end (XSPE_WINDOW_HOST=none: no window system), with its direct display (window.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Compiled in every build, the back end's file beside it (winsdl.c, winx11.c, winwin.c), or alone for none. Its
 * transitions are src/lib/window.lisp's reference, kept equal by tests/window (the same script evaluated and
 * lowered against one golden). It includes nothing beyond window.h: the dos resolute compiles it freestanding.
 */
#ifndef _WIN32
#include <unistd.h>
#endif
#include "window.h"

/* every window at scale 1 and 96 DPI until its back end says otherwise */
#if CTIL_WIN_N == 1
struct ctil_window_state CTIL_N(win) = { .scale_q16 = { 65536 }, .dpi = { 96 } };
#elif CTIL_WIN_N == 2
struct ctil_window_state CTIL_N(win) = { .scale_q16 = { 65536, 65536 }, .dpi = { 96, 96 } };
#else
#error "CTIL_WIN_N: one or two windows (a machine with more screens: add its initialiser here)"
#endif

/* the platform's clock (unix.c, win32.c, dos.c): microseconds from the start, 1 the first */
uint64_t CTIL_N(host_real_usec)(void);

void CTIL_N(win_reset)(uint32_t w)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t i = CTIL_WIN_I(w);
	s->flags[i] = s->mode[i] = s->size[i] = s->pixels[i] = s->refresh_mhz[i] = s->present[i] = s->resizes[i] = 0;
	s->close_ns[i] = s->resize_ns[i] = s->focus_ns[i] = s->vsync_ns[i] = s->vsync_msc[i] = 0;
	s->scale_q16[i] = 65536;
	s->dpi[i] = 96;
}

void CTIL_N(win_vsync)(uint32_t w, uint64_t ust_ns, uint64_t msc)
{
	uint32_t i = CTIL_WIN_I(w);
	CTIL_N(win).vsync_ns[i] = ust_ns;
	CTIL_N(win).vsync_msc[i] = msc;
}

static void ring_push(uint32_t kind, uint32_t arg, uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t i = s->head % CTIL_WIN_RING;
	s->kind[i] = (uint16_t)kind;
	s->arg[i] = arg;
	s->ns[i] = ns;
	CTIL_N(win_store32)(&s->head, s->head + 1);
}

static void set_flag(uint32_t i, uint32_t flag, int on)
{
	struct ctil_window_state *s = &CTIL_N(win);
	CTIL_N(win_store32)(&s->flags[i], on ? s->flags[i] | flag : s->flags[i] & ~flag);
}

/* the logical size of PIXELS at the scale Q16: rounded to the nearest */
static uint32_t logical_of(uint32_t pixels, uint32_t q16)
{
	uint64_t w = pixels & 0xFFFF, h = pixels >> 16;
	if (q16 == 0 || q16 == 65536)
		return pixels;
	w = (w * 65536 + q16 / 2) / q16;
	h = (h * 65536 + q16 / 2) / q16;
	return (uint32_t)(w & 0xFFFF) | (uint32_t)(h & 0xFFFF) << 16;
}

int CTIL_N(win_note)(uint32_t w, uint32_t kind, uint32_t arg, uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t i = CTIL_WIN_I(w);
	switch (kind) {
	case CTIL_WIN_EV_RESIZE:
		if (arg == s->pixels[i] || (arg & 0xFFFF) == 0 || (arg >> 16) == 0)
			return 0;
		s->pixels[i] = arg;
		s->size[i] = logical_of(arg, s->scale_q16[i]);
		s->resize_ns[i] = ns;
		CTIL_N(win_store32)(&s->resizes[i], s->resizes[i] + 1);
		break;
	case CTIL_WIN_EV_CLOSE:
		if (s->flags[i] & CTIL_WIN_CLOSE)
			return 0;
		s->close_ns[i] = ns;
		set_flag(i, CTIL_WIN_CLOSE, 1);
		break;
	case CTIL_WIN_EV_FOCUS:
		if (!(s->flags[i] & CTIL_WIN_FOCUS) == !arg)
			return 0;
		s->focus_ns[i] = ns;
		set_flag(i, CTIL_WIN_FOCUS, arg != 0);
		break;
	case CTIL_WIN_EV_MINIMISE:
		if (!(s->flags[i] & CTIL_WIN_MINIMISED) == !arg)
			return 0;
		set_flag(i, CTIL_WIN_MINIMISED, arg != 0);
		break;
	case CTIL_WIN_EV_MODE:
		if (arg == s->mode[i] || arg > CTIL_WIN_BORDERLESS)
			return 0;
		s->mode[i] = arg;
		break;
	case CTIL_WIN_EV_SCALE:
		if (arg == s->scale_q16[i] || arg == 0)
			return 0;
		s->scale_q16[i] = arg;
		s->dpi[i] = (uint32_t)(((uint64_t)arg * 96 + 32768) >> 16);
		s->size[i] = logical_of(s->pixels[i], arg);
		break;
	case CTIL_WIN_EV_REFRESH:
		if (arg == s->refresh_mhz[i])
			return 0;
		s->refresh_mhz[i] = arg;
		break;
	default:
		return 0;
	}
	ring_push(kind | i << 8, arg, ns);
	return 1;
}

/* ---- injected events: a test's, a script's ---- */

enum { INJECT = 64 };
static struct { uint32_t kind[INJECT], arg[INJECT]; uint64_t ns[INJECT]; uint32_t n; } injected;

void CTIL_N(host_win_inject)(uint32_t kind, uint32_t arg, uint64_t ns)
{
	if (injected.n < INJECT) {
		injected.kind[injected.n] = kind;
		injected.arg[injected.n] = arg;
		injected.ns[injected.n] = ns;
		injected.n++;
	}
}

/* the injected events noted, in order -> how many changed the state */
uint32_t CTIL_N(win_note_injected)(void)
{
	uint32_t i, n = 0;
	for (i = 0; i < injected.n; i++)
		n += (uint32_t)CTIL_N(win_note)(injected.kind[i] >> 8, injected.kind[i] & 0xFF, injected.arg[i],
						injected.ns[i] ? injected.ns[i] : CTIL_N(win_now_ns)());
	injected.n = 0;
	return n;
}

uint32_t CTIL_N(host_win_pump)(void)
{
	return CTIL_N(win_pump)();
}

/* ---- the none back end ---- */
#if !defined(CTIL_WINDOW_SDL) && !defined(CTIL_WINDOW_X11) && !defined(CTIL_WINDOW_WIN) && !defined(CTIL_WINDOW_ANDROID)

/* No window system: a window is never opened, the state is the "window" of a run with none, and the wants are
 * applied by the state alone, as a window system that does at once what it is asked would (the reference of
 * src/lib/window.lisp). The screen is the platform's direct display (window.h, CTIL_WIN_DIRECT), else nothing:
 * the screen resolute keeps the picture in its own memory (--headless, --shot, --dump-frames). */

uint64_t CTIL_N(win_now_ns)(void)
{
	return CTIL_N(host_real_usec)() * 1000u;
}

int CTIL_N(win_available)(void)
{
	return 0;
}

/* the display a mode asks for, when it is not a window's: the reference's (src/lib/window.lisp) */
enum { DISPLAY_W = 1920, DISPLAY_H = 1080 };
static uint32_t windowed_pixels[CTIL_WIN_N];

int CTIL_N(win_open)(uint32_t w, uint32_t width, uint32_t height, uint32_t flags)
{
	(void)w;
	(void)width;
	(void)height;
	(void)flags;
	return -1;
}

void CTIL_N(win_close)(uint32_t w)
{
	(void)w;
}

/* window I's wants applied as a window system that obeys at once would: a mode a MODE and a RESIZE (the display's
 * size, or the windowed size again), a fit a RESIZE, the cursor's flags set, the present mode taken */
static void apply_wants(uint32_t i, uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t m = s->want[CTIL_WIN_WANT_MODE][i], fit = s->want[CTIL_WIN_WANT_FIT][i];
	if (m <= CTIL_WIN_BORDERLESS && m != s->mode[i]) {
		if (s->mode[i] == CTIL_WIN_WINDOWED)
			windowed_pixels[i] = s->pixels[i];
		CTIL_N(win_note)(i, CTIL_WIN_EV_MODE, m, ns);
		CTIL_N(win_note)(i, CTIL_WIN_EV_RESIZE, m == CTIL_WIN_WINDOWED ? windowed_pixels[i]
					: (uint32_t)DISPLAY_W | (uint32_t)DISPLAY_H << 16, ns);
	}
	if (fit && s->mode[i] == CTIL_WIN_WINDOWED) {
		/* a logical size: its pixels at the scale */
		uint64_t w = ((uint64_t)(fit & 0xFFFF) * s->scale_q16[i] + 32768) >> 16;
		uint64_t h = ((uint64_t)(fit >> 16) * s->scale_q16[i] + 32768) >> 16;
		CTIL_N(win_note)(i, CTIL_WIN_EV_RESIZE, (uint32_t)(w & 0xFFFF) | (uint32_t)(h & 0xFFFF) << 16, ns);
		s->want[CTIL_WIN_WANT_FIT][i] = 0;
	}
	set_flag(i, CTIL_WIN_CURSOR_HIDDEN, s->want[CTIL_WIN_WANT_CURSOR][i] & 1);
	set_flag(i, CTIL_WIN_CURSOR_CAPTURED, s->want[CTIL_WIN_WANT_CURSOR][i] & 2);
	if (s->want[CTIL_WIN_WANT_PRESENT][i] <= CTIL_WIN_IMMEDIATE)
		s->present[i] = s->want[CTIL_WIN_WANT_PRESENT][i];
}

uint32_t CTIL_N(win_pump)(void)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t head = s->head, i;
	CTIL_N(win_note_injected)();
	if (s->want_serial != s->applied) {
		uint64_t ns = CTIL_N(win_now_ns)();
		s->applied = s->want_serial;
		for (i = 0; i < CTIL_WIN_N; i++)
			apply_wants(i, ns);
	}
	for (i = 0; i < CTIL_WIN_N; i++)
		s->title_applied[i] = s->title_serial[i];
	return s->head - head;
}

#if defined(CTIL_WIN_DIRECT)
/* the platform's direct display (window.h): the dos resolute's VBE linear framebuffer */
uint32_t *CTIL_N(win_pic_begin)(uint32_t w, uint32_t width, uint32_t height)
{
	return CTIL_N(win_direct_begin)(w, width, height);
}

int CTIL_N(win_pic_show)(uint32_t w, uint32_t width, uint32_t height)
{
	return CTIL_N(win_direct_show)(w, width, height);
}
#else
uint32_t *CTIL_N(win_pic_begin)(uint32_t w, uint32_t width, uint32_t height)
{
	(void)w;
	(void)width;
	(void)height;
	return 0;
}

int CTIL_N(win_pic_show)(uint32_t w, uint32_t width, uint32_t height)
{
	(void)w;
	(void)width;
	(void)height;
	return -1;
}
#endif

void *CTIL_N(win_native)(uint32_t w, uint32_t what)
{
	(void)w;
	(void)what;
	return 0;
}

int CTIL_N(win_dxgi_hwnd)(uint32_t w, void **out)
{
	(void)w;
	(void)out;
	return -1;
}

int CTIL_N(win_metal_layer)(uint32_t w, void **out)
{
	(void)w;
	(void)out;
	return -1;
}

int CTIL_N(win_dmabuf_present)(uint32_t w, int fd, uint32_t width, uint32_t height, uint32_t stride, uint32_t fourcc)
{
	(void)w;
	(void)fd;
	(void)width;
	(void)height;
	(void)stride;
	(void)fourcc;
	return -1;
}

int CTIL_N(win_scanout_get)(uint32_t w, uint32_t i, uint32_t width, uint32_t height, uint32_t fourcc, int *fd,
			    uint32_t *stride, uint32_t *offset)
{
	(void)w;
	(void)i;
	(void)width;
	(void)height;
	(void)fourcc;
	(void)fd;
	(void)stride;
	(void)offset;
	return -1;
}

int CTIL_N(win_scanout_show)(uint32_t w, uint32_t i, int acquire_fence_fd)
{
	(void)w;
	(void)i;
	(void)acquire_fence_fd;
	return -1;
}

int CTIL_N(win_dmabuf_import)(uint32_t w, uint32_t i, int fd, uint32_t width, uint32_t height, uint32_t stride,
			      uint32_t offset, uint32_t fourcc, uint64_t modifier)
{
	(void)w;
	(void)i;
	(void)fd;
	(void)width;
	(void)height;
	(void)stride;
	(void)offset;
	(void)fourcc;
	(void)modifier;
	return -1;
}

int CTIL_N(win_dmabuf_show)(uint32_t w, uint32_t i, int acquire_fence_fd)
{
	(void)w;
	(void)i;
#if !defined(_WIN32) && !defined(CTIL_DOS_H)
	if (acquire_fence_fd >= 0)
		close(acquire_fence_fd);  /* the back end's to close, refused or not (window.h) */
#else
	(void)acquire_fence_fd;  /* no sync files there (win32, dos: dos.c includes this file after dos.h) */
#endif
	return -1;
}

int CTIL_N(win_dmabuf_idle)(uint32_t w, uint32_t i)
{
	(void)w;
	(void)i;
	return 1;
}

#endif
