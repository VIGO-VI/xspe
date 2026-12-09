/* xraw.c - the X11 wire protocol spoken on the socket by us: no Xlib, no XCB [XPROTO].
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Included (not compiled alone) by winxraw.c, the x11_raw window back end, and by tools/x11probe/x11probe.c, the
 * configure-time probe; each defines the three completion handlers declared below. Everything is static, one
 * connection a program (X).
 *
 * The command ISA (docs/hostisa.md, docs/window.md "Blocking points"): every request is an ISSUE, encoded into
 * our own preallocated ring (xr_req), giving the 32-bit sequence number it will be answered by; every reply, event
 * and error is a COMPLETION, parsed in place from our own receive buffer (xr_read) and handed over with its
 * sequence number widened to 32 bits (the server sends the low 16 [XPROTO "Sequence numbers"]). A request that
 * has a reply has a row in the pending table (xr_expect: its kind and argument), so a reply finds its handler
 * with no search: replies and errors come in request order. Nothing is allocated per event.
 *
 * What may wait (each its own entry point, so that a scheduler can order them):
 *   xr_connect   the connection's setup: the socket's connect, the setup request, the setup reply (one round
 *                trip, blocking, at the first window's open)
 *   xr_flush     never: one non-blocking sendmsg of the ring's unsent bytes (the rest stays for the next)
 *   xr_read      never: one non-blocking recv, the completions in it dispatched
 *   xr_wait      blocks (poll) until a sequence number is answered: the round trips at the open, and nowhere
 *                per frame
 *   xr_req       only when the ring is full and the server takes nothing: then it polls for POLLOUT (the
 *                server's pace, :on :queue)
 *
 * The extension facts (struct xraw_facts): with the window build model native (XSPE_WINDOW_MODEL=native, for now
 * XSPE_X11_PROBE=ON; KIT_MODEL_WINDOW_DYNAMIC 0) they are the configure probe's constants (x11facts.h, made by
 * tools/x11probe against the target server): no QueryExtension and no version round trip at start, and the code of
 * an absent extension is not compiled (XRAW_CAN). The one check is folded into the setup reply read anyway: the
 * vendor, the release, the root visual and depth must be the probed server's, else the connection is refused,
 * said; and the version requests an extension needs on every connection (XI2's, XFIXES' [XI2PROTO] [XFIXES])
 * are issued with the baked opcodes and never waited for: their replies are compared when they come, and an
 * error against a baked opcode refuses the connection too. With the model dynamic (KIT_MODEL_WINDOW_DYNAMIC 1)
 * the same struct is filled at run time (xr_query_facts: two round trips, the QueryExtensions then the
 * versions), every extension's code compiled and checked by its presence.
 */
/* POSIX and the socket's ancillary data (CMSG_*): glibc's default set; the BSDs show both unless a strict
   _POSIX_C_SOURCE hides them, so none is defined here */
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif
#include <errno.h>
#include <fcntl.h>
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <netdb.h>
#include <sys/socket.h>
#include <sys/uio.h>
#include <sys/un.h>
#include <netinet/in.h>
#include <netinet/tcp.h>

#include "xfacts.h"

/* ---- the connection ---- */

enum { XR_OUT = 1 << 18, XR_IN = 1 << 18, XR_PEND = 512, XR_FDS = 16 };

/* the reply kinds xraw's own requests expect (the includer's start at XK_USER) */
enum { XK_NONE, XK_QEXT, XK_VERSION, XK_BIGREQ, XK_RR_RES, XK_PICTFMT, XK_USER };

struct xraw {
	int fd, lost;
	uint8_t *out;                    /* the request ring: bytes [out_sent, out_n) not yet sent */
	uint32_t out_n, out_sent;
	uint8_t *in;                     /* the receive buffer: bytes [in_at, in_n) not yet parsed */
	uint32_t in_n, in_at, in_cap;
	uint32_t seq;                    /* the last request issued (widened, 32 bits) */
	uint32_t done;                   /* the last sequence number the server answered */
	struct { uint32_t seq; uint16_t kind, arg; } pend[XR_PEND];
	uint32_t pend_head, pend_tail;
	int fds[XR_FDS];                 /* fds to send with the next sendmsg (DRI3's buffers) */
	uint32_t nfds;
	uint32_t id_base, id_inc, id_mask, id_next;
	uint32_t root, root_visual, black, white, root_mask;
	uint16_t width, height, width_mm, height_mm, max_req;
	uint8_t root_depth, min_keycode, max_keycode, pix_bpp, pix_pad;
	char vendor[64];
	uint32_t release;
	uint64_t issued, completed;      /* counters: requests, completions (replies, events, errors) */
};
static struct xraw X = { .fd = -1 };

