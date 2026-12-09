/* winwlraw.c - the wayland_raw window back end (XSPE_WINDOW_HOST=wayland_raw): the abstract window state (window.h)
 * on a Wayland xdg_toplevel, the wire protocol spoken by us (wlraw.c): no libwayland-client.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Compiled only in a build whose window host is wayland_raw (cmake/window.cmake: CTIL_WINDOW_WAYLAND).
 * [WAYLAND] [XDGSHELL] [PRESTIME] [VIEWPORTER]
 *
 * As winxraw.c does, in issues and completions:
 *   the globals   at the first connect, one round trip (wl_display.get_registry, then wl_display.sync's done):
 *                 wl_compositor (version 4, for damage_buffer), wl_shm, xdg_wm_base, the first wl_output (its
 *                 current mode: the display's size and refresh), and where the compositor has them
 *                 wp_presentation (the vsync stamps) and wp_viewporter (a picture scaled to the window)
 *   the pump      wl_read until the socket has nothing (never a wait), each event noted in place:
 *                 xdg_toplevel.configure RESIZE (a size of 0 the client's: the size kept), its states MODE
 *                 (fullscreen) and FOCUS (activated), then xdg_surface.configure acknowledged; xdg_toplevel.close
 *                 CLOSE; xdg_wm_base.ping answered (a pong, or the compositor says the client hangs);
 *                 wl_buffer.release a picture free; wp_presentation_feedback.presented the vsync stamp (UST,
 *                 MSC); then the wants applied and one wl_flush
 *   a picture     three wl_shm buffers a window, each its own memfd, pool and buffer, XRGB8888 (B G R X in
 *                 memory: CTIL_WIN_PIC_BGRX); shown by attach, damage_buffer and commit, with a presentation
 *                 feedback; scaled to the window by its wp_viewport when the sizes differ; free at its
 *                 wl_buffer.release
 *   the fd        win_native(CTIL_WIN_NATIVE_FD): the connection's fd + 1, for the frame loop's multiplexed wait
 * The round trips: the globals, and a window's first configure at its open (an xdg_surface takes no buffer before
 * it, [XDGSHELL] xdg_surface). None in a frame.
 *
 * Refused, each said once (docs/window.md, "wayland_raw"):
 *   the GPU's own buffers  no linux-dmabuf yet: win_dmabuf_* and win_scanout_* say so; a raw GPU host shows
 *                          through a picture in memory (configure refuses a GPU host that needs more)
 *   Vulkan                 no WSI: VK_KHR_wayland_surface wants libwayland-client's wl_display
 *   FIFO                   a commit replaces the one before it not yet shown: the present mode is mailbox
 *   the cursor             no wl_seat bound: no input, so no cursor to hide or capture
 *   the scale              the buffer scale is 1: a compositor that scales the window scales the picture too
 *
 * The multiplexer (CTIL_WIN_N > 1, docs/window.md "Several screens"): each window is a toplevel of its own on the one
 * connection, with its own surface, pictures, viewport, configure and presentation stamps; the pump, the feedback
 * ring and the globals are shared. A client cannot place a toplevel ([XDGSHELL]): the compositor places them, and
 * win_place is not used. The direct paths are a one-window build's (WL_DIRECT): a multiplexer's windows have pictures
 * in memory only, said. A one-window build pays nothing for the multiplexer: every loop over the windows is of the
 * constant 1.
 *
 * Nothing of the compositor's own is changed: no global is bound that changes another client (no layer shell, no
 * output management, no screen capture); the window is a toplevel as any client's.
 */
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>
#include <sys/mman.h>
#if defined(__linux__)
#include <sys/syscall.h>
#endif

#include "wlraw.c"
#include "window.h"

