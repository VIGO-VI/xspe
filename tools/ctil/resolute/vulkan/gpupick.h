/* SPDX-License-Identifier: GPL-3.0-or-later */
/* gpupick.h: which of the system's Vulkan GPUs a run opens (docs/run.md, "The GPU a run opens").
 *
 * A device build's facts (its limits, formats, cost model) are of one GPU, which cmake/vkgpuid.cmake
 * wrote into <build>/gen/vkgpu.h by identity: vendorID, deviceID, driverID and deviceUUID. The run
 * opens that GPU wherever the loader enumerates it, so that another driver installed, or one left
 * out (VK_DRIVER_FILES), cannot move it to another GPU:
 *
 *   1. KIT_VK_DEVICE=<n> (CTIL_ENV("VK_DEVICE")) opens device n of the enumeration; a value that is no
 *      device of the system is said and not used.
 *   2. Else, a build with a device (CTIL_VK_GPU_VENDOR): the GPUs with its vendorID, deviceID and
 *      driverID (0: any); among several, the one with its deviceUUID, else the one at its place at
 *      configure (CTIL_VK_GPU_INDEX), else the first. None: the run refuses to open a GPU (its facts
 *      are of a GPU this system does not have), and says KIT_VK_DEVICE.
 *   3. Else (a build of spec, profile or dynamic limits): the first discrete GPU, else device 0.
 *
 * Plain C over the properties, with no Vulkan call: the presenter (present.c) and the GPU test runners
 * fill VkGpuId for each device; tests/present/gpupick.c checks it against stand-ins. */
#ifndef CTIL_VULKAN_GPUPICK_H
#define CTIL_VULKAN_GPUPICK_H
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

typedef struct VkGpuId {
	uint32_t vendor, device, driver; /* driver: VkDriverId, 0 when the device does not say */
	int discrete;                    /* VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU */
	int has_uuid;
	uint8_t uuid[16];
} VkGpuId;

/* the build's device, as gen/vkgpu.h gives it; has_uuid 0 when its UUID was not known */
typedef struct VkGpuWant {
	const char *name;
	uint32_t vendor, device, driver;
	int index; /* its place at configure */
	int has_uuid;
	uint8_t uuid[16];
} VkGpuWant;

/* "6d657361..." (32 hex digits) into U; 0 when S is not that */
static inline int vkgpu_parse_uuid(const char *s, uint8_t u[16])
{
	int i;
	if (!s || strlen(s) != 32)
		return 0;
	for (i = 0; i < 32; i++) {
		char c = s[i];
		int v = c >= '0' && c <= '9' ? c - '0' : c >= 'a' && c <= 'f' ? c - 'a' + 10 : c >= 'A' && c <= 'F' ? c - 'A' + 10 : -1;
		if (v < 0)
			return 0;
		if (i & 1)
			u[i / 2] = (uint8_t)(u[i / 2] | v);
		else
			u[i / 2] = (uint8_t)(v << 4);
	}
	return 1;
}

enum { VKGPU_ENV = 1, VKGPU_BUILD, VKGPU_DISCRETE, VKGPU_FIRST, VKGPU_ABSENT };

/* the device of HAVE[0..N) a run opens, or -1 (WHY VKGPU_ABSENT: the build's device is not there).
 * ENV: KIT_VK_DEVICE's value or NULL; *ENV_BAD set when it is given and no device. WANT: the build's
 * device or NULL. */
static inline int vkgpu_choose(const VkGpuId *have, uint32_t n, const char *env, const VkGpuWant *want, int *why,
			int *env_bad)
{
	uint32_t i;
	int pick = -1;
	*env_bad = 0;
	if (n == 0) {
		*why = VKGPU_ABSENT;
		return -1;
	}
	if (env) {
		char *end;
		unsigned long given = strtoul(env, &end, 10);
		if (end != env && !*end && given < n) {
			*why = VKGPU_ENV;
			return (int)given;
		}
		*env_bad = 1;
	}
	if (want) {
		for (i = 0; i < n; i++) {
			if (have[i].vendor != want->vendor || have[i].device != want->device)
				continue;
			if (want->driver && have[i].driver != want->driver)
				continue;
			if (want->has_uuid && have[i].has_uuid && !memcmp(have[i].uuid, want->uuid, 16)) {
				pick = (int)i; /* the very device */
				break;
			}
			if (pick < 0 || (int)i == want->index)
				pick = (int)i;
		}
		*why = pick >= 0 ? VKGPU_BUILD : VKGPU_ABSENT;
		return pick;
	}
	for (i = 0; i < n; i++)
		if (have[i].discrete) {
			*why = VKGPU_DISCRETE;
			return (int)i;
		}
	*why = VKGPU_FIRST;
	return 0;
}

/* the build's device from gen/vkgpu.h into W; 0 when the build has none */
static inline int vkgpu_build_want(VkGpuWant *w)
{
	memset(w, 0, sizeof *w);
#ifdef CTIL_VK_GPU_VENDOR
	w->name = CTIL_VK_GPU_NAME;
	w->vendor = CTIL_VK_GPU_VENDOR;
	w->device = CTIL_VK_GPU_DEVICE;
	w->driver = CTIL_VK_GPU_DRIVER;
	w->index = CTIL_VK_GPU_INDEX;
	w->has_uuid = vkgpu_parse_uuid(CTIL_VK_GPU_UUID, w->uuid);
	return 1;
#else
	return 0;
#endif
}

#ifdef VK_VERSION_1_2
/* PD's identity (with <vulkan/vulkan.h> included first): its driverID and deviceUUID where it has Vulkan 1.2 */
static inline void vkgpu_id_of(VkPhysicalDevice pd, VkGpuId *id)
{
	VkPhysicalDeviceProperties pp;
	memset(id, 0, sizeof *id);
	vkGetPhysicalDeviceProperties(pd, &pp);
	id->vendor = pp.vendorID;
	id->device = pp.deviceID;
	id->discrete = pp.deviceType == VK_PHYSICAL_DEVICE_TYPE_DISCRETE_GPU;
	if (VK_API_VERSION_MAJOR(pp.apiVersion) > 1 || VK_API_VERSION_MINOR(pp.apiVersion) >= 2) {
		VkPhysicalDeviceProperties2 p2;
		VkPhysicalDeviceDriverProperties dp;
		VkPhysicalDeviceIDProperties ip;
		memset(&p2, 0, sizeof p2);
		memset(&dp, 0, sizeof dp);
		memset(&ip, 0, sizeof ip);
		p2.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_PROPERTIES_2;
		dp.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_DRIVER_PROPERTIES;
		ip.sType = VK_STRUCTURE_TYPE_PHYSICAL_DEVICE_ID_PROPERTIES;
		p2.pNext = &dp;
		dp.pNext = &ip;
		vkGetPhysicalDeviceProperties2(pd, &p2);
		id->driver = (uint32_t)dp.driverID;
		id->has_uuid = 1;
		memcpy(id->uuid, ip.deviceUUID, 16);
	}
}
#endif

#endif