/* the includer's completion handlers: an event (P, LEN bytes: 32, or a GenericEvent's 32 + 4 x length); a
   reply to a request of KIND / ARG (xr_expect), P NULL with ERR the error when the server refused it; an error
   no reply waited for */
static inline void xr_on_event(const uint8_t *p, uint32_t len);
static inline void xr_on_reply(uint16_t kind, uint16_t arg, uint32_t seq, const uint8_t *p, uint32_t len, const uint8_t *err);
static inline void xr_on_error(uint32_t seq, const uint8_t *err);

static inline void put16(uint8_t *p, uint32_t v) { uint16_t x = (uint16_t)v; memcpy(p, &x, 2); }
static inline void put32(uint8_t *p, uint32_t v) { memcpy(p, &v, 4); }
static inline void put64(uint8_t *p, uint64_t v) { memcpy(p, &v, 8); }
static inline uint16_t get16(const uint8_t *p) { uint16_t x; memcpy(&x, p, 2); return x; }
static inline uint32_t get32(const uint8_t *p) { uint32_t x; memcpy(&x, p, 4); return x; }
static inline uint64_t get64(const uint8_t *p) { uint64_t x; memcpy(&x, p, 8); return x; }
static inline uint32_t pad4(uint32_t n) { return (n + 3) & ~3u; }

/* a sequence number of 16 bits widened against the last issued: the server answers in order, and fewer than
   65536 requests are ever in flight (the ring holds at most XR_OUT / 4) */
static inline uint32_t xr_widen(uint16_t s)
{
	return X.seq - (uint16_t)((uint16_t)X.seq - s);
}

static inline int xr_after(uint32_t a, uint32_t b) { return (int32_t)(a - b) > 0; }

/* a new resource id from the setup's base and mask */
static inline uint32_t xr_id(void)
{
	return X.id_base | ((X.id_next++ * X.id_inc) & X.id_mask);
}

/* ---- sending ---- */

/* the ring's unsent bytes, and the fds queued, in one sendmsg without waiting -> 0, or -1 when the connection
   is lost; what the socket does not take stays */
static inline int xr_flush(void)
{
	while (X.out_sent < X.out_n && !X.lost) {
		struct msghdr m;
		struct iovec v = { X.out + X.out_sent, X.out_n - X.out_sent };
		union { struct cmsghdr h; char b[CMSG_SPACE(sizeof(int) * XR_FDS)]; } c;
		ssize_t k;
		memset(&m, 0, sizeof m);
		m.msg_iov = &v;
		m.msg_iovlen = 1;
		if (X.nfds) {
			/* the fds ride with the first byte still unsent: the server takes them before the request they
			   belong to, which is at or after it [DRI3PROTO] */
			memset(&c, 0, sizeof c);
			m.msg_control = c.b;
			m.msg_controllen = CMSG_SPACE(sizeof(int) * X.nfds);
			c.h.cmsg_level = SOL_SOCKET;
			c.h.cmsg_type = SCM_RIGHTS;
			c.h.cmsg_len = CMSG_LEN(sizeof(int) * X.nfds);
			memcpy(CMSG_DATA(&c.h), X.fds, sizeof(int) * X.nfds);
		}
		k = sendmsg(X.fd, &m, MSG_NOSIGNAL);
		if (k < 0) {
			if (errno == EINTR)
				continue;
			if (errno == EAGAIN || errno == EWOULDBLOCK)
				return 0;
			X.lost = 1;
			return -1;
		}
		if (X.nfds) {
			uint32_t i;
			for (i = 0; i < X.nfds; i++)
				close(X.fds[i]);
			X.nfds = 0;
		}
		X.out_sent += (uint32_t)k;
	}
	if (X.out_sent == X.out_n)
		X.out_sent = X.out_n = 0;
	return X.lost ? -1 : 0;
}