/* the globals bound (0: not there) */
static uint32_t g_compositor, g_shm, g_wm, g_output, g_presentation, g_viewporter, g_registry;
static uint32_t output_refresh;       /* the output's current refresh, mHz (0 unknown) */
static uint32_t clock_monotonic = 1;  /* wp_presentation.clock_id is CLOCK_MONOTONIC: its stamps are ours */
static uint32_t sync_cb, sync_done;   /* the round trip's wl_callback */
static int connected, opened, failed;
static uint32_t said;                 /* the refusals said once, a bit each */
/* The direct paths (a dma-buf of the GPU's, scanout): a build of one window only (a constant of the build). A
 * multiplexer's windows (CTIL_WIN_N > 1) show through pictures in memory, and the build has none of it. */
#define WL_DIRECT (CTIL_WIN_N == 1)
enum { SAID_FIFO = 1, SAID_CURSOR = 2, SAID_SCALE = 4, SAID_DMABUF = 8, SAID_BUSY = 16 };

/* a window */
static uint32_t surface[CTIL_WIN_N], xsurface[CTIL_WIN_N], toplevel[CTIL_WIN_N], viewport[CTIL_WIN_N];
static uint32_t configured[CTIL_WIN_N];          /* its first configure acknowledged */
static uint32_t pending_serial[CTIL_WIN_N];      /* an xdg_surface.configure to acknowledge (0 none) */
static uint32_t conf_w[CTIL_WIN_N], conf_h[CTIL_WIN_N], conf_states[CTIL_WIN_N];   /* the last toplevel configure */
static uint32_t cur_w[CTIL_WIN_N], cur_h[CTIL_WIN_N];                              /* the window's size */
static uint32_t windowed_w[CTIL_WIN_N], windowed_h[CTIL_WIN_N];
static uint32_t asked_mode[CTIL_WIN_N];

enum { PICS = 3, FEEDBACKS = 8 };
struct pic {
	uint32_t *pix;
	size_t bytes;
	uint32_t w, h;
	uint32_t pool, buffer;
	uint32_t busy;                   /* attached and committed, until its wl_buffer.release */
};
static struct pic pics[CTIL_WIN_N][PICS];
static uint32_t pic_next[CTIL_WIN_N];
/* the presentation feedbacks in flight: their object, their window (one ring of all windows) */
static uint32_t fb_id[FEEDBACKS], fb_win[FEEDBACKS], fb_next;

uint64_t CTIL_N(win_now_ns)(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return (uint64_t)t.tv_sec * 1000000000u + (uint64_t)t.tv_nsec;
}

/* ---- the events ---- */

static int win_of_toplevel(uint32_t id, uint32_t *i)
{
	uint32_t k;
	for (k = 0; k < CTIL_WIN_N; k++)
		if (id && (toplevel[k] == id || xsurface[k] == id)) {
			*i = k;
			return 1;
		}
	return 0;
}

static void toplevel_configured(uint32_t i, uint64_t ns)
{
	uint32_t mode = conf_states[i] & 1u << XDG_TOPLEVEL_STATE_FULLSCREEN ? (asked_mode[i] ? asked_mode[i]
										   : CTIL_WIN_BORDERLESS)
									  : CTIL_WIN_WINDOWED;
	/* a size of 0 is the client's to choose: the one it has */
	if (conf_w[i] && conf_h[i] && (conf_w[i] != cur_w[i] || conf_h[i] != cur_h[i])) {
		cur_w[i] = conf_w[i];
		cur_h[i] = conf_h[i];
	}
	CTIL_N(win_note)(i, CTIL_WIN_EV_RESIZE, cur_w[i] | cur_h[i] << 16, ns);
	CTIL_N(win_note)(i, CTIL_WIN_EV_MODE, mode, ns);
	CTIL_N(win_note)(i, CTIL_WIN_EV_FOCUS, conf_states[i] & 1u << XDG_TOPLEVEL_STATE_ACTIVATED ? 1 : 0, ns);
}

