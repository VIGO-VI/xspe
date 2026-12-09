/* vkdmabuf.c - Vulkan images exported as dma-bufs, for a window back end that shows them with no WSI (x11_raw:
 * DRI3 PixmapFromBuffers + Present, window.h's win_dmabuf_import / win_dmabuf_show; docs/window.md, "Vulkan on
 * x11_raw").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Included by the device layer that shows through it (and by tests/window/dmabuf.c). [VK-DMABUF]
 *   the device's extensions  VK_KHR_external_memory_fd, VK_EXT_external_memory_dma_buf,
 *                            VK_EXT_image_drm_format_modifier, VK_KHR_external_semaphore_fd (vkdb_device_extensions)
 *   an image                 linear (DRM_FORMAT_MOD_LINEAR: what every DRI3 server takes), its memory dedicated and
 *                            exported as a dma-buf (vkGetMemoryFdKHR), its plane 0's offset and row pitch and its
 *                            modifier asked of the driver (vkdb_make)
 *   the acquire fence        a semaphore the frame's submit signals, exported as a sync file (SYNC_FD) for
 *                            win_dmabuf_show (vkdb_sync_fd)
 * Zero copies past the frame's own: the GPU writes the image the server shows (or the compositor samples).
 */
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>

#include <vulkan/vulkan.h>

#define VKDB_FOURCC_XR24 0x34325258u   /* DRM_FORMAT_XRGB8888: B G R X in memory, VK_FORMAT_B8G8R8A8_UNORM's */
#define VKDB_MOD_LINEAR 0ull

struct vkdb_buf {
	VkImage image;
	VkDeviceMemory mem;
	int fd;                              /* the dma-buf, ours (closed by vkdb_free) */
	uint32_t width, height, stride, offset, fourcc;
	uint64_t modifier;
};

static const char *const vkdb_exts[] = {
	VK_KHR_EXTERNAL_MEMORY_FD_EXTENSION_NAME, VK_EXT_EXTERNAL_MEMORY_DMA_BUF_EXTENSION_NAME,
	VK_EXT_IMAGE_DRM_FORMAT_MODIFIER_EXTENSION_NAME, VK_KHR_EXTERNAL_SEMAPHORE_FD_EXTENSION_NAME
};

static inline const char *const *vkdb_device_extensions(uint32_t *n)
{
	*n = sizeof vkdb_exts / sizeof vkdb_exts[0];
	return vkdb_exts;
}

/* PD has every extension -> 1; else 0 with the missing ones named in MISSING */
static inline int vkdb_supported(VkPhysicalDevice pd, char *missing, size_t size)
{
	VkExtensionProperties e[512];
	uint32_t n = 512, i, k;
	int ok = 1;
	missing[0] = 0;
	vkEnumerateDeviceExtensionProperties(pd, NULL, &n, e);
	for (k = 0; k < sizeof vkdb_exts / sizeof vkdb_exts[0]; k++) {
		int found = 0;
		for (i = 0; i < n; i++)
			found |= !strcmp(e[i].extensionName, vkdb_exts[k]);
		if (!found) {
			size_t l = strlen(missing);
			snprintf(missing + l, size - l, "%s%s", l ? ", " : "", vkdb_exts[k]);
			ok = 0;
		}
	}
	return ok;
}

static inline void vkdb_free(VkDevice dev, struct vkdb_buf *b)
{
	if (b->fd >= 0)
		close(b->fd);
	if (b->image)
		vkDestroyImage(dev, b->image, NULL);
	if (b->mem)
		vkFreeMemory(dev, b->mem, NULL);
	memset(b, 0, sizeof *b);
	b->fd = -1;
}

