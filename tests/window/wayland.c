/* wayland.c - the wayland_raw window back end (winwlraw.c) against a Wayland server of the test's own
 * (tests/window/wayland.cmake): never the session's compositor.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The server is a child process on one end of a socketpair; the back end gets the other end as WAYLAND_SOCKET, so
 * no socket path is looked up and WAYLAND_DISPLAY is not read. The server speaks the protocol's server side for
 * what the back end binds ([WAYLAND] wayland.xml, [XDGSHELL], [PRESTIME], [VIEWPORTER]), and checks each request
 * as a compositor would: a buffer committed before the configure is acknowledged is a protocol error, a buffer's
 * pixels are read from the pool's memfd. It answers each commit with the previous buffer's release and a
 * presentation feedback (presented, CLOCK_MONOTONIC).
 *
 * What it checks:
 *   open        OPEN, the size asked, FOCUS (activated), the display's size and refresh from wl_output's mode
 *   ping        an xdg_wm_base.ping answered by its pong
 *   picture     two pictures of 320x240 committed: the server reads the test's pattern back, XRGB8888
 *   vsync       the presented feedback's stamp and sequence in the state (UST, MSC)
 *   fit         a logical 400x300 wanted -> the window at 400x300; a picture of 320x240 scaled to it by the
 *               viewport (the server sees the destination)
 *   full screen wanted -> set_fullscreen; the server's configure of 1920x1080 with the fullscreen state -> MODE
 *               and the size; windowed -> unset_fullscreen, the size before
 *   title       the title given to set_title
 *   close       the server's xdg_toplevel.close -> CLOSE, with its stamp
 *   refusals    a server with no xdg_wm_base: no window (win_available 0, said); a dma-buf refused, said
 * Exit 0 when the back end's checks and the server's pass.
 */
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif
#include <errno.h>
#include <poll.h>
#include <signal.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

#include "window.h"

/* the platform's clock (unix.c's): window.c's none back end reads it */
uint64_t CTIL_N(host_real_usec)(void) { return 1; }

static int failed;
#define CHECK(c, ...) do { if (!(c)) { printf("FAIL %s:%d: ", __FILE__, __LINE__); printf(__VA_ARGS__); \
	printf("\n"); fflush(stdout); failed++; } } while (0)

static uint64_t now_ns(void)
{
	struct timespec t;
	clock_gettime(CLOCK_MONOTONIC, &t);
	return (uint64_t)t.tv_sec * 1000000000u + (uint64_t)t.tv_nsec;
}

static void sleep_ms(int ms)
{
	struct timespec t = { 0, ms * 1000000L };
	nanosleep(&t, NULL);
}

static uint32_t pattern(uint32_t x, uint32_t y, uint32_t k)
{
	/* the description's R-low pixel */
	return ((x * 7 + k * 40) & 0xFF) | ((y * 5) & 0xFF) << 8 | ((x ^ y) & 0xFF) << 16 | 0xFF000000u;
}

/* ======================================== the server ======================================== */

enum { T_NONE, T_DISPLAY, T_REGISTRY, T_CALLBACK, T_COMPOSITOR, T_SHM, T_WM, T_OUTPUT, T_PRESENTATION,
       T_VIEWPORTER, T_SURFACE, T_XSURFACE, T_TOPLEVEL, T_POOL, T_BUFFER, T_FEEDBACK, T_VIEWPORT };
enum { OBJS = 4096 };
static uint8_t type[OBJS];
/* a pool's memory and size; a buffer's pool, offset, size, stride, format */
static void *pool_mem[OBJS];
static uint32_t pool_size[OBJS];
static uint32_t buf_pool[OBJS], buf_off[OBJS], buf_w[OBJS], buf_h[OBJS], buf_stride[OBJS], buf_fmt[OBJS];

static int sfd, s_fail, s_fds[64], s_nfds;
static int with_wm = 1;
static uint32_t s_serial = 100, s_conf_serial, s_acked, s_ping = 0, s_pong;
static uint32_t s_toplevel, s_xsurface, s_surface, s_attached, s_shown, s_feedback, s_commits, s_pictures;
static uint32_t s_dest_w, s_dest_h, s_fullscreen_asked, s_unfullscreen_asked;
static char s_title[64];
static uint8_t s_out[65536];
static uint32_t s_out_n;