static void wl_on_event(uint32_t id, uint32_t op, const uint32_t *p, uint32_t len)
{
	uint32_t words = len / 4, i, k;
	uint64_t ns = CTIL_N(win_now_ns)();
	if (id == 1) {
		if (op == WL_DISPLAY_ERROR && words >= 3) {
			fprintf(stderr, "window: the compositor refused object %u: error %u: %s\n", p[0], p[1],
				wl_get_str(p + 2, words - 2));
			failed = 1;
		}
		return;                                 /* delete_id: no id is used again (wl_next_id) */
	}
	if (id == g_registry && op == WL_REGISTRY_GLOBAL && words >= 3) {
		const char *name = wl_get_str(p + 1, words - 1);
		uint32_t ver = p[words - 1], want = 0, *slot = NULL;
		uint32_t *q;
		if (!strcmp(name, "wl_compositor") && ver >= 4) {
			slot = &g_compositor;
			want = 4;
		} else if (!strcmp(name, "wl_shm")) {
			slot = &g_shm;
			want = 1;
		} else if (!strcmp(name, "xdg_wm_base")) {
			slot = &g_wm;
			want = 1;
		} else if (!strcmp(name, "wl_output") && ver >= 2 && !g_output) {
			slot = &g_output;
			want = 2;
		} else if (!strcmp(name, "wp_presentation")) {
			slot = &g_presentation;
			want = 1;
		} else if (!strcmp(name, "wp_viewporter")) {
			slot = &g_viewporter;
			want = 1;
		}
		if (!slot || *slot)
			return;
		*slot = wl_next_id();
		/* bind: name, then the new_id of an interface the request does not name: its name, version, id */
		q = wl_req(g_registry, WL_REGISTRY_BIND, 1 + wl_str_words(name) + 2);
		q[0] = p[0];
		q = wl_put_str(q + 1, name);
		q[0] = want;
		q[1] = *slot;
		return;
	}
	if (id == sync_cb && op == WL_CALLBACK_DONE) {
		sync_done = 1;
		return;
	}
	if (id == g_wm && op == XDG_WM_BASE_PING && words >= 1) {
		wl_req(g_wm, XDG_WM_BASE_PONG, 1)[0] = p[0];
		return;
	}
	if (id == g_output && op == WL_OUTPUT_MODE && words >= 4 && (p[0] & WL_OUTPUT_MODE_CURRENT)) {
		/* the display's size (its mode, unscaled) and refresh, mHz */
		CTIL_N(win).display = (p[1] & 0xFFFF) | (p[2] & 0xFFFF) << 16;
		output_refresh = p[3];
		for (i = 0; i < CTIL_WIN_N; i++)
			if (configured[i])
				CTIL_N(win_note)(i, CTIL_WIN_EV_REFRESH, p[3], ns);
		return;
	}
	if (id == g_presentation && op == WP_PRESENTATION_CLOCK_ID && words >= 1) {
		clock_monotonic = p[0] == CLOCK_MONOTONIC;
		return;
	}
	for (k = 0; k < FEEDBACKS; k++)
		if (fb_id[k] == id) {
			/* presented: tv_sec_hi, tv_sec_lo, tv_nsec, refresh, seq_hi, seq_lo, flags; the object is gone after
			   either event [PRESTIME] */
			if (op == WP_PRESENTATION_FEEDBACK_PRESENTED && words >= 7 && clock_monotonic)
				CTIL_N(win_vsync)(fb_win[k], ((uint64_t)p[0] << 32 | p[1]) * 1000000000u + p[2],
						  (uint64_t)p[4] << 32 | p[5]);
			if (op != 0)
				fb_id[k] = 0;                   /* sync_output (0) comes before the last */
			return;
		}
	for (i = 0; i < CTIL_WIN_N; i++)
		for (k = 0; k < PICS; k++)
			if (pics[i][k].buffer == id && op == WL_BUFFER_RELEASE) {
				pics[i][k].busy = 0;
				return;
			}
	if (!win_of_toplevel(id, &i))
		return;
	if (id == toplevel[i] && op == XDG_TOPLEVEL_CONFIGURE && words >= 3) {
		uint32_t n = p[2] / 4, s;
		conf_w[i] = p[0];
		conf_h[i] = p[1];
		conf_states[i] = 0;
		for (s = 0; s < n && 3 + s < words; s++)
			if (p[3 + s] < 32)
				conf_states[i] |= 1u << p[3 + s];
	} else if (id == toplevel[i] && op == XDG_TOPLEVEL_CLOSE) {
		CTIL_N(win_note)(i, CTIL_WIN_EV_CLOSE, 0, ns);
	} else if (id == xsurface[i] && op == XDG_SURFACE_CONFIGURE && words >= 1) {
		/* the configure's end: its toplevel state applied, then acknowledged (with the next commit) */
		pending_serial[i] = p[0] ? p[0] : 1;
		if (configured[i])
			toplevel_configured(i, ns);
	}
}

