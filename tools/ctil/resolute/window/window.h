/* window.h - the window resolute: the abstract window state (src/lib/window.lisp, docs/window.md), read in place.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * One back end a build (XSPE_WINDOW_HOST, cmake/switch.cmake), chosen when the kit is built and never at run time:
 * CTIL_WINDOW_SDL winsdl.c, CTIL_WINDOW_X11 winx11.c, CTIL_WINDOW_WIN winwin.c, else none (window.c's own). Only
 * that back end's file is compiled; the GPU host's device layer (vulkan/present.c, screen/screen.c) and the input
 * back end (tools/ctil/resolute/hid) call it with no indirection.
 *
 * The state is a structure the back end writes and everything else reads in place: the description's reads are
 * the inline loads below (host-win-get, host-win-stamp, the ring's), its writes inline stores into the WANT
 * fields (host-win-want, host-win-title), which the next pump applies with the window system's calls. The pump
 * (host-win-pump, CTIL_N(win_pump)) is the one call: it drains the window system without waiting, updates the
 * state through window.c's transitions (win_note) and hands what it does not use to the input back end.
 *
 * The event ring: CTIL_WIN_RING entries (kind, arg, the host's monotonic nanoseconds), HEAD counting every event
 * ever noted. A reader keeps its own count, reads entries HEAD - its count back, and knows it lost the oldest when
 * that is more than CTIL_WIN_RING. On the win back end the pump thread writes the ring and HEAD is stored with
 * release order, read with acquire order: an entry is whole before HEAD counts it.
 */
#ifndef CTIL_WINDOW_H
#define CTIL_WINDOW_H

#include <stdint.h>

#include "ctilrt.h"

enum {
	CTIL_WIN_RING = 64,
	CTIL_WIN_TITLE = 384,

	/* host-win-get's WHAT (src/lib/window.lisp: win-flags ...) */
	CTIL_WIN_GET_FLAGS = 0, CTIL_WIN_GET_SIZE = 1, CTIL_WIN_GET_PIXELS = 2, CTIL_WIN_GET_SCALE = 3,
	CTIL_WIN_GET_DPI = 4, CTIL_WIN_GET_REFRESH = 5, CTIL_WIN_GET_MODE = 6, CTIL_WIN_GET_PRESENT = 7,
	CTIL_WIN_GET_RESIZES = 8, CTIL_WIN_GET_HEAD = 9, CTIL_WIN_GET_HOST = 10,

	/* the flags */
	CTIL_WIN_OPEN = 1, CTIL_WIN_FOCUS = 2, CTIL_WIN_MINIMISED = 4, CTIL_WIN_CLOSE = 8, CTIL_WIN_OFFSCREEN = 16,
	CTIL_WIN_CURSOR_HIDDEN = 32, CTIL_WIN_CURSOR_CAPTURED = 64,

	/* the modes */
	CTIL_WIN_WINDOWED = 0, CTIL_WIN_FULLSCREEN = 1, CTIL_WIN_BORDERLESS = 2,

	/* the present modes (the GPU host's swapchain, the picture's show): wait for the display's refresh with a
	   queue, with the newest only, or not at all */
	CTIL_WIN_FIFO = 0, CTIL_WIN_MAILBOX = 1, CTIL_WIN_IMMEDIATE = 2,

	/* the event kinds; ARG: RESIZE the pixels, w | h << 16; FOCUS and MINIMISE 0 or 1; MODE the mode; SCALE the
	   scale (q16); REFRESH mHz */
	CTIL_WIN_EV_RESIZE = 1, CTIL_WIN_EV_CLOSE = 2, CTIL_WIN_EV_FOCUS = 3, CTIL_WIN_EV_MINIMISE = 4,
	CTIL_WIN_EV_MODE = 5, CTIL_WIN_EV_SCALE = 6, CTIL_WIN_EV_REFRESH = 7,

	/* host-win-want's WHAT: the mode, the present mode, the cursor (1 hidden, 2 captured: relative motion), a
	   logical size to fit (w | h << 16: that size, or the largest of its shape the display takes) */
	CTIL_WIN_WANT_MODE = 0, CTIL_WIN_WANT_PRESENT = 1, CTIL_WIN_WANT_CURSOR = 2, CTIL_WIN_WANT_FIT = 3,

	/* host-win-stamp's WHAT */
	CTIL_WIN_STAMP_CLOSE = 0, CTIL_WIN_STAMP_RESIZE = 1, CTIL_WIN_STAMP_FOCUS = 2,

	/* win_open's flags */
	CTIL_WIN_OPEN_FULLSCREEN = 1, CTIL_WIN_OPEN_VULKAN = 2, CTIL_WIN_OPEN_PICTURE = 4, CTIL_WIN_OPEN_METAL = 8,

	/* the back ends, host-win-get 10 */
	CTIL_WIN_HOST_NONE = 0, CTIL_WIN_HOST_SDL = 1, CTIL_WIN_HOST_X11 = 2, CTIL_WIN_HOST_WIN = 3
};