#define SFAIL(...) do { fprintf(stderr, "server: FAIL: "); fprintf(stderr, __VA_ARGS__); fprintf(stderr, "\n"); \
	s_fail++; } while (0)

static uint32_t *ev(uint32_t id, uint32_t op, uint32_t words)
{
	uint32_t *q = (uint32_t *)(void *)(s_out + s_out_n);
	q[0] = id;
	q[1] = (8 + 4 * words) << 16 | op;
	memset(q + 2, 0, 4 * words);
	s_out_n += 8 + 4 * words;
	return q + 2;
}

static uint32_t str_words(const char *s) { return 1 + (uint32_t)(strlen(s) + 1 + 3) / 4; }
static uint32_t *put_str(uint32_t *q, const char *s)
{
	uint32_t n = (uint32_t)strlen(s) + 1;
	q[0] = n;
	memcpy(q + 1, s, n);
	return q + 1 + (n + 3) / 4;
}

static void s_flush(void)
{
	uint32_t at = 0;
	while (at < s_out_n) {
		ssize_t r = send(sfd, s_out + at, s_out_n - at, MSG_NOSIGNAL);
		if (r <= 0)
			break;
		at += (uint32_t)r;
	}
	s_out_n = 0;
}

static void global(uint32_t reg, uint32_t name, const char *iface, uint32_t ver)
{
	uint32_t *q = ev(reg, 0, 1 + str_words(iface) + 1);
	q[0] = name;
	q = put_str(q + 1, iface);
	q[0] = ver;
}

/* the toplevel's configure: W x H, the states (a bit each), then the xdg_surface's with a new serial */
static void configure(uint32_t w, uint32_t h, uint32_t states)
{
	uint32_t n = 0, k, *q, st[8];
	for (k = 0; k < 32; k++)
		if (states & 1u << k)
			st[n++] = k;
	q = ev(s_toplevel, 0, 3 + n);
	q[0] = w;
	q[1] = h;
	q[2] = 4 * n;
	memcpy(q + 3, st, 4 * n);
	s_conf_serial = ++s_serial;
	ev(s_xsurface, 0, 1)[0] = s_conf_serial;
}

static void s_new(uint32_t id, uint8_t t)
{
	if (id >= OBJS || type[id]) {
		SFAIL("new id %u not new", id);
		return;
	}
	type[id] = t;
}

static void check_picture(uint32_t b)
{
	uint32_t p = buf_pool[b], x, y, bad = 0;
	const uint8_t *m;
	if (!pool_mem[p] || buf_off[b] + (uint64_t)buf_stride[b] * buf_h[b] > pool_size[p] || buf_fmt[b] != 1) {
		SFAIL("buffer %u: out of its pool, or not XRGB8888 (%u)", b, buf_fmt[b]);
		return;
	}
	m = (const uint8_t *)pool_mem[p] + buf_off[b];
	for (y = 0; y < buf_h[b]; y++)
		for (x = 0; x < buf_w[b]; x++) {
			uint32_t c = pattern(x, y, s_pictures), got;
			memcpy(&got, m + (size_t)y * buf_stride[b] + 4 * x, 4);
			/* XRGB8888 in the host's order: B G R X bytes; X ignored */
			if ((got & 0xFFFFFF) != ((c & 0xFF) << 16 | (c & 0xFF00) | (c >> 16 & 0xFF)))
				bad++;
		}
	if (bad)
		SFAIL("picture %u (%ux%u): %u pixels not the pattern", s_pictures, buf_w[b], buf_h[b], bad);
	s_pictures++;
}