/* ---- the connection ---- */

/* one round trip: a wl_display.sync, and the events until its done -> 0, or -1 */
static int round_trip(void)
{
	uint64_t until = CTIL_N(win_now_ns)() + 1000000000u;
	sync_cb = wl_next_id();
	sync_done = 0;
	wl_req(1, WL_DISPLAY_SYNC, 1)[0] = sync_cb;
	if (wl_flush())
		return -1;
	while (!sync_done && !failed && !WL.lost && CTIL_N(win_now_ns)() < until)
		wl_read_wait(100);
	return sync_done && !failed ? 0 : -1;
}

static int connect_once(void)
{
	if (connected)
		return 0;
	if (failed)
		return -1;
	if (wl_connect()) {
		failed = 1;
		return -1;
	}
	g_compositor = g_shm = g_wm = g_output = g_presentation = g_viewporter = 0;
	g_registry = wl_next_id();
	wl_req(1, WL_DISPLAY_GET_REGISTRY, 1)[0] = g_registry;
	/* the globals, then their binds' first events (the output's mode, the presentation's clock) */
	if (round_trip() || round_trip() || !g_compositor || !g_shm || !g_wm) {
		fprintf(stderr, "window: the Wayland compositor has no %s\n", !g_compositor ? "wl_compositor 4"
			: !g_shm ? "wl_shm" : !g_wm ? "xdg_wm_base" : "answer");
		wl_disconnect();
		failed = 1;
		return -1;
	}
	connected = 1;
	return 0;
}

static void disconnect(void)
{
	wl_disconnect();
	connected = 0;
	CTIL_N(win).display = 0;
}

int CTIL_N(win_available)(void)
{
	const char *d = getenv("WAYLAND_DISPLAY"), *s = getenv("WAYLAND_SOCKET");
	if (connected)
		return 1;   /* WAYLAND_SOCKET is unset once taken */
	return ((d && *d) || (s && *s)) && connect_once() == 0;
}

/* ---- the windows ---- */

int CTIL_N(win_open)(uint32_t w, uint32_t width, uint32_t height, uint32_t flags)
{
	uint32_t i = CTIL_WIN_I(w), *q;
	uint64_t ns, until;
	if (toplevel[i])
		return 0;
	if (!CTIL_N(win_available)()) {
		fprintf(stderr, "window: no Wayland compositor (WAYLAND_DISPLAY: %s)\n",
			getenv("WAYLAND_DISPLAY") ? getenv("WAYLAND_DISPLAY") : "unset");
		return -1;
	}
	if (width == 0 || height == 0 || width > 0x7FFF || height > 0x7FFF) {
		width = 640;
		height = 480;
	}
	surface[i] = wl_next_id();
	wl_req(g_compositor, WL_COMPOSITOR_CREATE_SURFACE, 1)[0] = surface[i];
	xsurface[i] = wl_next_id();
	q = wl_req(g_wm, XDG_WM_BASE_GET_XDG_SURFACE, 2);
	q[0] = xsurface[i];
	q[1] = surface[i];
	toplevel[i] = wl_next_id();
	wl_req(xsurface[i], XDG_SURFACE_GET_TOPLEVEL, 1)[0] = toplevel[i];
	q = wl_req(toplevel[i], XDG_TOPLEVEL_SET_APP_ID, wl_str_words("xspe"));
	wl_put_str(q, "xspe");
	if (g_viewporter) {
		viewport[i] = wl_next_id();
		q = wl_req(g_viewporter, WP_VIEWPORTER_GET_VIEWPORT, 2);
		q[0] = viewport[i];
		q[1] = surface[i];
	}
	asked_mode[i] = 0;
	if (flags & CTIL_WIN_OPEN_FULLSCREEN) {
		asked_mode[i] = CTIL_WIN_BORDERLESS;
		wl_req(toplevel[i], XDG_TOPLEVEL_SET_FULLSCREEN, 1)[0] = 0;   /* the output: the compositor's choice */
	}
	cur_w[i] = windowed_w[i] = width;
	cur_h[i] = windowed_h[i] = height;
	conf_w[i] = conf_h[i] = conf_states[i] = 0;
	configured[i] = pending_serial[i] = 0;
	wl_req(surface[i], WL_SURFACE_COMMIT, 0);           /* the first commit, with no buffer: a configure comes */
	wl_flush();
	until = CTIL_N(win_now_ns)() + 1000000000u;
	while (!pending_serial[i] && !failed && !WL.lost && CTIL_N(win_now_ns)() < until)
		wl_read_wait(100);
	if (!pending_serial[i]) {
		fprintf(stderr, "window: the compositor sent no configure for the new window\n");
		CTIL_N(win_close)(i);
		return -1;
	}
	CTIL_N(win_reset)(i);
	CTIL_N(win_store32)(&CTIL_N(win).flags[i], CTIL_N(win).flags[i] | CTIL_WIN_OPEN);
	ns = CTIL_N(win_now_ns)();
	configured[i] = 1;
	toplevel_configured(i, ns);
	CTIL_N(win_note)(i, CTIL_WIN_EV_REFRESH, output_refresh, ns);
	opened++;
	return 0;
}