#if defined(CTIL_WINDOW_SDL)
#define CTIL_WIN_HOST CTIL_WIN_HOST_SDL
#elif defined(CTIL_WINDOW_X11)
#define CTIL_WIN_HOST CTIL_WIN_HOST_X11
#elif defined(CTIL_WINDOW_WIN)
#define CTIL_WIN_HOST CTIL_WIN_HOST_WIN
#else
#define CTIL_WIN_HOST CTIL_WIN_HOST_NONE
#endif

/* A picture in memory (the screen resolute's, a GPU host with no window of its own: XSPE_GPU=sw ...) is stored in
 * the back end's own memory in the back end's pixel order, fixed at build time: B G R X bytes (X11's 24-bit
 * TrueColor and a Win32 DIB on a little-endian host) or R G B A (SDL's RGBA32 texture, the none back end's, read
 * back for a shot). CTIL_WIN_PIC_BGRX says which; CTIL_WIN_PIC(c) turns the description's R-low pixel into it,
 * one shuffle at the store, no pass of its own. */
#if defined(CTIL_WINDOW_X11) || defined(CTIL_WINDOW_WIN)
#define CTIL_WIN_PIC_BGRX 1
#define CTIL_WIN_PIC(c) (((c) & 0xFF00FF00u) | ((c) & 0xFFu) << 16 | ((c) >> 16 & 0xFFu))
#else
#define CTIL_WIN_PIC_BGRX 0
#define CTIL_WIN_PIC(c) (c)
#endif

struct ctil_window_state {
	/* what the window is: the back end's (through win_note) */
	uint32_t flags, mode, size, pixels, scale_q16, dpi, refresh_mhz, present, resizes;
	uint64_t close_ns, resize_ns, focus_ns;
	uint32_t head;
	uint8_t kind[CTIL_WIN_RING];
	uint32_t arg[CTIL_WIN_RING];
	uint64_t ns[CTIL_WIN_RING];
	/* what the run wants: the description's and the device layer's, applied at the next pump. WANT_SERIAL counts
	   the stores, APPLIED the serial the pump last applied: one compare a pump when nothing changed */
	uint32_t want[4];
	uint32_t want_serial, applied;
	char title[CTIL_WIN_TITLE];
	uint32_t title_n, title_serial, title_applied;
};
extern struct ctil_window_state CTIL_N(win);

/* ---- the description's side (src/lib/window.lisp's defhosts) ---- */

static inline uint32_t CTIL_N(win_load32)(const uint32_t *p)
{
#if defined(CTIL_WINDOW_WIN)
	return __atomic_load_n(p, __ATOMIC_ACQUIRE);
#else
	return *p;
#endif
}

/* the state's WHAT (CTIL_WIN_GET_*) */
static inline uint32_t CTIL_N(host_win_get)(uint32_t what)
{
	struct ctil_window_state *s = &CTIL_N(win);
	switch (what) {
	case CTIL_WIN_GET_FLAGS: return CTIL_N(win_load32)(&s->flags);
	case CTIL_WIN_GET_SIZE: return s->size;
	case CTIL_WIN_GET_PIXELS: return s->pixels;
	case CTIL_WIN_GET_SCALE: return s->scale_q16;
	case CTIL_WIN_GET_DPI: return s->dpi;
	case CTIL_WIN_GET_REFRESH: return s->refresh_mhz;
	case CTIL_WIN_GET_MODE: return s->mode;
	case CTIL_WIN_GET_PRESENT: return s->present;
	case CTIL_WIN_GET_RESIZES: return CTIL_N(win_load32)(&s->resizes);
	case CTIL_WIN_GET_HEAD: return CTIL_N(win_load32)(&s->head);
	case CTIL_WIN_GET_HOST: return CTIL_WIN_HOST;
	default: return 0;
	}
}

/* the stamp of the last close, resize or focus change (CTIL_WIN_STAMP_*), 0 for none */
static inline uint64_t CTIL_N(host_win_stamp)(uint32_t what)
{
	struct ctil_window_state *s = &CTIL_N(win);
	return what == CTIL_WIN_STAMP_CLOSE ? s->close_ns : what == CTIL_WIN_STAMP_RESIZE ? s->resize_ns
	     : what == CTIL_WIN_STAMP_FOCUS ? s->focus_ns : 0;
}

/* the back end's monotonic clock now, nanoseconds (its stamps') */
uint64_t CTIL_N(win_now_ns)(void);
static inline uint64_t CTIL_N(host_win_now)(void) { return CTIL_N(win_now_ns)(); }

/* the ring's event number I (counted from the first, its entry I mod CTIL_WIN_RING) */
static inline uint32_t CTIL_N(host_win_ring_kind)(uint32_t i) { return CTIL_N(win).kind[i % CTIL_WIN_RING]; }
static inline uint32_t CTIL_N(host_win_ring_arg)(uint32_t i) { return CTIL_N(win).arg[i % CTIL_WIN_RING]; }
static inline uint64_t CTIL_N(host_win_ring_ns)(uint32_t i) { return CTIL_N(win).ns[i % CTIL_WIN_RING]; }