static inline void xr_read(void);
static inline void xr_wait(uint32_t seq);

/* room for BYTES more in the ring: flushed first; with the server taking nothing, its POLLOUT waited for (the
   one wait on the issue side: :on :queue) */
static inline void xr_room(uint32_t bytes)
{
	while (X.out_n + bytes > XR_OUT && !X.lost) {
		struct pollfd p = { X.fd, POLLOUT | POLLIN, 0 };
		if (X.out_sent) {
			memmove(X.out, X.out + X.out_sent, X.out_n - X.out_sent);
			X.out_n -= X.out_sent;
			X.out_sent = 0;
			if (X.out_n + bytes <= XR_OUT)
				return;
		}
		xr_flush();
		if (X.out_n + bytes <= XR_OUT)
			return;
		poll(&p, 1, 1000);
		if (p.revents & POLLIN)
			xr_read();   /* a server that writes before it reads more: its replies taken */
	}
}

/* issue a request of BYTES (a multiple of 4), the major opcode MAJOR and the byte DATA (a minor opcode, or a
   core request's data byte) -> its bytes in the ring, to be filled; its length field written. X.seq is its
   sequence number */
static inline uint8_t *xr_req(uint8_t major, uint8_t data, uint32_t bytes)
{
	static uint8_t sink[XR_OUT];
	uint8_t *p;
	xr_room(bytes);
	if (X.lost)
		return memset(sink, 0, bytes);
	p = X.out + X.out_n;
	X.out_n += bytes;
	memset(p, 0, bytes);
	p[0] = major;
	p[1] = data;
	put16(p + 2, bytes / 4);
	X.seq++;
	X.issued++;
	return p;
}

/* the request just issued has a reply: KIND and ARG find its handler */
static inline uint32_t xr_expect(uint16_t kind, uint16_t arg)
{
	uint32_t t = X.pend_tail % XR_PEND;
	if (X.pend_tail - X.pend_head == XR_PEND) {
		/* more replies in flight than the table holds: wait for the oldest (never in a frame's path) */
		xr_wait(X.pend[X.pend_head % XR_PEND].seq);
	}
	X.pend[t].seq = X.seq;
	X.pend[t].kind = kind;
	X.pend[t].arg = arg;
	X.pend_tail++;
	return X.seq;
}

/* ---- receiving ---- */

/* one complete packet at P (LEN bytes) */
static inline void xr_packet(const uint8_t *p, uint32_t len)
{
	uint32_t seq = xr_widen(get16(p + 2));
	X.completed++;
	if (!xr_after(X.done, seq))
		X.done = seq;
	if (p[0] == 0) {
		/* an error: the pending reply of its request, if it had one, ends with it */
		if (X.pend_head != X.pend_tail && X.pend[X.pend_head % XR_PEND].seq == seq) {
			uint32_t h = X.pend_head++ % XR_PEND;
			xr_on_reply(X.pend[h].kind, X.pend[h].arg, seq, NULL, 0, p);
		} else {
			xr_on_error(seq, p);
		}
	} else if (p[0] == 1) {
		/* a reply: requests before it whose replies did not come (none should) are dropped */
		while (X.pend_head != X.pend_tail && xr_after(seq, X.pend[X.pend_head % XR_PEND].seq))
			X.pend_head++;
		if (X.pend_head != X.pend_tail && X.pend[X.pend_head % XR_PEND].seq == seq) {
			uint32_t h = X.pend_head++ % XR_PEND;
			xr_on_reply(X.pend[h].kind, X.pend[h].arg, seq, p, len, NULL);
		}
	} else {
		xr_on_event(p, len);
	}
}