static void pic_free(uint32_t i, uint32_t k)
{
	struct pic *p = &pics[i][k];
	if (!p->pix)
		return;
	/* the buffer's storage the compositor's until its release; a destroyed buffer it never reads again */
	wl_req(p->buffer, WL_BUFFER_DESTROY, 0);
	wl_req(p->pool, WL_SHM_POOL_DESTROY, 0);
	munmap(p->pix, p->bytes);
	memset(p, 0, sizeof *p);
}

void CTIL_N(win_close)(uint32_t w)
{
	uint32_t i = CTIL_WIN_I(w), k;
	if (!toplevel[i])
		return;
	for (k = 0; k < PICS; k++)
		pic_free(i, k);
	for (k = 0; k < FEEDBACKS; k++)
		if (fb_id[k] && fb_win[k] == i)
			fb_id[k] = 0;
	if (viewport[i])
		wl_req(viewport[i], WP_VIEWPORT_DESTROY, 0);
	wl_req(toplevel[i], XDG_TOPLEVEL_DESTROY, 0);
	wl_req(xsurface[i], XDG_SURFACE_DESTROY, 0);
	wl_req(surface[i], WL_SURFACE_DESTROY, 0);
	surface[i] = xsurface[i] = toplevel[i] = viewport[i] = 0;
	CTIL_N(win_store32)(&CTIL_N(win).flags[i], CTIL_N(win).flags[i] & ~(uint32_t)CTIL_WIN_OPEN);
	if (configured[i]) {
		configured[i] = 0;
		if (--opened == 0) {
			wl_flush();
			disconnect();
			return;
		}
	}
	wl_flush();
}

static void set_title(uint32_t i, const char *t)
{
	uint32_t *q = wl_req(toplevel[i], XDG_TOPLEVEL_SET_TITLE, wl_str_words(t));
	wl_put_str(q, t);
}

