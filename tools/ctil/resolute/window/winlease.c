/* winlease.c - the wayland_lease window back end: a connector that the Wayland compositor leases to us
 * (wp_drm_lease_device_v1 [DRMLEASE]), driven by atomic KMS as android_kms drives its display (winkms.c and kmsat.c,
 * which this file includes): full screen on that connector, and no surface of the compositor's.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * What the session keeps: a compositor offers for lease only the connectors that it does not show its desktop on
 * (a head-mounted display, or a connector that its configuration sets aside) *(unverified: wlroots offers the
 * outputs marked non-desktop, from memory of its drm-lease code)*. The lease's DRM fd sees only the leased connector,
 * its CRTC and its planes, and the kernel refuses an ioctl on any other object (kmsat.c). So the lease touches no
 * output of the session. We never open a card ourselves: the compositor stays the DRM master of the device.
 *
 * Open: connect as wayland_raw does (WAYLAND_DISPLAY, wlraw.c). Bind each wp_drm_lease_device_v1 (LEASE_DEVS at
 * most), and read its drm_fd (closed: the lease's fd is the one used), its connectors (name, connector_id) and done.
 * Take the connector that KIT_WL_LEASE names (a name such as DP-2), else the first one offered. Ask for a lease of it
 * (create_lease_request, request_connector, submit), and wait for lease_fd, or finished (refused, said): 2 s at most.
 * Then kmsat finds that connector by its id on the lease's fd, and makes the buffers.
 *
 * The run: the pump also reads the connection, never waiting. A finished event (the compositor took the connector
 * back: an unplug, or its own need) closes the window (CTIL_WIN_EV_CLOSE), said once. Close: the lease destroyed
 * (the connector goes back to the compositor), the connection closed.
 *
 * Built only with XSPE_WINDOW_HOST=wayland_lease (CTIL_WINDOW_WAYLAND, CTIL_WINDOW_WAYLAND_LEASE), on Linux.
 */
#define _GNU_SOURCE
#include "window.h"
#include "wlraw.c"
#include <time.h>

enum { LEASE_DEVS = 4, LEASE_CONNS = 16 };

static struct {
	uint32_t registry, sync_cb, sync_done, lost;
	uint32_t dev[LEASE_DEVS], ndev, dev_done[LEASE_DEVS];
	uint32_t conn[LEASE_CONNS], conn_dev[LEASE_CONNS], conn_id[LEASE_CONNS], conn_gone[LEASE_CONNS], nconn;
	char conn_name[LEASE_CONNS][32];
	uint32_t req, lease, finished, closed_said;
	int lease_fd;
	char name[32];       /* the connector leased */
} wle = { .lease_fd = -1 };

static int wle_conn_of(uint32_t id)
{
	uint32_t k;
	for (k = 0; k < wle.nconn; k++)
		if (wle.conn[k] == id)
			return (int)k;
	return -1;
}

static void wl_on_event(uint32_t id, uint32_t op, const uint32_t *p, uint32_t len)
{
	uint32_t words = len / 4, k;
	int c;
	if (id == 1) {
		if (op == WL_DISPLAY_ERROR && words >= 3) {
			fprintf(stderr, "window: wayland_lease: the compositor refused object %u: error %u\n", p[0], p[1]);
			wle.lost = 1;
		}
		return;
	}
	if (id == wle.registry && op == WL_REGISTRY_GLOBAL && words >= 3) {
		const char *name = wl_get_str(p + 1, words - 1);
		if (!strcmp(name, "wp_drm_lease_device_v1") && wle.ndev < LEASE_DEVS) {
			uint32_t *q = wl_req(wle.registry, WL_REGISTRY_BIND, 1 + wl_str_words(name) + 2);
			wle.dev[wle.ndev] = wl_next_id();
			q[0] = p[0];
			q = wl_put_str(q + 1, name);
			q[0] = 1;
			q[1] = wle.dev[wle.ndev++];
		}
		return;
	}
	if (id == wle.sync_cb && op == WL_CALLBACK_DONE) {
		wle.sync_done = 1;
		return;
	}
	for (k = 0; k < wle.ndev; k++)
		if (id == wle.dev[k]) {
			if (op == WP_DRM_LEASE_DEVICE_V1_DRM_FD) {
				int fd = wl_take_fd();   /* a non-master fd of the device: the lease's fd is the one used */
				if (fd >= 0)
					close(fd);
			} else if (op == WP_DRM_LEASE_DEVICE_V1_CONNECTOR && words >= 1 && wle.nconn < LEASE_CONNS) {
				wle.conn_dev[wle.nconn] = k;
				wle.conn[wle.nconn++] = p[0];
			} else if (op == WP_DRM_LEASE_DEVICE_V1_DONE) {
				wle.dev_done[k] = 1;
			}
			return;
		}
	if ((c = wle_conn_of(id)) >= 0) {
		if (op == WP_DRM_LEASE_CONNECTOR_V1_NAME && words >= 1) {
			snprintf(wle.conn_name[c], sizeof wle.conn_name[c], "%s", wl_get_str(p, words));
		} else if (op == WP_DRM_LEASE_CONNECTOR_V1_CONNECTOR_ID && words >= 1) {
			wle.conn_id[c] = p[0];
		} else if (op == WP_DRM_LEASE_CONNECTOR_V1_WITHDRAWN) {
			wle.conn_gone[c] = 1;
		}
		return;
	}
	if (wle.lease && id == wle.lease) {
		if (op == WP_DRM_LEASE_V1_LEASE_FD) {
			wle.lease_fd = wl_take_fd();
		} else if (op == WP_DRM_LEASE_V1_FINISHED) {
			wle.finished = 1;
		}
	}
}

