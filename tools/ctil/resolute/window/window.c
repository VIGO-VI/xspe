/* window.c - the window resolute's common part: the state, its transitions, the injected events; and the none back
 * end (XSPE_WINDOW_HOST=none: no window system), with its direct display (window.h).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Compiled in every build, the back end's file beside it (winsdl.c, winx11.c, winwin.c), or alone for none. Its
 * transitions are src/lib/window.lisp's reference, kept equal by tests/window (the same script evaluated and
 * lowered against one golden). It includes nothing beyond window.h: the dos resolute compiles it freestanding.
 */
#include "window.h"

struct ctil_window_state CTIL_N(win) = { .scale_q16 = 65536, .dpi = 96 };

/* the platform's clock (unix.c, win32.c, dos.c): microseconds from the start, 1 the first */
uint64_t CTIL_N(host_real_usec)(void);

void CTIL_N(win_reset)(void)
{
	unsigned char *p = (unsigned char *)&CTIL_N(win);
	uint32_t i;
	for (i = 0; i < (uint32_t)((unsigned char *)CTIL_N(win).want - p); i++)
		p[i] = 0;
	CTIL_N(win).scale_q16 = 65536;
	CTIL_N(win).dpi = 96;
}

static void ring_push(uint32_t kind, uint32_t arg, uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t i = s->head % CTIL_WIN_RING;
	s->kind[i] = (uint8_t)kind;
	s->arg[i] = arg;
	s->ns[i] = ns;
#if defined(CTIL_WINDOW_WIN)
	__atomic_store_n(&s->head, s->head + 1, __ATOMIC_RELEASE);
#else
	s->head++;
#endif
}

static void set_flag(uint32_t flag, int on)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t f = on ? s->flags | flag : s->flags & ~flag;
#if defined(CTIL_WINDOW_WIN)
	__atomic_store_n(&s->flags, f, __ATOMIC_RELEASE);
#else
	s->flags = f;
#endif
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

int CTIL_N(win_note)(uint32_t kind, uint32_t arg, uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	switch (kind) {
	case CTIL_WIN_EV_RESIZE:
		if (arg == s->pixels || (arg & 0xFFFF) == 0 || (arg >> 16) == 0)
			return 0;
		s->pixels = arg;
		s->size = logical_of(arg, s->scale_q16);
		s->resize_ns = ns;
#if defined(CTIL_WINDOW_WIN)
		__atomic_store_n(&s->resizes, s->resizes + 1, __ATOMIC_RELEASE);
#else
		s->resizes++;
#endif
		break;
	case CTIL_WIN_EV_CLOSE:
		if (s->flags & CTIL_WIN_CLOSE)
			return 0;
		s->close_ns = ns;
		set_flag(CTIL_WIN_CLOSE, 1);
		break;
	case CTIL_WIN_EV_FOCUS:
		if (!(s->flags & CTIL_WIN_FOCUS) == !arg)
			return 0;
		s->focus_ns = ns;
		set_flag(CTIL_WIN_FOCUS, arg != 0);
		break;
	case CTIL_WIN_EV_MINIMISE:
		if (!(s->flags & CTIL_WIN_MINIMISED) == !arg)
			return 0;
		set_flag(CTIL_WIN_MINIMISED, arg != 0);
		break;
	case CTIL_WIN_EV_MODE:
		if (arg == s->mode || arg > CTIL_WIN_BORDERLESS)
			return 0;
		s->mode = arg;
		break;
	case CTIL_WIN_EV_SCALE:
		if (arg == s->scale_q16 || arg == 0)
			return 0;
		s->scale_q16 = arg;
		s->dpi = (uint32_t)(((uint64_t)arg * 96 + 32768) >> 16);
		s->size = logical_of(s->pixels, arg);
		break;
	case CTIL_WIN_EV_REFRESH:
		if (arg == s->refresh_mhz)
			return 0;
		s->refresh_mhz = arg;
		break;
	default:
		return 0;
	}
	ring_push(kind, arg, ns);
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
		n += (uint32_t)CTIL_N(win_note)(injected.kind[i], injected.arg[i], injected.ns[i] ? injected.ns[i]
								       : CTIL_N(win_now_ns)());
	injected.n = 0;
	return n;
}

uint32_t CTIL_N(host_win_pump)(void)
{
	return CTIL_N(win_pump)();
}