/* what the socket has now, without waiting; every complete packet dispatched in place */
static inline void xr_read(void)
{
	for (;;) {
		ssize_t k;
		uint32_t at;
		if (X.in_n == X.in_cap) {
			/* the buffer full: the parsed bytes dropped, or (a packet larger than it, once) a larger buffer */
			if (X.in_at) {
				memmove(X.in, X.in + X.in_at, X.in_n - X.in_at);
				X.in_n -= X.in_at;
				X.in_at = 0;
			} else {
				uint8_t *b = realloc(X.in, X.in_cap * 2);
				if (!b) {
					X.lost = 1;
					return;
				}
				X.in = b;
				X.in_cap *= 2;
			}
		}
		k = recv(X.fd, X.in + X.in_n, X.in_cap - X.in_n, 0);
		if (k == 0) {
			X.lost = 1;
			return;
		}
		if (k < 0) {
			if (errno == EINTR)
				continue;
			if (errno != EAGAIN && errno != EWOULDBLOCK)
				X.lost = 1;
			break;
		}
		X.in_n += (uint32_t)k;
		at = X.in_at;
		while (X.in_n - at >= 32) {
			const uint8_t *p = X.in + at;
			uint32_t len = 32;
			if (p[0] == 1 || (p[0] & 0x7F) == 35)   /* a reply, a GenericEvent: 32 + 4 x length */
				len += 4 * get32(p + 4);
			if (X.in_n - at < len)
				break;
			at += len;
			xr_packet(p, len);
		}
		X.in_at = at;
		if (X.in_at == X.in_n)
			X.in_at = X.in_n = 0;
		if ((uint32_t)k < 4096)
			break;
	}
}

/* block until the server has answered SEQ (a round trip: never in a frame's path) */
static inline void xr_wait(uint32_t seq)
{
	while (xr_after(seq, X.done) && !X.lost) {
		struct pollfd p = { X.fd, POLLIN | (X.out_n != X.out_sent ? POLLOUT : 0), 0 };
		xr_flush();
		if (poll(&p, 1, 5000) == 0) {
			fprintf(stderr, "window: the X server has not answered request %u in 5 s\n", seq);
			X.lost = 1;
			return;
		}
		xr_read();
	}
}

/* ---- the connection's setup ---- */

/* the authority file's MIT-MAGIC-COOKIE-1 for FAMILY / ADDR (LEN bytes) and display NUM -> its 16 bytes in COOKIE,
   1; 0 for none [XPROTO "Connection Setup"] (the file's records: family, address, number, name, data, each
   counted string a 2-byte big-endian length) */
static inline int xr_cookie(uint16_t family, const void *addr, uint32_t alen, const char *num, uint8_t cookie[16])
{
	char path[512];
	const char *env = getenv("XAUTHORITY");
	FILE *f;
	int found = 0;
	if (env && *env) {
		snprintf(path, sizeof path, "%s", env);
	} else {
		const char *home = getenv("HOME");
		if (!home)
			return 0;
		snprintf(path, sizeof path, "%s/.Xauthority", home);
	}
	f = fopen(path, "rb");
	if (!f)
		return 0;
	for (;;) {
		uint8_t h[2];
		char field[4][256];
		uint32_t n[4], i;
		int bad = 0;
		uint16_t fam;
		if (fread(h, 1, 2, f) != 2)
			break;
		fam = (uint16_t)(h[0] << 8 | h[1]);
		for (i = 0; i < 4; i++) {
			if (fread(h, 1, 2, f) != 2) {
				bad = 1;
				break;
			}
			n[i] = (uint32_t)(h[0] << 8 | h[1]);
			if (n[i] > 255 || fread(field[i], 1, n[i], f) != n[i]) {
				bad = 1;
				break;
			}
			field[i][n[i]] = 0;
		}
		if (bad)
			break;
		/* 256 FamilyLocal, 65535 FamilyWild: any address */
		if ((fam == 65535 || (fam == family && n[0] == alen && !memcmp(field[0], addr, alen))) &&
		    (n[1] == 0 || !strcmp(field[1], num)) && n[2] == 18 && !memcmp(field[2], "MIT-MAGIC-COOKIE-1", 18) &&
		    n[3] == 16) {
			memcpy(cookie, field[3], 16);
			found = 1;
			break;
		}
	}
	fclose(f);
	return found;
}

/* connect to DISPLAY ([host]:n[.s]; no host or "unix": the Unix socket /tmp/.X11-unix/Xn, else TCP 6000 + n),
   authenticated with the authority file's cookie, the setup reply read (the one blocking round trip of a
   connection) -> 0, or -1 said */