static void request(uint32_t id, uint32_t op, const uint32_t *p, uint32_t words)
{
	uint8_t t = id < OBJS ? type[id] : 0;
	switch (t) {
	case T_DISPLAY:
		if (op == 0) {                                  /* sync */
			s_new(p[0], T_CALLBACK);
			ev(p[0], 0, 1)[0] = s_serial;
			ev(1, 1, 1)[0] = p[0];                  /* delete_id */
			type[p[0]] = 0;
		} else if (op == 1) {                           /* get_registry */
			s_new(p[0], T_REGISTRY);
			global(p[0], 1, "wl_compositor", 6);
			global(p[0], 2, "wl_shm", 2);
			if (with_wm)
				global(p[0], 3, "xdg_wm_base", 6);
			global(p[0], 4, "wl_output", 4);
			global(p[0], 5, "wp_presentation", 2);
			global(p[0], 6, "wp_viewporter", 1);
			global(p[0], 7, "wl_seat", 9);          /* not bound: no input */
		}
		break;
	case T_REGISTRY: {                                      /* bind: name, interface, version, id */
		uint32_t name = p[0], n = (p[1] + 3) / 4, ver = p[2 + n], nid = p[3 + n];
		static const uint8_t of[8] = { 0, T_COMPOSITOR, T_SHM, T_WM, T_OUTPUT, T_PRESENTATION, T_VIEWPORTER, 0 };
		if (name < 1 || name > 6 || (name == 3 && !with_wm)) {
			SFAIL("bind of global %u", name);
			break;
		}
		if (name == 1 && ver < 4)
			SFAIL("wl_compositor bound at version %u, damage_buffer wants 4", ver);
		s_new(nid, of[name]);
		if (name == 2) {
			ev(nid, 0, 1)[0] = 0;                   /* format argb8888, xrgb8888 */
			ev(nid, 0, 1)[0] = 1;
		} else if (name == 4) {
			uint32_t *q = ev(nid, 1, 4);            /* mode: current, 1920x1080, 60 Hz */
			q[0] = 1;
			q[1] = 1920;
			q[2] = 1080;
			q[3] = 60000;
			if (ver >= 2)
				ev(nid, 2, 0);                  /* done */
		} else if (name == 5) {
			ev(nid, 0, 1)[0] = CLOCK_MONOTONIC;     /* clock_id */
		}
		break;
	}
	case T_COMPOSITOR:
		if (op == 0) {
			s_new(p[0], T_SURFACE);
			s_surface = p[0];
		}
		break;
	case T_SHM:
		if (op == 0) {                                  /* create_pool: id, fd, size */
			int fd = s_nfds ? s_fds[0] : -1;
			if (s_nfds) {
				memmove(s_fds, s_fds + 1, sizeof(int) * (size_t)--s_nfds);
			}
			s_new(p[0], T_POOL);
			if (fd < 0) {
				SFAIL("create_pool with no fd");
				break;
			}
			pool_mem[p[0]] = mmap(NULL, p[1], PROT_READ, MAP_SHARED, fd, 0);
			pool_size[p[0]] = p[1];
			close(fd);
			if (pool_mem[p[0]] == MAP_FAILED) {
				pool_mem[p[0]] = NULL;
				SFAIL("the pool's fd does not map %u bytes", p[1]);
			}
		}
		break;
	case T_POOL:
		if (op == 0) {
			s_new(p[0], T_BUFFER);
			buf_pool[p[0]] = id;
			buf_off[p[0]] = p[1];
			buf_w[p[0]] = p[2];
			buf_h[p[0]] = p[3];
			buf_stride[p[0]] = p[4];
			buf_fmt[p[0]] = p[5];
		} else if (op == 1) {
			/* the memory stays the buffers' until they go [WAYLAND] wl_shm_pool.destroy */
			type[id] = 0;
		}
		break;
	case T_BUFFER:
		if (op == 0)
			type[id] = 0;
		break;
	case T_WM:
		if (op == 2) {                                  /* get_xdg_surface */
			s_new(p[0], T_XSURFACE);
			s_xsurface = p[0];
		} else if (op == 3) {
			s_pong = p[0];
		}
		break;
	case T_XSURFACE:
		if (op == 1) {
			s_new(p[0], T_TOPLEVEL);
			s_toplevel = p[0];
		} else if (op == 4) {
			s_acked = p[0];
		} else if (op == 0) {
			type[id] = 0;
		}
		break;
	case T_TOPLEVEL:
		if (op == 2) {
			snprintf(s_title, sizeof s_title, "%s", (const char *)(p + 1));
			if (!strcmp(s_title, "bye"))
				ev(s_toplevel, 1, 0);           /* close */
		} else if (op == 11) {
			s_fullscreen_asked++;
			configure(1920, 1080, 1u << 2 | 1u << 4);
		} else if (op == 12) {
			s_unfullscreen_asked++;
			configure(0, 0, 1u << 4);
		} else if (op == 0) {
			type[id] = 0;
		}
		break;
	case T_PRESENTATION:
		if (op == 1) {
			s_new(p[1], T_FEEDBACK);
			s_feedback = p[1];
		}
		break;
	case T_VIEWPORTER:
		if (op == 1)
			s_new(p[0], T_VIEWPORT);
		break;
	case T_VIEWPORT:
		if (op == 2) {
			s_dest_w = p[0];
			s_dest_h = p[1];
		} else if (op == 0) {
			type[id] = 0;
		}
		break;
	case T_SURFACE:
		if (op == 1) {
			s_attached = p[0];
		} else if (op == 6) {                           /* commit */
			s_commits++;
			if (!s_conf_serial) {
				/* the first commit, with no buffer: the first configure, then a ping */
				if (s_attached)
					SFAIL("a buffer attached before the first configure");
				configure(0, 0, 1u << 4);
				s_ping = ++s_serial;            /* sent after this read's requests (server) */
				break;
			}
			if (s_attached) {
				if (s_acked != s_conf_serial)
					SFAIL("a buffer committed with configure %u not acknowledged (%u)", s_conf_serial,
					      s_acked);
				if (type[s_attached] != T_BUFFER)
					SFAIL("attach of %u, not a buffer", s_attached);
				else
					check_picture(s_attached);
				/* the one shown before is free now (the new one replaces it) */
				if (s_shown && s_shown != s_attached && type[s_shown] == T_BUFFER)
					ev(s_shown, 0, 0);
				s_shown = s_attached;
				s_attached = 0;
				if (s_feedback) {
					uint64_t t = now_ns();
					uint32_t *q = ev(s_feedback, 1, 7);
					q[0] = (uint32_t)(t / 1000000000u >> 32);
					q[1] = (uint32_t)(t / 1000000000u);
					q[2] = (uint32_t)(t % 1000000000u);
					q[3] = 16666666;
					q[4] = 0;
					q[5] = 1000 + s_pictures;
					type[s_feedback] = 0;
					ev(1, 1, 1)[0] = s_feedback;
					s_feedback = 0;
				}
			}
		} else if (op == 0) {
			type[id] = 0;
		}
		break;
	default:
		SFAIL("request %u on object %u, not one there", op, id);
	}
	(void)words;
}

