/* sdl3.c - the sdl3 resolute on SDL 3.
 * SPDX-License-Identifier: GPL-3.0-or-later
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

/* CTIL_SDL3_NO_VULKAN: a build whose GPU host is not Vulkan (XSPE_GPU=voodoo): no surface */
#ifndef CTIL_SDL3_NO_VULKAN
#include <vulkan/vulkan.h>
#endif
#include <SDL3/SDL.h>
#if defined(__APPLE__)
#include <TargetConditionals.h>
#include <SDL3/SDL_metal.h>
#endif
#ifndef CTIL_SDL3_NO_VULKAN
#include <SDL3/SDL_vulkan.h>
#endif

#include "sdl3.h"

static SDL_Window *window;
static int quit;

#ifdef CTIL_SDL3_ICON
/* dist/mascot.svg as PNG, drawn when the binary is built (cmake/icon.cmake) */
#include "xspe_icon.h"

SDL_Surface *CTIL_N(sdl3_icon)(void)
{
	SDL_IOStream *io = SDL_IOFromConstMem(xspe_icon_png, sizeof xspe_icon_png);
	return io ? SDL_LoadPNG_IO(io, true) : NULL;
}
#endif

/* the window's icon, in place of the desktop's default; a binary built without rsvg-convert has none
   (cmake/window.cmake says so when it is configured) */
static void set_icon(void)
{
#ifdef CTIL_SDL3_ICON
	SDL_Surface *icon = CTIL_N(sdl3_icon)();
	if (!icon) {
		SDL_Log(CTIL_NAME ": the window's icon: %s", SDL_GetError());
		return;
	}
	if (!SDL_SetWindowIcon(window, icon))
		SDL_Log(CTIL_NAME ": SDL_SetWindowIcon: %s", SDL_GetError());
	SDL_DestroySurface(icon);
#endif
}

int CTIL_N(sdl3_available)(void)
{
#if defined(__APPLE__)
#if TARGET_OS_IPHONE
	return 1;
#else
	/* Cocoa WindowServer is available on local GUI sessions without DISPLAY or
	 * WAYLAND_DISPLAY. Treat SSH sessions without an explicit SDL_VIDEODRIVER
	 * as headless. */
	return getenv("SDL_VIDEODRIVER") != NULL || getenv("SSH_TTY") == NULL;
#endif
#elif defined(_WIN32)
	return 1;
#else
	return getenv("DISPLAY") != NULL || getenv("WAYLAND_DISPLAY") != NULL;
#endif
}

#if defined(__APPLE__)
static SDL_MetalView metal_view;

int CTIL_N(sdl3_open_metal)(uint32_t width, uint32_t height, uint32_t fullscreen)
{
	/* SIGTERM and SIGINT are the binary's (unix.c's stop_handlers), not an event to poll */
	SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
	if (!SDL_Init(SDL_INIT_VIDEO)) {
		SDL_Log(CTIL_NAME ": SDL_Init: %s", SDL_GetError());
		return -1;
	}
	/* [SDL3MTL]: SDL_WINDOW_METAL attaches a CAMetalLayer-backed view via SDL_Metal_CreateView */
	window = SDL_CreateWindow("", (int)width, (int)height,
				  SDL_WINDOW_METAL | SDL_WINDOW_RESIZABLE | (fullscreen ? SDL_WINDOW_FULLSCREEN : 0));
	if (!window) {
		SDL_Log(CTIL_NAME ": SDL_CreateWindow: %s", SDL_GetError());
		SDL_Quit();
		return -1;
	}
	set_icon();
	metal_view = SDL_Metal_CreateView(window);
	if (!metal_view) {
		SDL_Log(CTIL_NAME ": SDL_Metal_CreateView: %s", SDL_GetError());
		SDL_DestroyWindow(window);
		window = NULL;
		SDL_Quit();
		return -1;
	}
	quit = 0;
	return 0;
}

void *CTIL_N(sdl3_metal_layer)(void)
{
	return metal_view ? SDL_Metal_GetLayer(metal_view) : NULL;
}
#endif

int CTIL_N(sdl3_open)(uint32_t width, uint32_t height, uint32_t fullscreen)
{
	/* SIGTERM and SIGINT are the binary's (unix.c's stop_handlers), not an event to poll */
	SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
	if (!SDL_Init(SDL_INIT_VIDEO)) {
		SDL_Log(CTIL_NAME ": SDL_Init: %s", SDL_GetError());
		return -1;
	}
	/* its title is the run's to write (sdl3_title), right after it opens; full screen is the desktop's mode,
	   at the screen's resolution */
	window = SDL_CreateWindow("", (int)width, (int)height,
				  SDL_WINDOW_VULKAN | SDL_WINDOW_RESIZABLE | (fullscreen ? SDL_WINDOW_FULLSCREEN : 0));
	if (!window) {
		SDL_Log(CTIL_NAME ": SDL_CreateWindow: %s", SDL_GetError());
		return -1;
	}
	set_icon();
	quit = 0;
	return 0;
}

