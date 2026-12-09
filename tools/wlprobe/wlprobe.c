/* wlprobe.c - the facts of a Wayland compositor and of the kernel's dma-buf devices, for the solver's choice of the
 * wayland_raw back end's ways at configure (cmake/wlprobe.cmake: the window build model native).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * The facts are the keywords of src/hostisa/window/wayland_raw.lisp's :needs, printed on stdout as one Lisp list:
 *   :wl-dmabuf               zwp_linux_dmabuf_v1 at version 4 or later (the feedback) [LINUXDMABUF]
 *   :wl-dmabuf-xr24-linear   XR24 with the modifier LINEAR in a tranche of its default feedback [DRMFOURCC]
 *   :wl-dmabuf-display-linear the machine's display format (argv[2], a DRM fourcc of 4 characters: the machine's
 *                            XSPE_MACHINE_DISPLAY_FOURCC) with the modifier LINEAR in such a tranche [DRMFOURCC]
 *   :udmabuf                 /dev/udmabuf can be opened, and makes a dma-buf of a sealed memfd [UDMABUF]
 *   :dmabuf-import-sync-file the kernel has DMA_BUF_IOCTL_EXPORT_SYNC_FILE and IMPORT_SYNC_FILE (a udmabuf's fence
 *                            exported, then imported again) [DMABUFUAPI]
 *   :wl-syncobj              wp_linux_drm_syncobj_manager_v1, and the feedback's main device has a render node
 *                            with timeline syncobjs [WLSYNCOBJ] [DRMSYNCOBJ]
 *   :wl-fifo :wl-tearing :wl-commit-timing   their managers [WLFIFO] [TEARING] [COMMITTIMING]
 *   :drm-syncobj-eventfd     that render node has DRM_IOCTL_SYNCOBJ_EVENTFD (an eventfd signalled by a syncobj's
 *                            point: tried on a syncobj made signalled) [DRMSYNCOBJ]
 *   :wl-drm-lease            a wp_drm_lease_device_v1 that offers a connector for lease (wayland_lease.lisp's
 *                            :needs) [DRMLEASE]: each device bound, its drm_fd closed, its connectors counted
 * What it found is said on stderr, a line each, "wlprobe: ...".
 *
 * The compositor: argv[1] if given (a WAYLAND_DISPLAY: a name in XDG_RUNTIME_DIR, or a path), else the environment's
 * (wlraw.c's wl_connect). The probe binds globals and reads the default feedback, two round trips, then
 * disconnects: it makes no surface, asks for no lease, and changes nothing of the compositor's. A compositor that cannot be reached
 * is exit 1, said.
 *
 * wlprobe [WAYLAND_DISPLAY [FOURCC]]
 */
#ifndef _DEFAULT_SOURCE
#define _DEFAULT_SOURCE 1
#endif
#include <dirent.h>
#include <time.h>
#include <sys/ioctl.h>
#include <sys/mman.h>
#include <sys/eventfd.h>
#include <sys/syscall.h>
#include <sys/sysmacros.h>
#include <linux/dma-buf.h>
#include <linux/udmabuf.h>
#include <drm/drm.h>

#include "wlraw.c"

#define XR24 0x34325258u
#ifndef F_ADD_SEALS
#define F_ADD_SEALS 1033   /* F_LINUX_SPECIFIC_BASE + 9 [LNXFCNTL] */
#define F_SEAL_SHRINK 0x0002
#endif

static uint32_t registry, sync_cb, sync_done, dmabuf, fbk, fbk_done, lost;
static uint32_t has_syncobj_mgr, has_fifo, has_tearing, has_timing, tr_xr24, xr24, xr24_scanout;
static uint32_t disp_fourcc, tr_disp, disp;   /* the machine's display format (argv[2]), 0 for none */
static const uint8_t *ftab;
static size_t ftab_bytes;
static uint64_t main_dev;
enum { LEASE_DEVS = 4 };
static uint32_t lease_dev[LEASE_DEVS], n_lease_dev, n_lease_conn;   /* the lease devices bound, their connectors */