static int wle_round_trip(void)
{
	uint64_t t0 = 0;
	struct timespec ts;
	wle.sync_cb = wl_next_id();
	wle.sync_done = 0;
	wl_req(1, WL_DISPLAY_SYNC, 1)[0] = wle.sync_cb;
	if (wl_flush())
		return -1;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	t0 = (uint64_t)ts.tv_sec;
	while (!wle.sync_done && !wle.lost && !WL.lost) {
		wl_read_wait(100);
		clock_gettime(CLOCK_MONOTONIC, &ts);
		if ((uint64_t)ts.tv_sec - t0 >= 2)
			break;
	}
	return wle.sync_done && !wle.lost ? 0 : -1;
}

/* the connector that KIT_WL_LEASE names (else the first offered) leased -> the lease's DRM fd with *CONN its connector
   id, or -1 said */
static int wle_lease(uint32_t *conn)
{
	const char *want = getenv(CTIL_ENV("WL_LEASE"));
	uint32_t k, at = LEASE_CONNS;
	struct timespec ts;
	uint64_t t0;
	(void)wl_put_fd;   /* wlraw.c's: the lease's requests send no fd */
	if (wl_connect()) {
		fprintf(stderr, "window: wayland_lease: no Wayland compositor (WAYLAND_DISPLAY)\n");
		return -1;
	}
	wle.registry = wl_next_id();
	wl_req(1, WL_DISPLAY_GET_REGISTRY, 1)[0] = wle.registry;
	/* the globals, then each device's drm_fd, connectors and done */
	if (wle_round_trip() || wle_round_trip()) {
		fprintf(stderr, "window: wayland_lease: the compositor did not answer\n");
		return -1;
	}
	if (!wle.ndev) {
		fprintf(stderr, "window: wayland_lease: the compositor has no wp_drm_lease_device_v1: it leases nothing\n");
		return -1;
	}
	for (k = 0; k < wle.nconn; k++)
		if (!wle.conn_gone[k] && wle.conn_id[k] && (!want || !*want || !strcmp(want, wle.conn_name[k]))) {
			at = k;
			break;
		}
	if (at == LEASE_CONNS) {
		fprintf(stderr, "window: wayland_lease: ");
		if (want && *want)
			fprintf(stderr, "the compositor offers no connector %s (KIT_WL_LEASE) for lease; it offers:", want);
		else
			fprintf(stderr, "the compositor offers no connector for lease (it leases none of its desktop's):");
		for (k = 0; k < wle.nconn; k++)
			if (!wle.conn_gone[k])
				fprintf(stderr, " %s", wle.conn_name[k]);
		fprintf(stderr, "%s\n", wle.nconn ? "" : " none");
		return -1;
	}
	snprintf(wle.name, sizeof wle.name, "%s", wle.conn_name[at]);
	wle.req = wl_next_id();
	wl_req(wle.dev[wle.conn_dev[at]], WP_DRM_LEASE_DEVICE_V1_CREATE_LEASE_REQUEST, 1)[0] = wle.req;
	wl_req(wle.req, WP_DRM_LEASE_REQUEST_V1_REQUEST_CONNECTOR, 1)[0] = wle.conn[at];
	wle.lease = wl_next_id();
	wl_req(wle.req, WP_DRM_LEASE_REQUEST_V1_SUBMIT, 1)[0] = wle.lease;   /* the request is destroyed by its submit */
	wle.req = 0;
	if (wl_flush())
		return -1;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	t0 = (uint64_t)ts.tv_sec;
	while (wle.lease_fd < 0 && !wle.finished && !wle.lost && !WL.lost) {
		wl_read_wait(100);
		clock_gettime(CLOCK_MONOTONIC, &ts);
		if ((uint64_t)ts.tv_sec - t0 >= 2)
			break;
	}
	if (wle.lease_fd < 0) {
		fprintf(stderr, "window: wayland_lease: the lease of %s was %s\n", wle.name,
			wle.finished ? "refused (finished)" : "not answered in 2 s");
		return -1;
	}
	*conn = wle.conn_id[at];
	return wle.lease_fd;
}

/* the lease ended (the connector back to the compositor), the connection closed */
static void wle_end(void)
{
	uint32_t k;
	if (wle.lease && !WL.lost) {
		wl_req(wle.lease, WP_DRM_LEASE_V1_DESTROY, 0);
		for (k = 0; k < wle.nconn; k++)
			wl_req(wle.conn[k], WP_DRM_LEASE_CONNECTOR_V1_DESTROY, 0);
		wl_flush();
	}
	wl_disconnect();
	memset(&wle, 0, sizeof wle);
	wle.lease_fd = -1;
}

/* the connection read, never waiting -> 1 once the compositor ended the lease (said once) */
static int wle_pump(void)
{
	if (!wle.lease)
		return 0;
	wl_read();
	if ((wle.finished || wle.lost || WL.lost) && !wle.closed_said) {
		wle.closed_said = 1;
		fprintf(stderr, "window: wayland_lease: the compositor ended the lease of %s: the window closes\n", wle.name);
		return 1;
	}
	return 0;
}

#define WK_LEASE 1
#include "winkms.c"
