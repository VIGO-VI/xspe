/* dispkit.h - the kit's table for the display-memory test (tests/window/dispmem.cmake): no frame table, and the
 * window's `guest' choice left to the run, as a dynamic build's (cmake/hostisa-kit.lisp writes the kit's own).
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#ifndef HOSTISA_KIT_H
#define HOSTISA_KIT_H 1
#define HOSTISA_KIT 0
#define HOSTISA_VBLANK 0
#define HOSTISA_REFRESH_NS 16666667ull
#define HOSTISA_REAL_LATCH_VERIFIED 0
enum { HA_VBLANK, HA_COMPLETION, HA_PACE };
enum { HW_BLOCK, HW_HELPER, HW_FIBER, HW_POLL, HW_MUX };
struct hostisa_row { unsigned char anchor, way, mix_after; unsigned long long guest_ns, rest_ns, latch_ns, margin_ns; };
static const struct hostisa_row hostisa_rows[2] = {
	{ HA_PACE, HW_HELPER, 0, 0, 0, 0, 0 }, { HA_PACE, HW_HELPER, 0, 0, 0, 0, 0 } };
#define HC_WINDOW_GUEST_DMABUF 1
#define HC_WINDOW_GUEST_COPY 2
#define HOSTISA_WINDOW_GUEST 0
#endif
