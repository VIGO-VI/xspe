/* hid.h - the abstract HID state (src/lib/hid.lisp, docs/hid.md): its arrays, read in place.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Not a resolute of its own name: the platform resolutes (unix, win32, dos) include this header from theirs
 * and hid.c from their C file, so that every build and every test that compiles a platform has it.
 *
 * The state is a structure of arrays, written in place by the build's input back end (XSPE_INPUT_HOST:
 * CTIL_INPUT_SDL3 the sdl3 resolute's hidsdl.c, and so on, each with CTIL_INPUT_EXTERN; else none, hid.c's
 * own) and by the pad script's layer, at the guest's sample point (host_hid_sample). The description's
 * reads of an axis, a key or a stamp are the loads below, inline.
 */
#ifndef CTIL_HID_H
#define CTIL_HID_H

#include <stdint.h>

#include "ctilrt.h"

enum { CTIL_HID_SLOTS = 8, CTIL_HID_AXES = 8, CTIL_HID_KEYS = 512 };

struct ctil_hid_state {
	uint32_t buttons[CTIL_HID_SLOTS];               /* the abstract buttons (src/lib/hid.lisp *HID-CONTROLS*) */
	int16_t axis[CTIL_HID_AXES][CTIL_HID_SLOTS];    /* lx ly rx ry (y down), lt rt (0..32767), by axis then slot */
	uint8_t connected[CTIL_HID_SLOTS];
	uint64_t stamp_ns[CTIL_HID_SLOTS];              /* the host's newest input event of the slot (0: none) */
	uint64_t read_ns[CTIL_HID_SLOTS];               /* the guest's last sample */
	const unsigned char *keys;                      /* the back end's keys down by usage, CTIL_HID_KEYS of them */
	unsigned char script_keys[CTIL_HID_KEYS];       /* the script's keys down */
};
extern struct ctil_hid_state CTIL_N(hid);

/* sample SLOT now (src/lib/hid.lisp HOST-HID-SAMPLE) -> its buttons, bit 32 when it is connected */
uint64_t CTIL_N(host_hid_sample)(uint32_t slot);

static inline int32_t CTIL_N(host_hid_axis)(uint32_t slot, uint32_t axis)
{
	return slot < CTIL_HID_SLOTS && axis < CTIL_HID_AXES ? CTIL_N(hid).axis[axis][slot] : 0;
}

static inline uint8_t CTIL_N(host_hid_key)(uint32_t usage)
{
	if (usage >= CTIL_HID_KEYS)
		return 0;
	return (uint8_t)((CTIL_N(hid).keys && CTIL_N(hid).keys[usage]) | CTIL_N(hid).script_keys[usage]);
}

static inline uint64_t CTIL_N(host_hid_stamp)(uint32_t slot)
{
	return slot < CTIL_HID_SLOTS ? CTIL_N(hid).stamp_ns[slot] : 0;
}

/* the interfaces of src/lib/hosts.lisp, on the abstract state */
uint64_t CTIL_N(host_pad_state)(uint32_t port);
uint32_t CTIL_N(host_pad_axes)(uint32_t port);
uint64_t CTIL_N(host_pointer)(uint32_t panel);
uint32_t CTIL_N(host_key_event)(void);
void CTIL_N(host_pad_script_step)(uint64_t frame);

/* ---- a back end's side (the none back end is hid.c's own) ----
 * pump: the host's input now (events read, their stamps kept); pad: SLOT's buttons and axes as the host has
 * them -> 0, or -1 when the slot has no device; keys: the keys down by usage (CTIL_HID_KEYS bytes, the
 * back end's own array, read in place), or NULL; key_event: the next key event, oldest first, as
 * host_key_event gives it -> 0, or -1 for none; pointer: touch panel PANEL as host_pointer's x and y -> 0,
 * or -1 when not touched; now: the back end's monotonic clock, nanoseconds (its stamps' clock); stamp: the
 * newest event of SLOT's device on that clock */
void CTIL_N(hidb_pump)(void);
int CTIL_N(hidb_pad)(uint32_t slot, uint32_t *buttons, int16_t axis[6]);
const unsigned char *CTIL_N(hidb_keys)(void);
int CTIL_N(hidb_key_event)(uint32_t *event);
int CTIL_N(hidb_pointer)(uint32_t panel, uint32_t *x, uint32_t *y);
uint64_t CTIL_N(hidb_now)(void);
uint64_t CTIL_N(hidb_stamp)(uint32_t slot);

/* the platform's monotonic clock, nanoseconds (unix.c, win32.c, dos.c): the none back end's */
uint64_t CTIL_N(hid_clock_ns)(void);

/* the measured latency (docs/hid.md, "Latency"): for every sample that found a newer host event than the
 * slot's last sample did, the time from the event to the sample, in nanoseconds: the count, the sum, the
 * least and the most */
struct ctil_hid_latency {
	uint64_t n, sum_ns, min_ns, max_ns;
};
extern struct ctil_hid_latency CTIL_N(hid_latency);

#endif