static void apply_wants(uint32_t i)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t m = s->want[CTIL_WIN_WANT_MODE][i], c = s->want[CTIL_WIN_WANT_CURSOR][i];
	uint32_t f = s->want[CTIL_WIN_WANT_FIT][i], pm = s->want[CTIL_WIN_WANT_PRESENT][i];
	uint64_t ns = CTIL_N(win_now_ns)();
	if (m <= CTIL_WIN_BORDERLESS && m != s->mode[i]) {
		if (s->mode[i] == CTIL_WIN_WINDOWED) {
			windowed_w[i] = cur_w[i];
			windowed_h[i] = cur_h[i];
		}
		asked_mode[i] = m;
		if (m != CTIL_WIN_WINDOWED) {
			wl_req(toplevel[i], XDG_TOPLEVEL_SET_FULLSCREEN, 1)[0] = 0;
		} else {
			wl_req(toplevel[i], XDG_TOPLEVEL_UNSET_FULLSCREEN, 0);
			/* the size before, where the compositor leaves it to the client (a configure of 0 x 0) */
			cur_w[i] = windowed_w[i];
			cur_h[i] = windowed_h[i];
		}
	}
	if (f && s->mode[i] == CTIL_WIN_WINDOWED) {
		/* a floating toplevel's size is the client's: the next pictures are shown at it */
		uint32_t d = s->display, dw = d & 0xFFFF, dh = d >> 16;
		uint64_t w = f & 0xFFFF, h = f >> 16;
		if (dw && dh && (w > dw || h > dh)) {
			if (w * dh > h * dw) {
				h = h * dw / w;
				w = dw;
			} else {
				w = w * dh / h;
				h = dh;
			}
		}
		cur_w[i] = w ? (uint32_t)w : 1;
		cur_h[i] = h ? (uint32_t)h : 1;
		s->want[CTIL_WIN_WANT_FIT][i] = 0;
		CTIL_N(win_note)(i, CTIL_WIN_EV_RESIZE, cur_w[i] | cur_h[i] << 16, ns);
	}
	if (c && !(said & SAID_CURSOR)) {
		said |= SAID_CURSOR;
		fprintf(stderr, "window: wayland_raw binds no wl_seat: the cursor is not hidden or captured\n");
	}
	if (pm <= CTIL_WIN_IMMEDIATE) {
		/* a commit replaces the one not yet shown: mailbox, whatever is asked */
		if (pm != CTIL_WIN_MAILBOX && !(said & SAID_FIFO)) {
			said |= SAID_FIFO;
			fprintf(stderr, "window: wayland_raw shows as mailbox (a commit replaces the one not yet shown)\n");
		}
		s->present[i] = CTIL_WIN_MAILBOX;
	}
}

uint32_t CTIL_N(win_pump)(void)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t head = s->head, i;
	CTIL_N(win_note_injected)();
	if (!connected || !opened)
		return s->head - head;
	wl_flush();
	wl_read();
	if (WL.lost || failed) {
		/* the compositor gone, or it refused us: every window closed */
		for (i = 0; i < CTIL_WIN_N; i++)
			if (toplevel[i])
				CTIL_N(win_note)(i, CTIL_WIN_EV_CLOSE, 0, CTIL_N(win_now_ns)());
		return s->head - head;
	}
	if (s->want_serial != s->applied) {
		s->applied = s->want_serial;
		for (i = 0; i < CTIL_WIN_N; i++)
			if (toplevel[i])
				apply_wants(i);
	}
	for (i = 0; i < CTIL_WIN_N; i++) {
		if (toplevel[i] && s->title_serial[i] != s->title_applied[i]) {
			s->title_applied[i] = s->title_serial[i];
			set_title(i, s->title[i]);
		}
		if (configured[i] && pending_serial[i]) {
			/* a configure no picture has shown yet: acknowledged, with a commit of what the surface has */
			wl_req(xsurface[i], XDG_SURFACE_ACK_CONFIGURE, 1)[0] = pending_serial[i];
			pending_serial[i] = 0;
			wl_req(surface[i], WL_SURFACE_COMMIT, 0);
		}
	}
	wl_flush();
	return s->head - head;
}

/* ---- pictures ---- */

/* a file of BYTES in memory, unnamed -> its fd, or -1 */
static int anon_file(size_t bytes)
{
	int fd = -1;
#if defined(__linux__) && defined(SYS_memfd_create)
	fd = (int)syscall(SYS_memfd_create, "xspe-wl", 1u /* MFD_CLOEXEC */);
#endif
	if (fd < 0) {
		char name[64];
		snprintf(name, sizeof name, "/xspe-wl-%ld-%lu", (long)getpid(), (unsigned long)CTIL_N(win_now_ns)());
		fd = shm_open(name, O_RDWR | O_CREAT | O_EXCL, 0600);
		if (fd >= 0)
			shm_unlink(name);
	}
	if (fd >= 0 && ftruncate(fd, (off_t)bytes) < 0) {
		close(fd);
		fd = -1;
	}
	return fd;
}