void CTIL_N(sdl3_fit)(uint32_t width, uint32_t height)
{
	SDL_Rect r;
	uint64_t w = width, h = height;
	if (!window)
		return;
	/* the largest size of the mode's shape within the display's usable area */
	if (SDL_GetDisplayUsableBounds(SDL_GetDisplayForWindow(window), &r) && r.w > 0 && r.h > 0 &&
	    (w > (uint64_t)r.w || h > (uint64_t)r.h)) {
		if (w * (uint64_t)r.h > h * (uint64_t)r.w) {
			h = h * (uint64_t)r.w / w;
			w = (uint64_t)r.w;
		} else {
			w = w * (uint64_t)r.h / h;
			h = (uint64_t)r.h;
		}
	}
	if (!SDL_SetWindowSize(window, (int)w, (int)h))
		SDL_Log(CTIL_NAME ": SDL_SetWindowSize(%d, %d): %s", (int)w, (int)h, SDL_GetError());
}

void CTIL_N(sdl3_pixel_size)(uint32_t *width, uint32_t *height)
{
	int w = 0, h = 0;
	if (window && SDL_GetWindowSizeInPixels(window, &w, &h) && w > 0 && h > 0) {
		*width = (uint32_t)w;
		*height = (uint32_t)h;
	}
}

void CTIL_N(sdl3_title)(const char *text)
{
	if (window && !SDL_SetWindowTitle(window, text))
		SDL_Log(CTIL_NAME ": SDL_SetWindowTitle(\"%s\"): %s", text, SDL_GetError());
}

#ifndef CTIL_SDL3_NO_VULKAN
const char *const *CTIL_N(sdl3_instance_extensions)(uint32_t *count)
{
	Uint32 n = 0;
	const char *const *e = SDL_Vulkan_GetInstanceExtensions(&n);
	*count = n;
	return e;
}

int CTIL_N(sdl3_surface)(VkInstance instance, VkSurfaceKHR *surface)
{
	if (!SDL_Vulkan_CreateSurface(window, instance, NULL, surface)) {
		SDL_Log(CTIL_NAME ": SDL_Vulkan_CreateSurface: %s", SDL_GetError());
		return -1;
	}
	return 0;
}
#endif

SDL_Window *CTIL_N(sdl3_window)(void)
{
	return window;
}

static void handle(const SDL_Event *e)
{
	if (e->type == SDL_EVENT_QUIT || e->type == SDL_EVENT_WINDOW_CLOSE_REQUESTED)
		quit = 1;
#ifdef CTIL_INPUT_SDL3
	/* the input back end's (hidsdl.c): keys, gamepads, stamps */
	CTIL_N(sdl3_hid_event)(e);
#endif
}

int CTIL_N(sdl3_poll)(void)
{
	SDL_Event e;
	while (SDL_PollEvent(&e))
		handle(&e);
	return quit;
}

/* ---- a picture in memory shown in a window (the screen resolute: a GPU host with no Vulkan) ---- */

static SDL_Renderer *renderer;
static SDL_Texture *picture;
static uint32_t picture_w, picture_h;

int CTIL_N(sdl3_open_picture)(uint32_t width, uint32_t height)
{
	SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
	if (!SDL_Init(SDL_INIT_VIDEO)) {
		SDL_Log(CTIL_NAME ": SDL_Init: %s", SDL_GetError());
		return -1;
	}
	window = SDL_CreateWindow(CTIL_NAME, (int)width, (int)height, SDL_WINDOW_RESIZABLE);
	if (!window) {
		SDL_Log(CTIL_NAME ": SDL_CreateWindow: %s", SDL_GetError());
		return -1;
	}
	set_icon();
	renderer = SDL_CreateRenderer(window, NULL);
	if (!renderer) {
		SDL_Log(CTIL_NAME ": SDL_CreateRenderer: %s", SDL_GetError());
		return -1;
	}
	quit = 0;
	return 0;
}

