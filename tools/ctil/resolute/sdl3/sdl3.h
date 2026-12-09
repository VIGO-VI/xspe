/* sdl3.h - the sdl3 resolute: the window the presenter shows frames in, and audio out.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * No description code calls SDL directly: the vulkan or metal resolute's device
 * layer (tools/ctil/resolute/vulkan/present.c or tools/ctil/resolute/metal/present.m,
 * built with CTIL_HAVE_SDL3) opens the window, takes the surface or CAMetalLayer
 * from here, and polls the window's events. The description sees the window only
 * as a mode of host-vkp-open / host-mtlp-open.
 */
#ifndef CTIL_SDL3_H
#define CTIL_SDL3_H

#include <stdint.h>

#include "ctilrt.h"

/* Audio (built with CTIL_HAVE_SDL3, the unix resolute's mixer calls these):
 * the guest's output as 48 kHz stereo signed 16-bit little-endian, to SDL's
 * default playback device. */
/* open the device stream -> 0, or -1 (no audio device: frames are dropped). ADAPTIVE 0, the default
 * ($KIT_AUDIO_QUEUE unset): the device starts at once and the queue stays as deep as it filled while the device
 * opened; 1 ($KIT_AUDIO_QUEUE=adaptive): the cushion of sdl3.c, "audio" */
int CTIL_N(sdl3_audio_open)(int adaptive);
/* the same for frames at RATE in FORMAT (the audio state's ring, src/lib/audout.lisp; a code of AUD-FORMAT: 0 s16le,
 * 1 s16be, 2 s8, 3 u8): SDL converts them to the device's */
int CTIL_N(sdl3_audio_open_rate)(int adaptive, uint32_t rate, uint32_t format);
/* SDL's own conversion with no device (KIT_AUDIO_MIX=os written to KIT_AUDIO_OUT): stereo FORMAT (as above) from
 * IN_RATE to OUT_RATE -> 0, or -1; then each call converts N bytes of frames, at most MAX bytes out -> the bytes out (SDL keeps
 * what its resampler still needs) */
int CTIL_N(sdl3_audio_convert_open)(uint32_t in_rate, uint32_t out_rate, uint32_t format);
int CTIL_N(sdl3_audio_convert)(const void *frames, uint32_t n, void *out, uint32_t max);
/* queue N bytes of frames; dropped while more than MAX_MS are queued. Adaptive, the device starts with the first
 * block; the stream's frequency ratio then holds the queue at its target, which each underrun of the device
 * raises */
void CTIL_N(sdl3_audio_push)(const void *frames, uint32_t n, uint32_t max_ms);
/* the same with no copy (SDL_PutAudioStreamDataNoCopy, SDL 3.4): the N bytes stay SDL's until
 * sdl3_audio_released has counted them -> 1, or 0 dropped (the caller owns them again at once) */
int CTIL_N(sdl3_audio_push_ref)(const void *frames, uint32_t n, uint32_t max_ms);
/* the bytes SDL has let go of since the stream opened (a 32-bit count that wraps) */
uint32_t CTIL_N(sdl3_audio_released)(void);
/* the frequency ratio for a queue whose smoothed level is LEVEL ms and whose target is TARGET ms: 1 within a
 * quarter of the target, 0.97 to 1.05 */
float CTIL_N(sdl3_audio_ratio)(float level, float target);
/* the target after a block: raised by MISSED ms and a margin when the device found the queue that short, else
 * lowered a little; 40 to 160 ms */
float CTIL_N(sdl3_audio_cushion)(float target, float missed);
/* the stream's frequency ratio and the queue's target now */
float CTIL_N(sdl3_audio_rate)(void);
float CTIL_N(sdl3_audio_target)(void);
void CTIL_N(sdl3_audio_close)(void);

/* The window's icon (built with CTIL_SDL3_ICON: dist/mascot.svg drawn when the binary is built, cmake/icon.cmake)
 * as a new surface the caller destroys, or NULL with SDL_GetError() saying why; sdl3_open and sdl3_open_picture
 * give it to their window */
struct SDL_Surface *CTIL_N(sdl3_icon)(void);

/* The window, NULL without one (the input back end, hidsdl.c, asks for its keyboard and mouse) */
struct SDL_Window *CTIL_N(sdl3_window)(void);
/* an event of the window's poll, to the input back end (XSPE_INPUT_HOST=sdl3: CTIL_INPUT_SDL3, hidsdl.c) */
union SDL_Event;
void CTIL_N(sdl3_hid_event)(const union SDL_Event *e);

/* A picture in memory (the screen resolute, tools/ctil/resolute/screen: a build whose GPU host
 * is not Vulkan): a window of WIDTH x HEIGHT with a renderer -> 0, or -1; then each picture, R G B
 * A bytes, WIDTH x HEIGHT, rows packed, scaled to the window -> 0, or -1. sdl3_poll and sdl3_close
 * serve it too. */
int CTIL_N(sdl3_open_picture)(uint32_t width, uint32_t height);
int CTIL_N(sdl3_show_picture)(const uint32_t *rgba, uint32_t width, uint32_t height);
/* 1 when a display can be opened (a window makes sense) */
int CTIL_N(sdl3_available)(void);
/* the window at WIDTH x HEIGHT, or the largest size of that shape its display's usable area takes */
void CTIL_N(sdl3_fit)(uint32_t width, uint32_t height);
/* the window's size in pixels to WIDTH and HEIGHT (left as they are without a window) */
void CTIL_N(sdl3_pixel_size)(uint32_t *width, uint32_t *height);
/* the window's title is TEXT from now on; a failure is said */
void CTIL_N(sdl3_title)(const char *text);
/* handle the window's events -> 1 once it was asked to close */
int CTIL_N(sdl3_poll)(void);
void CTIL_N(sdl3_close)(void);

#if defined(__APPLE__) || defined(CTIL_SDL3_METAL)
/* open a Metal window of WIDTH x HEIGHT, or full screen (FULLSCREEN 1) -> 0, or -1 */
int CTIL_N(sdl3_open_metal)(uint32_t width, uint32_t height, uint32_t fullscreen);
/* the backing CAMetalLayer pointer for the open Metal window, or NULL */
void *CTIL_N(sdl3_metal_layer)(void);
#endif

#ifdef VK_VERSION_1_0
/* open a window of WIDTH x HEIGHT, or full screen at the screen's resolution (FULLSCREEN 1) -> 0, or -1 */
int CTIL_N(sdl3_open)(uint32_t width, uint32_t height, uint32_t fullscreen);
/* the instance extensions a surface of the window needs */
const char *const *CTIL_N(sdl3_instance_extensions)(uint32_t *count);
/* the window's surface -> 0, or -1 */
int CTIL_N(sdl3_surface)(VkInstance instance, VkSurfaceKHR *surface);
#endif

#endif
