/* screen.h - the screen resolute: a picture in memory shown on the platform (screen.c).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * src/present/vdhosts.lisp's defhosts: the output of a build whose GPU host has no window of its
 * own (XSPE_GPU=sw, i915, sgx, pica; voodoo with no card). The picture is stored in place: HOST-SCR-BEGIN takes
 * the window's own memory for it from the build's window host (tools/ctil/resolute/window: an X11 MIT-SHM
 * segment, a Win32 DIB section, an SDL streaming texture, the platform's direct display), and HOST-SCR-PUT,
 * inline here, is one store into it in the window's pixel order (CTIL_WIN_PIC): no copy between the presenter's
 * pixels and the window system (docs/window.md, "Present paths"). Offscreen (--headless, a build with no window
 * host) the memory is the screen's own: the last picture kept for a shot, and each one written as a PPM to
 * <PREFIX>_PRESENT_DUMP=<dir> (frame-NNNNN.ppm), as the vulkan resolute's device layer does.
 */
#ifndef CTIL_SCREEN_H
#define CTIL_SCREEN_H

#include <stdint.h>

#include "ctilrt.h"
#include "../window/window.h"

/* where the picture being put goes: PIX, CAP pixels of it, BGRX 1 when it is in B G R X order (the window's) */
struct ctil_screen {
	uint32_t *pix;
	uint32_t cap, bgrx;
};
extern struct ctil_screen CTIL_N(scr);

/* MODE 0 a window when a display is there, else offscreen; 1 a window; 2 offscreen -> 0, -2 no
 * window could be opened, -5 a display is there and this build has no window (XSPE_WINDOW_HOST=none) */
int32_t CTIL_N(host_scr_open)(uint32_t width, uint32_t height, uint32_t mode);
/* the next picture is WIDTH x HEIGHT: its memory from here (the window's, or the screen's own) */
void CTIL_N(host_scr_begin)(uint32_t width, uint32_t height);
/* a pixel past the memory taken: the screen's own memory grown to hold it (a presenter that began no picture) */
void CTIL_N(scr_put_far)(uint32_t i, uint32_t rgba);
/* pixel I of the next picture, R in the low byte, alpha in the top: a store, in place */
static inline void CTIL_N(host_scr_put)(uint32_t i, uint32_t rgba)
{
	struct ctil_screen *s = &CTIL_N(scr);
	if (i < s->cap)
		s->pix[i] = s->bgrx ? CTIL_WIN_PIC(rgba) : rgba;
	else
		CTIL_N(scr_put_far)(i, rgba);
}
/* the picture of WIDTH x HEIGHT pixels (rows packed) shown -> 0, or -1 */
int32_t CTIL_N(host_scr_show)(uint32_t width, uint32_t height);
/* the window's events -> 1 once it was asked to close */
int32_t CTIL_N(host_scr_poll)(void);
/* the window's title, a character a call, 0 ending it (the window state's) */
void CTIL_N(host_scr_title)(uint32_t c);
/* the last picture shown as a PPM at PATH -> 0, or -1 */
int32_t CTIL_N(host_scr_dump)(const char *path);
void CTIL_N(host_scr_close)(void);

#endif