/* ---- the none back end ---- */
#if !defined(CTIL_WINDOW_SDL) && !defined(CTIL_WINDOW_X11) && !defined(CTIL_WINDOW_WIN)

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
static uint32_t windowed_pixels;

int CTIL_N(win_open)(uint32_t width, uint32_t height, uint32_t flags)
{
	(void)width;
	(void)height;
	(void)flags;
	return -1;
}

void CTIL_N(win_close)(void)
{
}

/* the wants applied as a window system that obeys at once would: a mode a MODE and a RESIZE (the display's
 * size, or the windowed size again), a fit a RESIZE, the cursor's flags set, the present mode taken */
static void apply_wants(uint64_t ns)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t m = s->want[CTIL_WIN_WANT_MODE], fit = s->want[CTIL_WIN_WANT_FIT];
	if (s->want_serial == s->applied)
		return;
	s->applied = s->want_serial;
	if (m <= CTIL_WIN_BORDERLESS && m != s->mode) {
		if (s->mode == CTIL_WIN_WINDOWED)
			windowed_pixels = s->pixels;
		CTIL_N(win_note)(CTIL_WIN_EV_MODE, m, ns);
		CTIL_N(win_note)(CTIL_WIN_EV_RESIZE, m == CTIL_WIN_WINDOWED ? windowed_pixels
					: (uint32_t)DISPLAY_W | (uint32_t)DISPLAY_H << 16, ns);
	}
	if (fit && s->mode == CTIL_WIN_WINDOWED) {
		/* a logical size: its pixels at the scale */
		uint64_t w = ((uint64_t)(fit & 0xFFFF) * s->scale_q16 + 32768) >> 16;
		uint64_t h = ((uint64_t)(fit >> 16) * s->scale_q16 + 32768) >> 16;
		CTIL_N(win_note)(CTIL_WIN_EV_RESIZE, (uint32_t)(w & 0xFFFF) | (uint32_t)(h & 0xFFFF) << 16, ns);
		s->want[CTIL_WIN_WANT_FIT] = 0;
	}
	set_flag(CTIL_WIN_CURSOR_HIDDEN, s->want[CTIL_WIN_WANT_CURSOR] & 1);
	set_flag(CTIL_WIN_CURSOR_CAPTURED, s->want[CTIL_WIN_WANT_CURSOR] & 2);
	if (s->want[CTIL_WIN_WANT_PRESENT] <= CTIL_WIN_IMMEDIATE)
		s->present = s->want[CTIL_WIN_WANT_PRESENT];
}

uint32_t CTIL_N(win_pump)(void)
{
	uint32_t head = CTIL_N(win).head;
	CTIL_N(win_note_injected)();
	apply_wants(CTIL_N(win_now_ns)());
	if (CTIL_N(win).title_serial != CTIL_N(win).title_applied)
		CTIL_N(win).title_applied = CTIL_N(win).title_serial;
	return CTIL_N(win).head - head;
}

#if defined(CTIL_WIN_DIRECT)
/* the platform's direct display (window.h): the dos resolute's VBE linear framebuffer */
uint32_t *CTIL_N(win_pic_begin)(uint32_t width, uint32_t height)
{
	return CTIL_N(win_direct_begin)(width, height);
}

int CTIL_N(win_pic_show)(uint32_t width, uint32_t height)
{
	return CTIL_N(win_direct_show)(width, height);
}
#else
uint32_t *CTIL_N(win_pic_begin)(uint32_t width, uint32_t height)
{
	(void)width;
	(void)height;
	return 0;
}

int CTIL_N(win_pic_show)(uint32_t width, uint32_t height)
{
	(void)width;
	(void)height;
	return -1;
}
#endif

void *CTIL_N(win_native)(uint32_t what)
{
	(void)what;
	return 0;
}

int CTIL_N(win_dxgi_hwnd)(void **out)
{
	(void)out;
	return -1;
}

int CTIL_N(win_metal_layer)(void **out)
{
	(void)out;
	return -1;
}

int CTIL_N(win_dmabuf_present)(int fd, uint32_t width, uint32_t height, uint32_t stride, uint32_t fourcc)
{
	(void)fd;
	(void)width;
	(void)height;
	(void)stride;
	(void)fourcc;
	return -1;
}

#endif