static inline int xr_connect(const char *display)
{
	char host[256], num[16];
	const char *colon;
	int n, screen = 0, family = 256;
	uint8_t cookie[16], addr[16];
	uint32_t alen = 0;
	int have_cookie;
	uint8_t setup[48];
	uint32_t setup_n;
	if (!display || !(colon = strrchr(display, ':')) || (size_t)(colon - display) >= sizeof host)
		return -1;
	memcpy(host, display, (size_t)(colon - display));
	host[colon - display] = 0;
	n = atoi(colon + 1);
	if (strchr(colon, '.'))
		screen = atoi(strchr(colon, '.') + 1);
	snprintf(num, sizeof num, "%d", n);
	if (!host[0] || !strcmp(host, "unix")) {
		struct sockaddr_un su;
		memset(&su, 0, sizeof su);
		su.sun_family = AF_UNIX;
		snprintf(su.sun_path, sizeof su.sun_path, "/tmp/.X11-unix/X%d", n);
		X.fd = socket(AF_UNIX, SOCK_STREAM, 0);
		if (X.fd < 0 || connect(X.fd, (struct sockaddr *)&su, sizeof su) < 0)
			goto fail;
	} else {
		struct addrinfo hints, *ai, *a;
		char port[16];
		int one = 1;
		memset(&hints, 0, sizeof hints);
		hints.ai_family = AF_UNSPEC;
		hints.ai_socktype = SOCK_STREAM;
		snprintf(port, sizeof port, "%d", 6000 + n);
		if (getaddrinfo(host, port, &hints, &ai))
			goto fail;
		for (a = ai; a; a = a->ai_next) {
			X.fd = socket(a->ai_family, a->ai_socktype, a->ai_protocol);
			if (X.fd >= 0 && connect(X.fd, a->ai_addr, a->ai_addrlen) == 0)
				break;
			if (X.fd >= 0)
				close(X.fd);
			X.fd = -1;
		}
		if (a && a->ai_family == AF_INET) {
			struct sockaddr_in *si = (struct sockaddr_in *)a->ai_addr;
			uint32_t ip = ntohl(si->sin_addr.s_addr);
			if ((ip >> 24) != 127) {
				family = 0;   /* FamilyInternet */
				memcpy(addr, &si->sin_addr, 4);
				alen = 4;
			}
		}
		freeaddrinfo(ai);
		if (X.fd < 0)
			goto fail;
		setsockopt(X.fd, IPPROTO_TCP, TCP_NODELAY, &one, sizeof one);
	}
	if (family == 256) {
		/* a local connection's authority is the host's name */
		char hn[256];
		if (gethostname(hn, sizeof hn))
			hn[0] = 0;
		hn[sizeof hn - 1] = 0;
		alen = (uint32_t)strlen(hn);
		have_cookie = xr_cookie(256, hn, alen, num, cookie);
	} else {
		have_cookie = xr_cookie((uint16_t)family, addr, alen, num, cookie);
	}
	/* the setup request: our byte order (the host's: every field after is native), 11.0, the cookie */
	memset(setup, 0, sizeof setup);
	{
		uint16_t one = 1;
		uint8_t little;
		memcpy(&little, &one, 1);
		setup[0] = little ? 0x6C : 0x42;   /* 'l' least significant first, 'B' most */
	}
	put16(setup + 2, 11);
	put16(setup + 4, 0);
	if (have_cookie) {
		put16(setup + 6, 18);
		put16(setup + 8, 16);
		memcpy(setup + 12, "MIT-MAGIC-COOKIE-1", 18);
		memcpy(setup + 32, cookie, 16);
		setup_n = 48;
	} else {
		setup_n = 12;
	}
	if (write(X.fd, setup, setup_n) != (ssize_t)setup_n)
		goto fail;
	{
		uint8_t h[8], *b;
		uint32_t extra, k, nvend, nfmt, nscr, i, at;
		if (recv(X.fd, h, 8, MSG_WAITALL) != 8)
			goto fail;
		extra = 4u * get16(h + 6);
		b = malloc(extra ? extra : 1);
		if (!b || recv(X.fd, b, extra, MSG_WAITALL) != (ssize_t)extra) {
			free(b);
			goto fail;
		}
		if (h[0] != 1) {
			fprintf(stderr, "window: the X server %s refused the connection: %.*s\n", display,
				(int)(h[0] == 0 ? h[1] : extra), (const char *)b);
			free(b);
			goto fail;
		}
		X.release = get32(b);
		X.id_base = get32(b + 4);
		X.id_mask = get32(b + 8);
		X.id_inc = X.id_mask & (~X.id_mask + 1);
		nvend = get16(b + 16);
		X.max_req = get16(b + 18);
		nscr = b[20];
		nfmt = b[21];
		X.min_keycode = b[26];
		X.max_keycode = b[27];
		k = nvend < sizeof X.vendor - 1 ? nvend : (uint32_t)sizeof X.vendor - 1;
		memcpy(X.vendor, b + 32, k);
		X.vendor[k] = 0;
		at = 32 + pad4(nvend);
		for (i = 0; i < nfmt; i++, at += 8)
			if (b[at] == 24) {
				X.pix_bpp = b[at + 1];
				X.pix_pad = b[at + 2];
			}
		for (i = 0; i < nscr && at + 40 <= extra; i++) {
			uint32_t d, nd = b[at + 39];
			if ((int)i == screen) {
				X.root = get32(b + at);
				X.white = get32(b + at + 8);
				X.black = get32(b + at + 12);
				X.root_mask = get32(b + at + 16);
				X.width = get16(b + at + 20);
				X.height = get16(b + at + 22);
				X.width_mm = get16(b + at + 24);
				X.height_mm = get16(b + at + 26);
				X.root_visual = get32(b + at + 32);
				X.root_depth = b[at + 38];
			}
			at += 40;
			for (d = 0; d < nd; d++)
				at += 8 + 24u * get16(b + at + 2);
		}
		free(b);
		if (!X.root) {
			fprintf(stderr, "window: the X server %s has no screen %d\n", display, screen);
			goto fail;
		}
	}
	fcntl(X.fd, F_SETFL, fcntl(X.fd, F_GETFL) | O_NONBLOCK);
	fcntl(X.fd, F_SETFD, FD_CLOEXEC);
	if (!X.out)
		X.out = malloc(XR_OUT);
	if (!X.in) {
		X.in = malloc(XR_IN);
		X.in_cap = XR_IN;
	}
	if (!X.out || !X.in)
		goto fail;
	X.out_n = X.out_sent = X.in_n = X.in_at = 0;
	X.seq = X.done = 0;
	X.pend_head = X.pend_tail = 0;
	X.id_next = 1;
	X.lost = 0;
	return 0;
fail:
	if (X.fd >= 0)
		close(X.fd);
	X.fd = -1;
	return -1;
}