int CTIL_N(sdl3_show_picture)(const uint32_t *rgba, uint32_t width, uint32_t height)
{
	if (!renderer || width == 0 || height == 0)
		return -1;
	if (!picture || picture_w != width || picture_h != height) {
		if (picture)
			SDL_DestroyTexture(picture);
		/* R G B A bytes in memory: SDL's ABGR8888 on a little-endian host */
		picture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_STREAMING,
					    (int)width, (int)height);
		if (!picture)
			return -1;
		SDL_SetTextureScaleMode(picture, SDL_SCALEMODE_NEAREST);
		picture_w = width;
		picture_h = height;
	}
	SDL_UpdateTexture(picture, NULL, rgba, (int)(width * 4));
	SDL_RenderClear(renderer);
	SDL_RenderTexture(renderer, picture, NULL, NULL);
	SDL_RenderPresent(renderer);
	return 0;
}

void CTIL_N(sdl3_close)(void)
{
	if (picture)
		SDL_DestroyTexture(picture);
	picture = NULL;
	if (renderer)
		SDL_DestroyRenderer(renderer);
	renderer = NULL;
#if defined(__APPLE__)
	if (metal_view)
		SDL_Metal_DestroyView(metal_view);
	metal_view = NULL;
#endif
	if (window)
		SDL_DestroyWindow(window);
	window = NULL;
	SDL_Quit();
}

/* ---- audio ---- */

#if !defined(CTIL_AUDIO_HOST) || defined(CTIL_AUDIO_SDL3) /* the device: only where SDL 3 is the audio host */

/* The queue between the emulator's blocks and the device's reads is a cushion: too little and a block that
 * comes late leaves the device with nothing (a gap), too much and the sound trails the picture. Its target starts
 * at AUDIO_CUSHION_MIN ms. Each time the device asks for more than is queued, the target goes up by what was
 * missing and a margin, AUDIO_CUSHION_MAX at most, and it comes down AUDIO_CUSHION_FALL ms a second while that
 * does not happen: a loaded host gets a deep queue, an idle one a short delay.
 * The queue is brought to the target by the stream's frequency ratio, never by throwing sound away: blocks pile
 * up while the device opens, and come in a row after the emulator was held up. The ratio follows the queue's
 * level, smoothed over AUDIO_SMOOTH blocks, and is 1 while the level is within a quarter of the target (SDL then
 * resamples nothing); past that it moves AUDIO_RATIO_PER_MS a millisecond, AUDIO_RATIO_MIN to AUDIO_RATIO_MAX.
 * The device starts with the first block: what it takes to begin reading is cushion enough, and any more would
 * pass the cap. A block is dropped only while over the caller's cap is queued.
 * It is off by default ($KIT_AUDIO_QUEUE=adaptive turns it on): in a game that stops to load at a low frame rate
 * it drained the opening's queue to its target, and the first stop found the queue short. Off, the device starts
 * at once, the queue keeps what piled up while it opened, and a block over the cap is dropped. */
#define AUDIO_CUSHION_MIN 40.0f
#define AUDIO_CUSHION_MAX 160.0f
#define AUDIO_CUSHION_MARGIN 10.0f
#define AUDIO_CUSHION_FALL 2.0f     /* ms a second */
#define AUDIO_RATIO_MAX 1.05f
#define AUDIO_RATIO_MIN 0.97f
#define AUDIO_RATIO_PER_MS 0.0005f
#define AUDIO_SMOOTH 128.0f         /* blocks: about 0.7 s */
#define AUDIO_BLOCKS_A_SECOND 187.5f

static SDL_AudioStream *audio;
static int audio_adaptive;                         /* the cushion is on ($KIT_AUDIO_QUEUE=adaptive) */
static SDL_AtomicInt audio_missed;                 /* bytes the device asked for and the queue did not have */
static int audio_started;                          /* the device runs: a block was queued */
static float audio_target = AUDIO_CUSHION_MIN;     /* ms */
static float audio_level = AUDIO_CUSHION_MIN;      /* the queue's smoothed level, ms */
static float audio_ratio = 1.0f, audio_ratio_low = 1.0f, audio_ratio_high = 1.0f, audio_target_high = AUDIO_CUSHION_MIN;
static unsigned long audio_dropped, audio_underruns;
static float audio_silence;                        /* ms the device read with nothing queued */
static uint32_t audio_cap_ms;
static float audio_bpms = 192.0f;                  /* the stream's bytes a millisecond */

float CTIL_N(sdl3_audio_ratio)(float level, float target)
{
	float band = target * 0.25f, past = level - target, r = 1.0f;
	if (past > band)
		r = 1.0f + (past - band) * AUDIO_RATIO_PER_MS;
	else if (past < -band)
		r = 1.0f + (past + band) * AUDIO_RATIO_PER_MS;
	return r > AUDIO_RATIO_MAX ? AUDIO_RATIO_MAX : r < AUDIO_RATIO_MIN ? AUDIO_RATIO_MIN : r;
}