static int server(int fd)
{
	static uint8_t in[65536];
	uint32_t n = 0;
	int pinged = 0;
	sfd = fd;
	type[1] = T_DISPLAY;
	for (;;) {
		struct iovec v = { in + n, sizeof in - n };
		union {
			char b[CMSG_SPACE(sizeof(int) * 28)];
			struct cmsghdr align;
		} c;
		struct msghdr m;
		struct cmsghdr *h;
		ssize_t r;
		uint32_t at = 0;
		memset(&m, 0, sizeof m);
		m.msg_iov = &v;
		m.msg_iovlen = 1;
		m.msg_control = c.b;
		m.msg_controllen = sizeof c.b;
		r = recvmsg(fd, &m, 0);
		if (r < 0 && errno == EINTR)
			continue;
		if (r <= 0)
			break;
		for (h = CMSG_FIRSTHDR(&m); h; h = CMSG_NXTHDR(&m, h))
			if (h->cmsg_type == SCM_RIGHTS) {
				int k, cnt = (int)((h->cmsg_len - CMSG_LEN(0)) / sizeof(int)), fds[28];
				memcpy(fds, CMSG_DATA(h), sizeof(int) * (size_t)cnt);
				for (k = 0; k < cnt && s_nfds < 64; k++)
					s_fds[s_nfds++] = fds[k];
			}
		n += (uint32_t)r;
		while (n - at >= 8) {
			const uint32_t *w = (const uint32_t *)(void *)(in + at);
			uint32_t size = w[1] >> 16;
			if (size < 8 || n - at < size)
				break;
			request(w[0], w[1] & 0xFFFF, w + 2, (size - 8) / 4);
			at += size;
		}
		memmove(in, in + at, n - at);
		n -= at;
		if (s_ping && !pinged) {
			uint32_t k, wm = 0;
			for (k = 2; k < OBJS; k++)
				if (type[k] == T_WM)
					wm = k;
			ev(wm, 0, 1)[0] = s_ping;               /* xdg_wm_base.ping */
			pinged = 1;
		}
		s_flush();
	}
	if (with_wm) {
		if (s_pong != s_ping || !s_ping)
			SFAIL("ping %u answered by pong %u", s_ping, s_pong);
		if (s_pictures < 3)
			SFAIL("%u pictures read, 3 or more wanted", s_pictures);
		if (s_dest_w != 1920 || s_dest_h != 1080)
			SFAIL("the last viewport destination %ux%u, the full screen's 1920x1080 wanted", s_dest_w, s_dest_h);
		if (!s_fullscreen_asked || !s_unfullscreen_asked)
			SFAIL("set_fullscreen %u, unset_fullscreen %u", s_fullscreen_asked, s_unfullscreen_asked);
		if (strcmp(s_title, "bye"))
			SFAIL("the title \"%s\", \"bye\" wanted", s_title);
		if (type[s_toplevel] || type[s_xsurface] || type[s_surface])
			SFAIL("the window's objects not destroyed at the close");
		printf("server: %u commits, %u pictures read back, ping answered, %s\n", s_commits, s_pictures,
		       s_fail ? "FAILED" : "all as a compositor wants");
	}
	fflush(stdout);   /* the child ends with _exit */
	return s_fail ? 1 : 0;
}