static inline void xr_disconnect(void)
{
	if (X.fd >= 0) {
		xr_flush();
		close(X.fd);
	}
	X.fd = -1;
	while (X.nfds)
		close(X.fds[--X.nfds]);
}

/* ---- the facts: asked (dynamic), or checked (native) ---- */

/* issue extension E's version request (each connection's own: XI2 and XFIXES refuse their requests without it),
   its reply XK_VERSION */
static inline void xr_ask_version(uint32_t e)
{
	uint8_t *p;
	if (!XF.ext[e].present)
		return;
	switch (e) {
	case XE_BIGREQ:
		xr_req(XF.ext[e].major, 0, 4);                     /* BigReqEnable [BIGREQ] */
		xr_expect(XK_BIGREQ, 0);
		return;
	case XE_SHM:
		xr_req(XF.ext[e].major, 0, 4);                     /* ShmQueryVersion [MIT-SHM] */
		break;
	case XE_XI:
		p = xr_req(XF.ext[e].major, 47, 8);                /* XIQueryVersion [XI2PROTO] */
		put16(p + 4, xr_ext_want[e][0]);
		put16(p + 6, xr_ext_want[e][1]);
		break;
	default:
		p = xr_req(XF.ext[e].major, 0, 12);                /* <ext>QueryVersion: two CARD32 */
		put32(p + 4, xr_ext_want[e][0]);
		put32(p + 8, xr_ext_want[e][1]);
		break;
	}
	xr_expect(XK_VERSION, (uint16_t)e);
}