static void wl_on_event(uint32_t id, uint32_t op, const uint32_t *p, uint32_t len)
{
	uint32_t words = len / 4, *q;
	if (id == 1) {
		if (op == WL_DISPLAY_ERROR && words >= 3) {
			fprintf(stderr, "wlprobe: the compositor refused object %u: error %u\n", p[0], p[1]);
			lost = 1;
		}
		return;
	}
	if (id == registry && op == WL_REGISTRY_GLOBAL && words >= 3) {
		const char *name = wl_get_str(p + 1, words - 1);
		uint32_t ver = p[words - 1];
		if (!strcmp(name, "zwp_linux_dmabuf_v1") && ver >= 4 && !dmabuf) {
			dmabuf = wl_next_id();
			q = wl_req(registry, WL_REGISTRY_BIND, 1 + wl_str_words(name) + 2);
			q[0] = p[0];
			q = wl_put_str(q + 1, name);
			q[0] = 4;
			q[1] = dmabuf;
			fbk = wl_next_id();
			wl_req(dmabuf, ZWP_LINUX_DMABUF_V1_GET_DEFAULT_FEEDBACK, 1)[0] = fbk;
		} else if (!strcmp(name, "wp_linux_drm_syncobj_manager_v1")) {
			has_syncobj_mgr = 1;
		} else if (!strcmp(name, "wp_fifo_manager_v1")) {
			has_fifo = 1;
		} else if (!strcmp(name, "wp_tearing_control_manager_v1")) {
			has_tearing = 1;
		} else if (!strcmp(name, "wp_commit_timing_manager_v1")) {
			has_timing = 1;
		} else if (!strcmp(name, "wp_drm_lease_device_v1") && n_lease_dev < LEASE_DEVS) {
			/* its drm_fd, connectors and done come in the next round trip */
			lease_dev[n_lease_dev] = wl_next_id();
			q = wl_req(registry, WL_REGISTRY_BIND, 1 + wl_str_words(name) + 2);
			q[0] = p[0];
			q = wl_put_str(q + 1, name);
			q[0] = 1;
			q[1] = lease_dev[n_lease_dev++];
		}
		return;
	}
	if (id == sync_cb && op == WL_CALLBACK_DONE) {
		sync_done = 1;
		return;
	}
	{
		uint32_t k;
		for (k = 0; k < n_lease_dev; k++)
			if (id == lease_dev[k]) {
				if (op == WP_DRM_LEASE_DEVICE_V1_DRM_FD) {
					int fd = wl_take_fd();
					if (fd >= 0)
						close(fd);
				} else if (op == WP_DRM_LEASE_DEVICE_V1_CONNECTOR) {
					n_lease_conn++;
				}
				return;
			}
	}
	if (fbk && id == fbk) {
		if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_FORMAT_TABLE) {
			int fd = wl_take_fd();
			if (fd >= 0 && words >= 1 && p[0]) {
				void *m = mmap(NULL, p[0], PROT_READ, MAP_PRIVATE, fd, 0);
				if (m != MAP_FAILED) {
					ftab = m;
					ftab_bytes = p[0];
				}
			}
			if (fd >= 0)
				close(fd);
		} else if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_MAIN_DEVICE && words >= 3 && p[0] >= 8) {
			memcpy(&main_dev, p + 1, 8);
		} else if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_TRANCHE_FORMATS && words >= 1 && words >= 1 + (p[0] + 3) / 4) {
			uint32_t k;
			for (k = 0; k < p[0] / 2; k++) {
				uint16_t x;
				uint32_t f;
				uint64_t m;
				memcpy(&x, (const uint8_t *)(p + 1) + 2 * k, 2);
				if (!ftab || (size_t)x * 16 + 16 > ftab_bytes)
					continue;
				memcpy(&f, ftab + 16 * (size_t)x, 4);
				memcpy(&m, ftab + 16 * (size_t)x + 8, 8);
				if (f == XR24 && m == 0)
					tr_xr24 = 1;
				if (disp_fourcc && f == disp_fourcc && m == 0)
					tr_disp = 1;
			}
		} else if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_TRANCHE_FLAGS && words >= 1) {
			if (tr_xr24 && (p[0] & ZWP_LINUX_DMABUF_FEEDBACK_V1_TRANCHE_FLAGS_SCANOUT))
				xr24_scanout = 1;
		} else if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_TRANCHE_DONE) {
			xr24 |= tr_xr24;
			disp |= tr_disp;
			tr_xr24 = tr_disp = 0;
		} else if (op == ZWP_LINUX_DMABUF_FEEDBACK_V1_DONE) {
			fbk_done = 1;
		}
	}
}