static int pic_make(struct pic *p, uint32_t width, uint32_t height)
{
	size_t bytes = (size_t)width * height * 4;
	uint32_t *q;
	void *m;
	int fd = anon_file(bytes);
	if (fd < 0)
		return -1;
	m = mmap(NULL, bytes, PROT_READ | PROT_WRITE, MAP_SHARED, fd, 0);
	if (m == MAP_FAILED) {
		close(fd);
		return -1;
	}
	p->pool = wl_next_id();
	q = wl_req(g_shm, WL_SHM_CREATE_POOL, 2);           /* new_id, the fd out of band, size */
	q[0] = p->pool;
	q[1] = (uint32_t)bytes;
	wl_put_fd(fd);
	close(fd);
	p->buffer = wl_next_id();
	q = wl_req(p->pool, WL_SHM_POOL_CREATE_BUFFER, 6);  /* new_id, offset, width, height, stride, format */
	q[0] = p->buffer;
	q[1] = 0;
	q[2] = width;
	q[3] = height;
	q[4] = width * 4;
	q[5] = WL_SHM_FORMAT_XRGB8888;
	p->pix = m;
	p->bytes = bytes;
	p->w = width;
	p->h = height;
	p->busy = 0;
	return 0;
}

uint32_t *CTIL_N(win_pic_begin)(uint32_t w, uint32_t width, uint32_t height)
{
	uint32_t i = CTIL_WIN_I(w), k, n;
	struct pic *p;
	if (!toplevel[i] || !configured[i] || width == 0 || height == 0 || width > 0x7FFF || height > 0x7FFF)
		return NULL;
	wl_read();
	/* the next free one; when all three are the compositor's, its release waited for (1 s at most) */
	for (n = 0, k = pic_next[i]; n < PICS && pics[i][k].busy; n++)
		k = (k + 1) % PICS;
	if (n == PICS) {
		uint64_t until = CTIL_N(win_now_ns)() + 1000000000u;
		k = pic_next[i];
		wl_flush();
		while (pics[i][k].busy && !WL.lost && CTIL_N(win_now_ns)() < until)
			wl_read_wait(100);
		if (pics[i][k].busy) {
			if (!(said & SAID_BUSY)) {
				said |= SAID_BUSY;
				fprintf(stderr, "window: the compositor keeps every buffer: a new one is made\n");
			}
			pic_free(i, k);     /* destroyed, not reused: the compositor may still read it */
		}
	}
	p = &pics[i][k];
	pic_next[i] = k;
	if (p->pix && (p->w != width || p->h != height))
		pic_free(i, k);
	if (!p->pix && pic_make(p, width, height)) {
		fprintf(stderr, "window: no wl_shm buffer of %ux%u\n", width, height);
		return NULL;
	}
	return p->pix;
}