/* the version in a reply to E's version request */
static inline void xr_version_of(uint32_t e, const uint8_t *p, uint16_t *maj, uint16_t *min)
{
	if (e == XE_SHM || e == XE_XI) {
		*maj = get16(p + 8);
		*min = get16(p + 10);
	} else {
		*maj = (uint16_t)get32(p + 8);
		*min = (uint16_t)get32(p + 12);
	}
}

static int xr_refused;   /* the native build's check failed: the server is not the probed one */

static inline void xr_refuse(const char *what)
{
	if (!xr_refused)
		fprintf(stderr, "window: this X server is not the one the build probed (XSPE_X11_PROBE / "
			"XSPE_WINDOW_MODEL=native): %s. Rebuild against it, or with XSPE_X11_PROBE=OFF (queried at run "
			"time)\n", what);
	xr_refused = 1;
}

/* the replies of xraw's own requests; 1 when KIND was one */
static inline int xr_facts_reply(uint16_t kind, uint16_t arg, const uint8_t *p, uint32_t len, const uint8_t *err)
{
	switch (kind) {
	case XK_QEXT:
#if KIT_MODEL_WINDOW_DYNAMIC
		if (p) {
			XF.ext[arg].present = p[8];
			XF.ext[arg].major = p[9];
			XF.ext[arg].event = p[10];
			XF.ext[arg].error = p[11];
		}
#endif
		return 1;
	case XK_VERSION:
		if (p) {
			uint16_t maj, min;
			xr_version_of(arg, p, &maj, &min);
#if KIT_MODEL_WINDOW_DYNAMIC
			XF.ext[arg].vmaj = maj;
			XF.ext[arg].vmin = min;
#else
			if (maj != XF.ext[arg].vmaj || min != XF.ext[arg].vmin) {
				char m[160];
				snprintf(m, sizeof m, "%s is version %u.%u, the build's %u.%u", xr_ext_name[arg], maj, min,
					 XF.ext[arg].vmaj, XF.ext[arg].vmin);
				xr_refuse(m);
			}
#endif
		} else if (err) {
#if !KIT_MODEL_WINDOW_DYNAMIC
			char m[160];
			snprintf(m, sizeof m, "%s's version request at the baked opcode %u failed (error %u)",
				 xr_ext_name[arg], XF.ext[arg].major, err[1]);
			xr_refuse(m);
#endif
		}
		return 1;
	case XK_BIGREQ:
		(void)len;
#if KIT_MODEL_WINDOW_DYNAMIC
		if (p)
			XF.max_request = get32(p + 8);
#endif
		return 1;
	case XK_RR_RES:
#if KIT_MODEL_WINDOW_DYNAMIC
		if (p) {
			/* GetScreenResourcesCurrent: crtcs, outputs, then the modes (32 bytes each): the first mode
			   with a rate, dot clock / (htotal x vtotal) [RANDR] */
			uint32_t nc = get16(p + 16), no = get16(p + 18), nm = get16(p + 20), k;
			const uint8_t *m = p + 32 + 4 * (nc + no);
			XF.refresh_mhz = 0;
			for (k = 0; k < nm && !XF.refresh_mhz && m + 32 * (k + 1) <= p + len; k++) {
				const uint8_t *e = m + 32 * k;
				uint64_t clock = get32(e + 8), ht = get16(e + 16), vt = get16(e + 24);
				if (ht && vt)
					XF.refresh_mhz = (uint32_t)(clock * 1000u / (ht * vt));
			}
		}
#endif
		return 1;
	case XK_PICTFMT:
#if KIT_MODEL_WINDOW_DYNAMIC
		if (p) {
			/* QueryPictFormats: formats (28 bytes), then per screen its depths, each its (visual, format)
			   pairs: the root visual's format [RENDER] */
			uint32_t nf = get32(p + 8), ns = get32(p + 12), s, d;
			const uint8_t *q = p + 32 + 28 * nf, *end = p + len;
			for (s = 0; s < ns && q + 8 <= end; s++) {
				uint32_t nd = get32(q);
				q += 8;
				for (d = 0; d < nd && q + 8 <= end; d++) {
					uint32_t nv = get16(q + 2), v;
					q += 8;
					for (v = 0; v < nv && q + 8 <= end; v++, q += 8)
						if (get32(q) == X.root_visual)
							XF.render_format = get32(q + 4);
				}
			}
		}
#endif
		return 1;
	default:
		return 0;
	}
}