float CTIL_N(sdl3_audio_cushion)(float target, float missed)
{
	float t = missed > 0.0f ? target + missed + AUDIO_CUSHION_MARGIN : target - AUDIO_CUSHION_FALL / AUDIO_BLOCKS_A_SECOND;
	return t > AUDIO_CUSHION_MAX ? AUDIO_CUSHION_MAX : t < AUDIO_CUSHION_MIN ? AUDIO_CUSHION_MIN : t;
}

float CTIL_N(sdl3_audio_rate)(void) { return audio_ratio; }
float CTIL_N(sdl3_audio_target)(void) { return audio_target; }

/* the device is about to read: MORE bytes are missing from the queue */
static void SDLCALL audio_wanted(void *userdata, SDL_AudioStream *stream, int more, int total)
{
	(void)userdata; (void)stream; (void)total;
	if (more > 0)
		SDL_AddAtomicInt(&audio_missed, more);
}

/* at the end of a run that lost sound or changed the stream's rate: what the sink did, with its values */
static void audio_report(void)
{
	if (!audio_dropped && !audio_underruns && audio_ratio_low == 1.0f && audio_ratio_high == 1.0f)
		return;
	printf(CTIL_NAME ": audio out: %lu blocks dropped with over %u ms queued; the device found the queue short %lu "
			 "times (%.0f ms of silence), its target went from %.0f up to %.0f ms; the stream played at %.3f to "
			 "%.3f of its rate (%.0f ms queued, target %.0f ms at the end)\n",
		audio_dropped, (unsigned)audio_cap_ms, audio_underruns, (double)audio_silence, (double)AUDIO_CUSHION_MIN,
		(double)audio_target_high, (double)audio_ratio_low, (double)audio_ratio_high, (double)audio_level,
		(double)audio_target);
	fflush(stdout);
}

int CTIL_N(sdl3_audio_open)(int adaptive)
{
	return CTIL_N(sdl3_audio_open_rate)(adaptive, 48000, 0);
}

#endif

/* a ring's sample format, a code of the audio state's AUD-FORMAT (src/core/audio.lisp): s16le, s16be, s8, u8 */
static SDL_AudioFormat audio_format(uint32_t code, int *width)
{
	static const SDL_AudioFormat f[] = { SDL_AUDIO_S16LE, SDL_AUDIO_S16BE, SDL_AUDIO_S8, SDL_AUDIO_U8 };
	if (code > 3)
		code = 0;
	*width = code >= 2 ? 1 : 2;
	return f[code];
}

#if !defined(CTIL_AUDIO_HOST) || defined(CTIL_AUDIO_SDL3) /* the device: only where SDL 3 is the audio host */
int CTIL_N(sdl3_audio_open_rate)(int adaptive, uint32_t rate, uint32_t format)
{
	int width;
	static int reported;
	SDL_AudioSpec spec;
	if (audio)
		return 0;
	if (!SDL_InitSubSystem(SDL_INIT_AUDIO)) {
		SDL_Log(CTIL_NAME ": SDL audio: %s", SDL_GetError());
		return -1;
	}
	spec.format = audio_format(format, &width);
	spec.channels = 2;
	spec.freq = (int)rate;
	audio_bpms = (float)rate * 2.0f * (float)width / 1000.0f;
	/* adaptive, opened paused: sdl3_audio_push starts the device with the first block */
	audio = SDL_OpenAudioDeviceStream(SDL_AUDIO_DEVICE_DEFAULT_PLAYBACK, &spec, adaptive ? audio_wanted : NULL, NULL);
	if (!audio) {
		SDL_Log(CTIL_NAME ": SDL_OpenAudioDeviceStream: %s", SDL_GetError());
		return -1;
	}
	audio_adaptive = adaptive;
	audio_ratio = 1.0f;
	if (!adaptive) {
		SDL_ResumeAudioStreamDevice(audio);
		return 0;
	}
	SDL_SetAtomicInt(&audio_missed, 0);
	audio_started = 0;
	audio_target = audio_target_high = audio_level = AUDIO_CUSHION_MIN;
	audio_ratio = audio_ratio_low = audio_ratio_high = 1.0f;
	audio_dropped = audio_underruns = 0;
	audio_silence = 0.0f;
	if (!reported) {
		reported = 1;
		atexit(audio_report);
	}
	return 0;
}