/* an image of WIDTH x HEIGHT, B8G8R8A8, linear, its memory exported as a dma-buf -> 0, or -1 said */
static inline int vkdb_make(VkPhysicalDevice pd, VkDevice dev, uint32_t width, uint32_t height, struct vkdb_buf *b)
{
	uint64_t mods[1] = { VKDB_MOD_LINEAR };
	VkImageDrmFormatModifierListCreateInfoEXT ml;
	VkExternalMemoryImageCreateInfo ei;
	VkImageCreateInfo ii;
	VkMemoryRequirements mr;
	VkPhysicalDeviceMemoryProperties mp;
	VkMemoryDedicatedAllocateInfo dai;
	VkExportMemoryAllocateInfo xai;
	VkMemoryAllocateInfo ai;
	VkMemoryGetFdInfoKHR gi;
	VkImageSubresource sub;
	VkSubresourceLayout lay;
	VkImageDrmFormatModifierPropertiesEXT mprops;
	PFN_vkGetMemoryFdKHR get_fd = (PFN_vkGetMemoryFdKHR)vkGetDeviceProcAddr(dev, "vkGetMemoryFdKHR");
	PFN_vkGetImageDrmFormatModifierPropertiesEXT get_mod = (PFN_vkGetImageDrmFormatModifierPropertiesEXT)
		vkGetDeviceProcAddr(dev, "vkGetImageDrmFormatModifierPropertiesEXT");
	uint32_t i;
	VkResult r;
	memset(b, 0, sizeof *b);
	b->fd = -1;
	if (!get_fd || !get_mod) {
		fprintf(stderr, "vkdmabuf: the device has no vkGetMemoryFdKHR / vkGetImageDrmFormatModifierPropertiesEXT\n");
		return -1;
	}
	memset(&ml, 0, sizeof ml);
	ml.sType = VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_LIST_CREATE_INFO_EXT;
	ml.drmFormatModifierCount = 1;
	ml.pDrmFormatModifiers = mods;
	memset(&ei, 0, sizeof ei);
	ei.sType = VK_STRUCTURE_TYPE_EXTERNAL_MEMORY_IMAGE_CREATE_INFO;
	ei.pNext = &ml;
	ei.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
	memset(&ii, 0, sizeof ii);
	ii.sType = VK_STRUCTURE_TYPE_IMAGE_CREATE_INFO;
	ii.pNext = &ei;
	ii.imageType = VK_IMAGE_TYPE_2D;
	ii.format = VK_FORMAT_B8G8R8A8_UNORM;
	ii.extent.width = width;
	ii.extent.height = height;
	ii.extent.depth = 1;
	ii.mipLevels = 1;
	ii.arrayLayers = 1;
	ii.samples = VK_SAMPLE_COUNT_1_BIT;
	ii.tiling = VK_IMAGE_TILING_DRM_FORMAT_MODIFIER_EXT;
	ii.usage = VK_IMAGE_USAGE_TRANSFER_DST_BIT | VK_IMAGE_USAGE_COLOR_ATTACHMENT_BIT;
	ii.initialLayout = VK_IMAGE_LAYOUT_UNDEFINED;
	if ((r = vkCreateImage(dev, &ii, NULL, &b->image)) != VK_SUCCESS) {
		fprintf(stderr, "vkdmabuf: vkCreateImage (linear, dma-buf): %d\n", (int)r);
		return -1;
	}
	vkGetImageMemoryRequirements(dev, b->image, &mr);
	vkGetPhysicalDeviceMemoryProperties(pd, &mp);
	memset(&dai, 0, sizeof dai);
	dai.sType = VK_STRUCTURE_TYPE_MEMORY_DEDICATED_ALLOCATE_INFO;
	dai.image = b->image;
	memset(&xai, 0, sizeof xai);
	xai.sType = VK_STRUCTURE_TYPE_EXPORT_MEMORY_ALLOCATE_INFO;
	xai.pNext = &dai;
	xai.handleTypes = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
	memset(&ai, 0, sizeof ai);
	ai.sType = VK_STRUCTURE_TYPE_MEMORY_ALLOCATE_INFO;
	ai.pNext = &xai;
	ai.allocationSize = mr.size;
	ai.memoryTypeIndex = UINT32_MAX;
	for (i = 0; i < mp.memoryTypeCount && ai.memoryTypeIndex == UINT32_MAX; i++)
		if (mr.memoryTypeBits & (1u << i) && mp.memoryTypes[i].propertyFlags & VK_MEMORY_PROPERTY_DEVICE_LOCAL_BIT)
			ai.memoryTypeIndex = i;
	for (i = 0; i < mp.memoryTypeCount && ai.memoryTypeIndex == UINT32_MAX; i++)
		if (mr.memoryTypeBits & (1u << i))
			ai.memoryTypeIndex = i;
	if ((r = vkAllocateMemory(dev, &ai, NULL, &b->mem)) != VK_SUCCESS ||
	    (r = vkBindImageMemory(dev, b->image, b->mem, 0)) != VK_SUCCESS) {
		fprintf(stderr, "vkdmabuf: the exportable memory: %d\n", (int)r);
		vkdb_free(dev, b);
		return -1;
	}
	memset(&gi, 0, sizeof gi);
	gi.sType = VK_STRUCTURE_TYPE_MEMORY_GET_FD_INFO_KHR;
	gi.memory = b->mem;
	gi.handleType = VK_EXTERNAL_MEMORY_HANDLE_TYPE_DMA_BUF_BIT_EXT;
	if ((r = get_fd(dev, &gi, &b->fd)) != VK_SUCCESS) {
		fprintf(stderr, "vkdmabuf: vkGetMemoryFdKHR (dma-buf): %d\n", (int)r);
		b->fd = -1;
		vkdb_free(dev, b);
		return -1;
	}
	memset(&sub, 0, sizeof sub);
	sub.aspectMask = VK_IMAGE_ASPECT_MEMORY_PLANE_0_BIT_EXT;
	vkGetImageSubresourceLayout(dev, b->image, &sub, &lay);
	memset(&mprops, 0, sizeof mprops);
	mprops.sType = VK_STRUCTURE_TYPE_IMAGE_DRM_FORMAT_MODIFIER_PROPERTIES_EXT;
	get_mod(dev, b->image, &mprops);
	b->width = width;
	b->height = height;
	b->stride = (uint32_t)lay.rowPitch;
	b->offset = (uint32_t)lay.offset;
	b->modifier = mprops.drmFormatModifier;
	b->fourcc = VKDB_FOURCC_XR24;
	return 0;
}

/* SEM (made with VkExportSemaphoreCreateInfo, SYNC_FD) signalled by a submit just made -> its sync file in *FD
   (the payload moves out: the semaphore is unsignalled again), 0; or -1 */
static inline int vkdb_sync_fd(VkDevice dev, VkSemaphore sem, int *fd)
{
	VkSemaphoreGetFdInfoKHR gi;
	PFN_vkGetSemaphoreFdKHR get = (PFN_vkGetSemaphoreFdKHR)vkGetDeviceProcAddr(dev, "vkGetSemaphoreFdKHR");
	if (!get)
		return -1;
	memset(&gi, 0, sizeof gi);
	gi.sType = VK_STRUCTURE_TYPE_SEMAPHORE_GET_FD_INFO_KHR;
	gi.semaphore = sem;
	gi.handleType = VK_EXTERNAL_SEMAPHORE_HANDLE_TYPE_SYNC_FD_BIT;
	return get(dev, &gi, fd) == VK_SUCCESS ? 0 : -1;
}