/* ======================================== the client ======================================== */

static pid_t start_server(int wm)
{
	int sv[2];
	char v[16];
	pid_t pid;
	if (socketpair(AF_UNIX, SOCK_STREAM, 0, sv)) {
		perror("socketpair");
		exit(1);
	}
	with_wm = wm;
	pid = fork();
	if (pid == 0) {
		close(sv[0]);
		_exit(server(sv[1]));
	}
	close(sv[1]);
	/* the back end's connection: this fd, no path (the session's WAYLAND_DISPLAY is never read) */
	snprintf(v, sizeof v, "%d", sv[0]);
	setenv("WAYLAND_SOCKET", v, 1);
	unsetenv("WAYLAND_DISPLAY");
	return pid;
}

static int server_status(pid_t pid)
{
	int st = 0;
	if (waitpid(pid, &st, 0) != pid)
		return -1;
	return WIFEXITED(st) ? WEXITSTATUS(st) : -1;
}

static int pump_until(uint32_t what, uint32_t mask, uint32_t value)
{
	int k;
	for (k = 0; k < 400; k++) {
		CTIL_N(host_win_pump)();
		if ((CTIL_N(host_win_get)(0, what) & mask) == value)
			return 1;
		sleep_ms(5);
	}
	return 0;
}

static void show(uint32_t w, uint32_t h, uint32_t k)
{
	uint32_t *p = CTIL_N(win_pic_begin)(0, w, h), x, y;
	CHECK(p != NULL, "no picture of %ux%u", w, h);
	if (!p)
		return;
	for (y = 0; y < h; y++)
		for (x = 0; x < w; x++)
			p[y * w + x] = CTIL_WIN_PIC(pattern(x, y, k));
	CHECK(CTIL_N(win_pic_show)(0, w, h) == 0, "picture %u not shown", k);
}

static void title(const char *t)
{
	for (; *t; t++)
		CTIL_N(host_win_title)(0, (uint8_t)*t);
	CTIL_N(host_win_title)(0, 0);
}