/* bytes SDL has let go of that were queued by reference (SDL_PutAudioStreamDataNoCopy's callback) */
static SDL_AtomicInt audio_released;

static void SDLCALL audio_done(void *userdata, const void *buf, int buflen)
{
	(void)userdata; (void)buf;
	SDL_AddAtomicInt(&audio_released, buflen);
}

uint32_t CTIL_N(sdl3_audio_released)(void)
{
	return (uint32_t)SDL_GetAtomicInt(&audio_released);
}

/* the frames queued, copied or, with NOCOPY, by reference until audio_done says SDL let them go -> 1, or 0 dropped */
static int audio_put(const void *frames, uint32_t n, uint32_t max_ms, int nocopy)
{
	int queued, missed;
	float r;
	if (!audio)
		return 0;
	/* RATE frames of 4 bytes a second: 192 bytes a millisecond at 48 kHz */
	queued = SDL_GetAudioStreamQueued(audio);
	if (!audio_adaptive) {
		if (queued > (int)(max_ms * audio_bpms))
			return 0;
		return nocopy ? SDL_PutAudioStreamDataNoCopy(audio, frames, (int)n, audio_done, NULL)
		              : SDL_PutAudioStreamData(audio, frames, (int)n);
	}
	missed = SDL_SetAtomicInt(&audio_missed, 0);
	if (missed > 0) {
		audio_underruns++;
		audio_silence += (float)missed / audio_bpms;
	}
	audio_target = CTIL_N(sdl3_audio_cushion)(audio_target, (float)missed / audio_bpms);
	if (audio_target > audio_target_high)
		audio_target_high = audio_target;
	audio_level += ((float)queued / audio_bpms - audio_level) / AUDIO_SMOOTH;
	/* in steps of 0.001, so that a level that wanders sets the ratio now and then, not at every block */
	r = (float)(int)(CTIL_N(sdl3_audio_ratio)(audio_level, audio_target) * 1000.0f + 0.5f) / 1000.0f;
	if (r != audio_ratio && SDL_SetAudioStreamFrequencyRatio(audio, r)) {
		audio_ratio = r;
		if (r < audio_ratio_low)
			audio_ratio_low = r;
		if (r > audio_ratio_high)
			audio_ratio_high = r;
	}
	audio_cap_ms = max_ms;
	if (queued > (int)(max_ms * audio_bpms)) {
		audio_dropped++;
		return 0;
	}
	if (!(nocopy ? SDL_PutAudioStreamDataNoCopy(audio, frames, (int)n, audio_done, NULL)
	             : SDL_PutAudioStreamData(audio, frames, (int)n)))
		return 0;
	if (!audio_started) {
		audio_started = 1;
		SDL_ResumeAudioStreamDevice(audio);
	}
	return 1;
}

void CTIL_N(sdl3_audio_push)(const void *frames, uint32_t n, uint32_t max_ms)
{
	(void)audio_put(frames, n, max_ms, 0);
}

int CTIL_N(sdl3_audio_push_ref)(const void *frames, uint32_t n, uint32_t max_ms)
{
	return audio_put(frames, n, max_ms, 1);
}

#endif

/* ---- a stream on its own: SDL's conversion with no device (KIT_AUDIO_MIX=os with KIT_AUDIO_OUT) ---- */

static SDL_AudioStream *conv;

int CTIL_N(sdl3_audio_convert_open)(uint32_t in_rate, uint32_t out_rate, uint32_t format)
{
	SDL_AudioSpec src, dst;
	int width;
	src.format = dst.format = audio_format(format, &width);
	src.channels = dst.channels = 2;
	src.freq = (int)in_rate;
	dst.freq = (int)out_rate;
	conv = SDL_CreateAudioStream(&src, &dst);
	if (!conv) {
		SDL_Log(CTIL_NAME ": SDL_CreateAudioStream: %s", SDL_GetError());
		return -1;
	}
	return 0;
}

int CTIL_N(sdl3_audio_convert)(const void *frames, uint32_t n, void *out, uint32_t max)
{
	int got;
	if (!conv || !SDL_PutAudioStreamData(conv, frames, (int)n))
		return 0;
	got = SDL_GetAudioStreamData(conv, out, (int)max);
	return got < 0 ? 0 : got;
}

#if !defined(CTIL_AUDIO_HOST) || defined(CTIL_AUDIO_SDL3) /* the device: only where SDL 3 is the audio host */
void CTIL_N(sdl3_audio_close)(void)
{
	if (audio) {
		SDL_DestroyAudioStream(audio);
		audio = NULL;
		SDL_QuitSubSystem(SDL_INIT_AUDIO);
	}
}
#endif
