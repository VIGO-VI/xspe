/* agxshim.h - the resolute of the AGX guest in the test library agxshim (agxshim.c): src/isa/agx/vm.lisp's host functions.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * A test's resolute, not the kit's: the guest's buffers are drm-shim's (Mesa's src/drm-shim, MIT), so the
 * program's mmap of a buffer and the guest see the same bytes; the program's memory is this process's.
 */
#ifndef CTIL_AGXSHIM_H
#define CTIL_AGXSHIM_H

#include <stdint.h>

#include "ctilrt.h"

/* a buffer of SIZE zero bytes: its handle on the calling fd, 0 when none is left */
uint32_t CTIL_N(host_agx_bo_new)(uint64_t size);
void CTIL_N(host_agx_bo_free)(uint32_t h);
/* its size in bytes, 0 for no buffer */
uint64_t CTIL_N(host_agx_bo_size)(uint32_t h);
uint32_t CTIL_N(host_agx_bo_read32)(uint32_t h, uint64_t off);
void CTIL_N(host_agx_bo_write32)(uint32_t h, uint64_t off, uint32_t v);
uint64_t CTIL_N(host_agx_bo_mmap_offset)(uint32_t h);
/* the program's memory at ADDR */
uint32_t CTIL_N(host_agx_user_read32)(uint64_t addr);
void CTIL_N(host_agx_user_write32)(uint64_t addr, uint32_t v);

#endif