int main(void)
{
	pid_t pid;
	uint32_t k;
	int st;
	signal(SIGPIPE, SIG_IGN);
	/* each case in a child of its own, with a server of its own: the back end keeps a refusal for the run */
	pid = fork();
	if (pid == 0) {
		/* a server with no xdg_wm_base: refused, said; the connection closed, so the server ends */
		pid_t srv = start_server(0);
		CHECK(CTIL_N(win_available)() == 0, "a server with no xdg_wm_base taken");
		CHECK(CTIL_N(win_open)(0, 320, 240, 0) == -1, "a window opened with no xdg_wm_base");
		st = server_status(srv);
		CHECK(st == 0, "the server with no xdg_wm_base: exit %d", st);
		printf("client: %s\n", failed ? "FAILED" : "refused a server with no xdg_wm_base");
		fflush(stdout);
		_exit(failed ? 1 : 0);
	}
	st = server_status(pid);
	CHECK(st == 0, "the refusal's run: exit %d", st);
	pid = fork();
	if (pid == 0) {
		pid_t srv = start_server(1);
		uint64_t t0;
		int r;
		failed = 0;
		CHECK(CTIL_N(win_available)() == 1, "the test's server not taken");
		CHECK(CTIL_N(win_open)(0, 320, 240, 0) == 0, "no window");
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_FLAGS) & CTIL_WIN_OPEN, "OPEN not set");
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS) == (320u | 240u << 16), "size %08x, 320x240 wanted",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS));
		CHECK(pump_until(CTIL_WIN_GET_FLAGS, CTIL_WIN_FOCUS, CTIL_WIN_FOCUS), "FOCUS not set (activated)");
		CHECK(CTIL_N(win).display == (1920u | 1080u << 16), "display %08x, 1920x1080 wanted", CTIL_N(win).display);
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_REFRESH) == 60000, "refresh %u mHz, 60000 wanted",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_REFRESH));
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_HOST) == CTIL_WIN_HOST_WAYLAND, "host %u",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_HOST));
		CHECK(CTIL_N(win_native)(0, CTIL_WIN_NATIVE_FD) != NULL, "no fd");
		/* two pictures; the stamps of their presentation */
		t0 = now_ns();
		for (k = 0; k < 2; k++) {
			show(320, 240, k);
			CTIL_N(host_win_pump)();
		}
		for (r = 0; r < 100 && CTIL_N(win).vsync_msc[0] < 1002; r++) {
			CTIL_N(host_win_pump)();
			sleep_ms(5);
		}
		CHECK(CTIL_N(win).vsync_msc[0] == 1002, "MSC %llu, 1002 wanted",
		      (unsigned long long)CTIL_N(win).vsync_msc[0]);
		CHECK(CTIL_N(win).vsync_ns[0] >= t0 && CTIL_N(win).vsync_ns[0] <= now_ns(), "UST not on our clock");
		/* fit 400x300 */
		CTIL_N(host_win_want)(0, CTIL_WIN_WANT_FIT, 400u | 300u << 16);
		CHECK(pump_until(CTIL_WIN_GET_PIXELS, ~0u, 400u | 300u << 16), "fit: size %08x, 400x300 wanted",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS));
		show(320, 240, 2);
		/* full screen, and back */
		CTIL_N(host_win_want)(0, CTIL_WIN_WANT_MODE, CTIL_WIN_BORDERLESS);
		CHECK(pump_until(CTIL_WIN_GET_MODE, ~0u, CTIL_WIN_BORDERLESS), "mode %u, borderless wanted",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_MODE));
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS) == (1920u | 1080u << 16), "full screen size %08x",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS));
		show(320, 240, 3);
		CTIL_N(host_win_want)(0, CTIL_WIN_WANT_MODE, CTIL_WIN_WINDOWED);
		CHECK(pump_until(CTIL_WIN_GET_MODE, ~0u, CTIL_WIN_WINDOWED), "mode %u, windowed wanted",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_MODE));
		CHECK(CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS) == (400u | 300u << 16), "windowed size %08x, 400x300",
		      CTIL_N(host_win_get)(0, CTIL_WIN_GET_PIXELS));
		/* a dma-buf: refused, said */
		CHECK(CTIL_N(win_dmabuf_import)(0, 0, -1, 64, 64, 256, 0, 0x34325258u, 0) == -1, "a dma-buf taken");
		/* the title, then the server's close */
		title("bye");
		CHECK(pump_until(CTIL_WIN_GET_FLAGS, CTIL_WIN_CLOSE, CTIL_WIN_CLOSE), "CLOSE not set");
		CHECK(CTIL_N(host_win_stamp)(0, CTIL_WIN_STAMP_CLOSE) != 0, "no close stamp");
		CTIL_N(win_close)(0);
		st = server_status(srv);
		CHECK(st == 0, "the server: exit %d", st);
		printf("client: %s\n", failed ? "FAILED" : "open, ping, pictures, vsync, fit, full screen, title, close");
		fflush(stdout);
		_exit(failed ? 1 : 0);
	}
	st = server_status(pid);
	CHECK(st == 0, "the window's run: exit %d", st);
	printf("%s\n", failed ? "FAILED" : "PASS");
	return failed ? 1 : 0;
}
