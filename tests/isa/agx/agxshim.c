/* agxshim.c - a drm-shim driver whose Asahi requests the xspe AGX guest answers: the loop through Mesa's own driver.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Mesa's drm-shim ([MESAAGX] src/drm-shim, MIT, linked as libdrm_shim.a, not copied) takes a program's open
 * of /dev/dri/renderD128 and its DRM requests in the process (LD_PRELOAD): the node's own requests (the
 * version, a buffer's close, syncobjs) it answers itself, the driver's go to the table a driver gives
 * (drm_shim_driver_init). Here every Asahi request goes to the guest (src/isa/agx/dev.lisp, lowered by ctil
 * with the resolute agxshim.h, whose host functions are below: drm-shim's buffers, the process's memory).
 * The same form as Mesa's src/asahi/drm-shim/asahi_noop.c, with the guest in place of its no-op answers.
 *
 * At its end the library prints the guest's counts on stderr, one line: what ran, what it refused (by code,
 * src/isa/agx/exec.lisp and cdm.lisp), the faults. A test only: the build never makes it (README.md, "The
 * loop through Mesa"); the program must run in a mount namespace where /dev/dri is empty.
 */
#define CTIL_PREFIX agxg
#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/mman.h>

#include "drm-shim/drm_shim.h"
#include "drm-uapi/asahi_drm.h"

#include "agxshim.h"

int32_t agxg_agx_ioctl(uint32_t nr, uint64_t arg);
uint8_t agxg_agx_reset(void);
uint64_t agxg_agx_count(uint32_t k);

/* a checked operation of the lowered guest failed (ctilrt.h): say which, and stop */
void CTIL_N(trap)(const char *what, const char *where)
{
	fprintf(stderr, "agxshim: the guest trapped: %s at %s\n", what, where);
	abort();
}

static struct shim_fd *cur_fd;
static uint8_t *mem;            /* drm-shim's buffer memory (its memfd), mapped once */

static uint8_t *bo_bytes(uint32_t h, uint64_t off, uint64_t n)
{
	struct shim_bo *bo = cur_fd ? drm_shim_bo_lookup(cur_fd, (int)h) : NULL;
	uint8_t *p = NULL;
	if (!bo)
		return NULL;
	if (off + n <= bo->size)
		p = mem + bo->mem_addr + off;
	drm_shim_bo_put(bo);
	return p;
}

uint32_t CTIL_N(host_agx_bo_new)(uint64_t size)
{
	struct shim_bo *bo = calloc(1, sizeof *bo);
	int h;
	if (!bo || size > UINT32_MAX || drm_shim_bo_init(bo, size) != 0) {
		free(bo);
		return 0;
	}
	h = drm_shim_bo_get_handle(cur_fd, bo);
	drm_shim_bo_put(bo);
	return (uint32_t)h;
}

void CTIL_N(host_agx_bo_free)(uint32_t h)
{
	(void)h; /* the program's DRM_IOCTL_GEM_CLOSE, which drm-shim answers */
}

uint64_t CTIL_N(host_agx_bo_size)(uint32_t h)
{
	struct shim_bo *bo = cur_fd ? drm_shim_bo_lookup(cur_fd, (int)h) : NULL;
	uint64_t n;
	if (!bo)
		return 0;
	n = bo->size;
	drm_shim_bo_put(bo);
	return n;
}

uint32_t CTIL_N(host_agx_bo_read32)(uint32_t h, uint64_t off)
{
	uint8_t *p = bo_bytes(h, off, 4);
	uint32_t v = 0;
	if (p)
		memcpy(&v, p, 4);
	return v;
}

void CTIL_N(host_agx_bo_write32)(uint32_t h, uint64_t off, uint32_t v)
{
	uint8_t *p = bo_bytes(h, off, 4);
	if (p)
		memcpy(p, &v, 4);
}

uint64_t CTIL_N(host_agx_bo_mmap_offset)(uint32_t h)
{
	struct shim_bo *bo = drm_shim_bo_lookup(cur_fd, (int)h);
	uint64_t o;
	if (!bo)
		return 0;
	o = drm_shim_bo_get_mmap_offset(cur_fd, bo);
	drm_shim_bo_put(bo);
	return o;
}

uint32_t CTIL_N(host_agx_user_read32)(uint64_t addr)
{
	uint32_t v;
	memcpy(&v, (const void *)(uintptr_t)addr, 4);
	return v;
}

void CTIL_N(host_agx_user_write32)(uint64_t addr, uint32_t v)
{
	memcpy((void *)(uintptr_t)addr, &v, 4);
}

static int agx_ioctl(int fd, unsigned long request, void *arg)
{
	int32_t r;
	cur_fd = drm_shim_fd_lookup(fd);
	r = agxg_agx_ioctl(_IOC_NR(request), (uint64_t)(uintptr_t)arg);
	if (r < 0) {
		errno = -r;
		return -1;
	}
	return 0;
}

static ioctl_fn_t driver_ioctls[] = {
	[DRM_ASAHI_GET_PARAMS] = agx_ioctl,     [DRM_ASAHI_GET_TIME] = agx_ioctl,
	[DRM_ASAHI_VM_CREATE] = agx_ioctl,      [DRM_ASAHI_VM_DESTROY] = agx_ioctl,
	[DRM_ASAHI_VM_BIND] = agx_ioctl,        [DRM_ASAHI_GEM_CREATE] = agx_ioctl,
	[DRM_ASAHI_GEM_MMAP_OFFSET] = agx_ioctl, [DRM_ASAHI_GEM_BIND_OBJECT] = agx_ioctl,
	[DRM_ASAHI_QUEUE_CREATE] = agx_ioctl,   [DRM_ASAHI_QUEUE_DESTROY] = agx_ioctl,
	[DRM_ASAHI_SUBMIT] = agx_ioctl,
};

static void agx_report(void)
{
	fprintf(stderr,
		"agxshim: %llu submits, %llu computes, %llu launches, %llu groups, %llu steps; refusal %llu (arg %llu), "
		"stream refusal %llu (arg %#llx), %llu refusals; %llu faults (first %#llx); %llu commands refused, "
		"%llu unknown requests\n",
		(unsigned long long)agxg_agx_count(0), (unsigned long long)agxg_agx_count(1),
		(unsigned long long)agxg_agx_count(2), (unsigned long long)agxg_agx_count(3),
		(unsigned long long)agxg_agx_count(4), (unsigned long long)agxg_agx_count(5),
		(unsigned long long)agxg_agx_count(6), (unsigned long long)agxg_agx_count(7),
		(unsigned long long)agxg_agx_count(8), (unsigned long long)agxg_agx_count(13),
		(unsigned long long)agxg_agx_count(9), (unsigned long long)agxg_agx_count(10),
		(unsigned long long)agxg_agx_count(11), (unsigned long long)agxg_agx_count(12));
}

void drm_shim_driver_init(void)
{
	shim_device.driver_ioctls = driver_ioctls;
	shim_device.driver_ioctl_count = sizeof driver_ioctls / sizeof driver_ioctls[0];
	mem = mmap(NULL, 4ull << 30, PROT_READ | PROT_WRITE, MAP_SHARED, shim_device.mem_fd, 0);
	if (mem == MAP_FAILED) {
		fprintf(stderr, "agxshim: cannot map drm-shim's memory: %s\n", strerror(errno));
		abort();
	}
	drm_shim_platform_device_setup("asahi", "/soc/agx", "apple,gpu-g13g");
	agxg_agx_reset();
	atexit(agx_report);
}