#if KIT_MODEL_WINDOW_DYNAMIC
/* the facts at run time: every extension asked for (one round trip), then the present ones' versions, BIG-REQUESTS
   enabled, RandR's modes and RENDER's formats (a second) */
static inline void xr_query_facts(void)
{
	uint32_t e, last = 0;
	memset(&XF, 0, sizeof XF);
	snprintf(XF.vendor, sizeof XF.vendor, "%s", X.vendor);
	XF.release = X.release;
	XF.root_visual = X.root_visual;
	XF.root_depth = X.root_depth;
	XF.pix_bpp = X.pix_bpp;
	XF.pix_pad = X.pix_pad;
	XF.max_request = X.max_req;
	for (e = 0; e < XE_N; e++) {
		uint32_t n = (uint32_t)strlen(xr_ext_name[e]);
		uint8_t *p = xr_req(98, 0, 8 + pad4(n));      /* QueryExtension [XPROTO] */
		put16(p + 4, n);
		memcpy(p + 8, xr_ext_name[e], n);
		last = xr_expect(XK_QEXT, (uint16_t)e);
	}
	xr_wait(last);
	for (e = 0; e < XE_N; e++)
		xr_ask_version(e);
	if (XF.ext[XE_RANDR].present) {
		uint8_t *p = xr_req(XF.ext[XE_RANDR].major, 25, 8);   /* RRGetScreenResourcesCurrent */
		put32(p + 4, X.root);
		xr_expect(XK_RR_RES, 0);
	}
	if (XF.ext[XE_RENDER].present) {
		xr_req(XF.ext[XE_RENDER].major, 1, 4);               /* RenderQueryPictFormats */
		xr_expect(XK_PICTFMT, 0);
	}
	xr_wait(X.seq);
}
#endif

/* the connection's facts: asked (dynamic: two round trips), or the probed ones checked against the setup reply
   and the per-connection version requests issued without a wait (native) -> 0, or -1 refused */
static inline int xr_start_facts(void)
{
#if KIT_MODEL_WINDOW_DYNAMIC
	xr_query_facts();
	return X.lost ? -1 : 0;
#else
	uint32_t e;
	char m[200];
	if (strcmp(X.vendor, XF.vendor) || X.release != XF.release) {
		snprintf(m, sizeof m, "vendor \"%s\" release %u, the build's \"%s\" %u", X.vendor, X.release, XF.vendor,
			 XF.release);
		xr_refuse(m);
	} else if (X.root_visual != XF.root_visual || X.root_depth != XF.root_depth) {
		snprintf(m, sizeof m, "root visual 0x%x depth %u, the build's 0x%x depth %u", X.root_visual,
			 X.root_depth, XF.root_visual, XF.root_depth);
		xr_refuse(m);
	}
	if (xr_refused)
		return -1;
	for (e = 0; e < XE_N; e++)
		if (e == XE_BIGREQ || e == XE_XI || e == XE_XFIXES)
			xr_ask_version(e);
	return 0;
#endif
}

/* an error against a native build's baked opcode: a request the server does not know there (BadRequest 1,
   BadImplementation 17) means the opcodes are not the probed server's */
static inline void xr_check_error(const uint8_t *err)
{
#if !KIT_MODEL_WINDOW_DYNAMIC
	uint32_t e;
	for (e = 0; e < XE_N; e++)
		if (XF.ext[e].present && err[10] == XF.ext[e].major && (err[1] == 1 || err[1] == 17)) {
			char m[120];
			snprintf(m, sizeof m, "%s's baked opcode %u is not that extension here", xr_ext_name[e],
				 XF.ext[e].major);
			xr_refuse(m);
		}
#else
	(void)err;
#endif
}