int CTIL_N(win_pic_show)(uint32_t w, uint32_t width, uint32_t height)
{
	uint32_t i = CTIL_WIN_I(w), k = pic_next[i], *q;
	uint32_t ww = cur_w[i], wh = cur_h[i];
	struct pic *p = &pics[i][k];
	if (!toplevel[i] || !p->pix || p->w != width || p->h != height)
		return -1;
	if (pending_serial[i]) {
		wl_req(xsurface[i], XDG_SURFACE_ACK_CONFIGURE, 1)[0] = pending_serial[i];
		pending_serial[i] = 0;
	}
	q = wl_req(surface[i], WL_SURFACE_ATTACH, 3);
	q[0] = p->buffer;
	q[1] = q[2] = 0;
	q = wl_req(surface[i], WL_SURFACE_DAMAGE_BUFFER, 4);
	q[0] = q[1] = 0;
	q[2] = width;
	q[3] = height;
	if (viewport[i]) {
		/* the window's size; the buffer's own when they are the same (the viewport's destination unset) */
		q = wl_req(viewport[i], WP_VIEWPORT_SET_DESTINATION, 2);
		q[0] = ww != width || wh != height ? ww : (uint32_t)-1;
		q[1] = ww != width || wh != height ? wh : (uint32_t)-1;
	} else if ((ww != width || wh != height) && !(said & SAID_SCALE)) {
		said |= SAID_SCALE;
		fprintf(stderr, "window: no wp_viewporter: a picture of %ux%u is shown unscaled in a window of %ux%u\n",
			width, height, ww, wh);
	}
	if (g_presentation) {
		uint32_t f = fb_next;
		if (fb_id[f])
			fb_id[f] = 0;   /* its events, when they come, find no slot and are dropped */
		fb_id[f] = wl_next_id();
		fb_win[f] = i;
		q = wl_req(g_presentation, WP_PRESENTATION_FEEDBACK, 2);
		q[0] = surface[i];
		q[1] = fb_id[f];
		fb_next = (f + 1) % FEEDBACKS;
	}
	wl_req(surface[i], WL_SURFACE_COMMIT, 0);
	p->busy = 1;
	pic_next[i] = (k + 1) % PICS;
	wl_flush();
	return WL.lost ? -1 : 0;
}

void *CTIL_N(win_native)(uint32_t w, uint32_t what)
{
	(void)w;
	switch (what) {
	case CTIL_WIN_NATIVE_FD: return connected && WL.fd >= 0 ? (void *)(intptr_t)(WL.fd + 1) : NULL;
	default: return NULL;
	}
}

#ifndef CTIL_WINDOW_NO_VULKAN
#include <vulkan/vulkan.h>
/* no surface: VK_KHR_wayland_surface takes libwayland-client's wl_display and wl_surface */
const char *const *CTIL_N(win_vk_extensions)(uint32_t *count)
{
	*count = 0;
	return NULL;
}
int CTIL_N(win_vk_surface)(uint32_t w, VkInstance instance, VkSurfaceKHR *surface_out)
{
	(void)w;
	(void)instance;
	(void)surface_out;
	fprintf(stderr, "window: wayland_raw has no Vulkan surface (no WSI: VK_KHR_wayland_surface wants "
		"libwayland-client)\n");
	return -1;
}
#endif

/* ---- the GPU's own buffers: not yet (linux-dmabuf is a later step) ---- */
static int no_dmabuf(void)
{
	if (!(said & SAID_DMABUF)) {
		said |= SAID_DMABUF;
		if (WL_DIRECT)
			fprintf(stderr, "window: wayland_raw shows no dma-buf yet (no zwp_linux_dmabuf_v1): a picture in "
				"memory only\n");
		else
			fprintf(stderr, "window: wayland_raw shows a multiplexer's %u windows through pictures in memory: "
				"no dma-buf or direct scanout for them yet\n", (unsigned)CTIL_WIN_N);
	}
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
	return no_dmabuf();
}
int CTIL_N(win_dmabuf_show)(uint32_t w, uint32_t i, int acquire_fence_fd)
{
	(void)w;
	(void)i;
	if (acquire_fence_fd >= 0)
		close(acquire_fence_fd);  /* the back end's to close, refused or not (window.h) */
	return no_dmabuf();
}
int CTIL_N(win_dmabuf_idle)(uint32_t w, uint32_t i)
{
	(void)w;
	(void)i;
	return 1;
}
int CTIL_N(win_dmabuf_present)(uint32_t w, int fd, uint32_t width, uint32_t height, uint32_t stride, uint32_t fourcc)
{
	(void)w;
	(void)fd;
	(void)width;
	(void)height;
	(void)stride;
	(void)fourcc;
	return no_dmabuf();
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
	return no_dmabuf();
}
int CTIL_N(win_scanout_show)(uint32_t w, uint32_t i, int acquire_fence_fd)
{
	(void)w;
	(void)i;
	if (acquire_fence_fd >= 0)
		close(acquire_fence_fd);
	return no_dmabuf();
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