/* WHAT (CTIL_WIN_WANT_*) is VALUE from the next pump on */
static inline void CTIL_N(host_win_want)(uint32_t what, uint32_t value)
{
	struct ctil_window_state *s = &CTIL_N(win);
	if (what < 4 && s->want[what] != value) {
		s->want[what] = value;
#if defined(CTIL_WINDOW_WIN)
		__atomic_store_n(&s->want_serial, s->want_serial + 1, __ATOMIC_RELEASE);
#else
		s->want_serial++;
#endif
	}
}

/* the title, a character a call: 0 ends it, and the next pump gives it to the window */
static inline void CTIL_N(host_win_title)(uint32_t c)
{
	struct ctil_window_state *s = &CTIL_N(win);
	if (c) {
		if (s->title_n + 1 < CTIL_WIN_TITLE)
			s->title[s->title_n++] = (char)c;
		return;
	}
	s->title[s->title_n] = 0;
	s->title_n = 0;
#if defined(CTIL_WINDOW_WIN)
	__atomic_store_n(&s->title_serial, s->title_serial + 1, __ATOMIC_RELEASE);
#else
	s->title_serial++;
#endif
}

/* the window system's events now, without waiting -> the events noted (window.c, the back end) */
uint32_t CTIL_N(host_win_pump)(void);

/* a window system's event, as a test or a script makes one (the none back end's only events; every back end
   takes them, noted at the next pump) */
void CTIL_N(host_win_inject)(uint32_t kind, uint32_t arg, uint64_t ns);

/* ---- the back end's side ---- */

/* the transitions (window.c): the back end's events into the state, with their stamps; a change is a ring entry,
   an event that changes nothing (a ConfigureNotify of a move) none -> 1 when noted */
int CTIL_N(win_note)(uint32_t kind, uint32_t arg, uint64_t ns);
/* the state as a window just opened, before its first event: the window's part 0 (scale 1, 96 DPI), the ring
   empty; the wants and the title kept (a run may say them before the window opens) */
void CTIL_N(win_reset)(void);
/* the injected events (host_win_inject) noted, in order -> how many changed the state; each back end's pump
   calls it first */
uint32_t CTIL_N(win_note_injected)(void);
/* the back end's monotonic clock, nanoseconds: its stamps' and the input back end's (hidb_now) */
uint64_t CTIL_N(win_now_ns)(void);

/* 1 when a display is there (a window makes sense) */
int CTIL_N(win_available)(void);
/* a window of WIDTH x HEIGHT (logical), with FLAGS (CTIL_WIN_OPEN_*) -> 0, or -1 said */
int CTIL_N(win_open)(uint32_t width, uint32_t height, uint32_t flags);
void CTIL_N(win_close)(void);
/* the window system's events, without waiting; the wants applied -> the events noted */
uint32_t CTIL_N(win_pump)(void);

/* a picture in memory: the back end's memory for the next picture of WIDTH x HEIGHT, rows packed, in its pixel
   order (CTIL_WIN_PIC) -> its pixels, or NULL (too large, no memory); then shown -> 0, or -1. A back end that
   cannot show one (no window) gives NULL; the screen resolute then keeps its own */
uint32_t *CTIL_N(win_pic_begin)(uint32_t width, uint32_t height);
int CTIL_N(win_pic_show)(uint32_t width, uint32_t height);

/* the window's native objects for a device layer or an input back end that needs them: WHAT 1 the XCB connection,
   2 the XCB window, 3 the root window, 4 the HWND, 5 the HINSTANCE, 6 the SDL_Window -> the object, or NULL where
   the back end has none */
enum { CTIL_WIN_NATIVE_XCB = 1, CTIL_WIN_NATIVE_XCB_WINDOW = 2, CTIL_WIN_NATIVE_XCB_ROOT = 3,
       CTIL_WIN_NATIVE_HWND = 4, CTIL_WIN_NATIVE_HINSTANCE = 5, CTIL_WIN_NATIVE_SDL = 6 };
void *CTIL_N(win_native)(uint32_t what);

#ifdef VK_VERSION_1_0
/* the instance extensions a surface of the window needs (VK_KHR_surface and the platform's) */
const char *const *CTIL_N(win_vk_extensions)(uint32_t *count);
/* the window's surface -> 0, or -1 said */
int CTIL_N(win_vk_surface)(VkInstance instance, VkSurfaceKHR *surface);
#endif

/* The other GPU hosts' hooks, declared for each back end, refused where not done (docs/window.md, "GPU hosts"):
 * a DXGI swapchain's window (dx12, XSPE_WINDOW_HOST=win), Metal's CAMetalLayer (sdl), a raw GPU's dma-buf scanned
 * out by the window system (i915) -> 0 with *OUT set, or -1 said */
int CTIL_N(win_dxgi_hwnd)(void **out);
int CTIL_N(win_metal_layer)(void **out);
int CTIL_N(win_dmabuf_present)(int fd, uint32_t width, uint32_t height, uint32_t stride, uint32_t fourcc);

#endif