static int round_trip(void)
{
	struct timespec t0, t;
	sync_cb = wl_next_id();
	sync_done = 0;
	wl_req(1, WL_DISPLAY_SYNC, 1)[0] = sync_cb;
	if (wl_flush())
		return -1;
	clock_gettime(CLOCK_MONOTONIC, &t0);
	do {
		wl_read_wait(100);
		clock_gettime(CLOCK_MONOTONIC, &t);
	} while (!sync_done && !lost && !WL.lost && t.tv_sec - t0.tv_sec < 2);
	return sync_done && !lost ? 0 : -1;
}

/* a udmabuf of one page of a sealed memfd -> its fd, or -1 */
static int udmabuf_page(void)
{
	struct udmabuf_create c;
	size_t page = (size_t)sysconf(_SC_PAGESIZE);
	int fd = -1, u, d = -1;
#ifdef SYS_memfd_create
	fd = (int)syscall(SYS_memfd_create, "wlprobe", 1u | 2u);   /* MFD_CLOEXEC | MFD_ALLOW_SEALING */
#endif
	if (fd < 0 || ftruncate(fd, (off_t)page) || fcntl(fd, F_ADD_SEALS, F_SEAL_SHRINK)) {
		if (fd >= 0)
			close(fd);
		return -1;
	}
	u = open("/dev/udmabuf", O_RDWR | O_CLOEXEC);
	if (u >= 0) {
		memset(&c, 0, sizeof c);
		c.memfd = (uint32_t)fd;
		c.flags = UDMABUF_FLAGS_CLOEXEC;
		c.size = page;
		d = ioctl(u, UDMABUF_CREATE, &c);
		close(u);
	}
	close(fd);
	return d;
}

/* the dma-buf D's fence out and in again (EXPORT_SYNC_FILE, IMPORT_SYNC_FILE) -> 1 the kernel has both */
static int sync_file_ok(int d)
{
	struct dma_buf_export_sync_file e;
	struct dma_buf_import_sync_file i;
	int ok;
	memset(&e, 0, sizeof e);
	e.flags = DMA_BUF_SYNC_WRITE;
	e.fd = -1;
	if (ioctl(d, DMA_BUF_IOCTL_EXPORT_SYNC_FILE, &e) || e.fd < 0)
		return 0;
	memset(&i, 0, sizeof i);
	i.flags = DMA_BUF_SYNC_WRITE;
	i.fd = e.fd;
	ok = ioctl(d, DMA_BUF_IOCTL_IMPORT_SYNC_FILE, &i) == 0;
	close(e.fd);
	return ok;
}

/* the render node FD's DRM_IOCTL_SYNCOBJ_EVENTFD, tried on a syncobj made signalled -> 1 it has it */
static int syncobj_eventfd(int fd)
{
	struct drm_syncobj_create c;
	struct drm_syncobj_eventfd e;
	struct drm_syncobj_destroy d;
	int ev = eventfd(0, EFD_CLOEXEC | EFD_NONBLOCK), ok = 0;
	memset(&c, 0, sizeof c);
	c.flags = DRM_SYNCOBJ_CREATE_SIGNALED;
	if (ev >= 0 && ioctl(fd, DRM_IOCTL_SYNCOBJ_CREATE, &c) == 0) {
		memset(&e, 0, sizeof e);
		e.handle = c.handle;
		e.fd = ev;
		ok = ioctl(fd, DRM_IOCTL_SYNCOBJ_EVENTFD, &e) == 0;
		memset(&d, 0, sizeof d);
		d.handle = c.handle;
		ioctl(fd, DRM_IOCTL_SYNCOBJ_DESTROY, &d);
	}
	if (ev >= 0)
		close(ev);
	return ok;
}

/* the render node of DEV has timeline syncobjs -> 1 (and *EVFD its eventfd ioctl) */
static int render_timeline(uint64_t dev, int *evfd)
{
	char path[96];
	DIR *dir;
	struct dirent *e;
	int ok = 0;
	snprintf(path, sizeof path, "/sys/dev/char/%u:%u/device/drm", (unsigned)major((dev_t)dev),
		 (unsigned)minor((dev_t)dev));
	dir = opendir(path);
	if (!dir)
		return 0;
	while ((e = readdir(dir)) != NULL)
		if (!strncmp(e->d_name, "renderD", 7)) {
			struct drm_get_cap cap;
			int fd;
			snprintf(path, sizeof path, "/dev/dri/%.32s", e->d_name);
			fd = open(path, O_RDWR | O_CLOEXEC);
			memset(&cap, 0, sizeof cap);
			cap.capability = DRM_CAP_SYNCOBJ_TIMELINE;
			ok = fd >= 0 && ioctl(fd, DRM_IOCTL_GET_CAP, &cap) == 0 && cap.value;
			*evfd = ok && syncobj_eventfd(fd);
			if (fd >= 0)
				close(fd);
			break;
		}
	closedir(dir);
	return ok;
}

int main(int argc, char **argv)
{
	int ud, imp, tl, evfd = 0;
	char facts[256];
	(void)wl_put_fd;   /* wlraw.c's: the probe sends no fd */
	if (argc > 1 && argv[1][0]) {
		unsetenv("WAYLAND_SOCKET");
		setenv("WAYLAND_DISPLAY", argv[1], 1);
	}
	if (argc > 2 && argv[2][0]) {
		const unsigned char *c = (const unsigned char *)argv[2];
		if (strlen(argv[2]) != 4) {
			fprintf(stderr, "wlprobe: the display format %s is no DRM fourcc of 4 characters\n", argv[2]);
			return 1;
		}
		disp_fourcc = (uint32_t)c[0] | (uint32_t)c[1] << 8 | (uint32_t)c[2] << 16 | (uint32_t)c[3] << 24;
	}
	if (wl_connect()) {
		fprintf(stderr, "wlprobe: no Wayland compositor at %s\n",
			getenv("WAYLAND_DISPLAY") ? getenv("WAYLAND_DISPLAY") : "(WAYLAND_DISPLAY unset)");
		return 1;
	}
	registry = wl_next_id();
	wl_req(1, WL_DISPLAY_GET_REGISTRY, 1)[0] = registry;
	if (round_trip() || round_trip()) {
		fprintf(stderr, "wlprobe: the compositor did not answer\n");
		return 1;
	}
	if (dmabuf && !fbk_done && round_trip()) {
		fprintf(stderr, "wlprobe: the compositor sent no dma-buf feedback\n");
		return 1;
	}
	wl_disconnect();
	ud = udmabuf_page();
	imp = ud >= 0 && sync_file_ok(ud);
	if (ud >= 0)
		close(ud);
	tl = has_syncobj_mgr && main_dev && render_timeline(main_dev, &evfd);
	fprintf(stderr, "wlprobe: zwp_linux_dmabuf_v1 %s, XR24 LINEAR %s; /dev/udmabuf %s; the dma-buf sync file "
		"ioctls %s\n", dmabuf ? "4" : "no", xr24 ? (xr24_scanout ? "in a scanout tranche" : "in a tranche") : "no",
		ud >= 0 ? "yes" : "no", imp ? "yes" : "no");
	if (disp_fourcc)
		fprintf(stderr, "wlprobe: the machine's display format %s LINEAR %s\n", argv[2], disp ? "in a tranche" : "no");
	fprintf(stderr, "wlprobe: drm-lease: %u devices, %u connectors offered for lease\n", n_lease_dev, n_lease_conn);
	fprintf(stderr, "wlprobe: linux-drm-syncobj %s (the main device %u:%u: timelines %s); fifo %s, tearing-control "
		"%s, commit-timing %s; the syncobj eventfd %s\n", has_syncobj_mgr ? "yes" : "no",
		(unsigned)major((dev_t)main_dev), (unsigned)minor((dev_t)main_dev), tl ? "yes" : "no", has_fifo ? "yes" : "no", has_tearing ? "yes" : "no",
		has_timing ? "yes" : "no", evfd ? "yes" : "no");
	snprintf(facts, sizeof facts, "%s%s%s%s%s%s%s%s%s%s%s", dmabuf ? " :wl-dmabuf" : "",
		 xr24 ? " :wl-dmabuf-xr24-linear" : "", disp ? " :wl-dmabuf-display-linear" : "", ud >= 0 ? " :udmabuf" : "", imp ? " :dmabuf-import-sync-file" : "",
		 tl ? " :wl-syncobj" : "", has_fifo ? " :wl-fifo" : "", has_tearing ? " :wl-tearing" : "",
		 has_timing ? " :wl-commit-timing" : "", evfd ? " :drm-syncobj-eventfd" : "",
		 n_lease_conn ? " :wl-drm-lease" : "");
	printf("(%s)\n", facts[0] ? facts + 1 : "");
	return 0;
}
