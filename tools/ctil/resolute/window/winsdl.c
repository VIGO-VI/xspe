/* winsdl.c - the sdl3 window back end (XSPE_WINDOW_HOST=sdl3, or sdl): the abstract window state (window.h) on
 * SDL 3's window.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Compiled only in a build whose window host is sdl3 (cmake/kit.cmake, CTIL_WINDOW_SDL3), beside the sdl3
 * resolute (sdl3.c: audio, and the input back end's events). [SDL3]
 *
 * The pump: SDL_PumpEvents, never SDL_WaitEvent, then sdl3.c's poll, which drains SDL's queue for the input back
 * end. The window's own events reach the state through an event watch (SDL_AddEventWatch): SDL calls it as each
 * event enters the queue, on the thread that pumps, with the event's own SDL_GetTicksNS stamp, so the state sees
 * every window event whichever reader drains the queue, and copies none.
 *
 * Present paths (docs/window.md): Vulkan, SDL_Vulkan_CreateSurface (the platform's own surface underneath: xlib
 * or xcb, win32, wayland); a picture in memory, a streaming texture that the screen resolute's stores go into in
 * place (SDL_LockTexture), then SDL's renderer: the texture's upload (one copy, SDL's or the driver's) and the
 * scale to the window (a draw). On Windows SDL's own window procedure runs DefWindowProc's modal move and size
 * loop, during which the pump does not return (the win_raw back end's pump thread avoids that).
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#ifndef CTIL_SDL3_NO_VULKAN
#include <vulkan/vulkan.h>
#endif
#include <SDL3/SDL.h>
#ifndef CTIL_SDL3_NO_VULKAN
#include <SDL3/SDL_vulkan.h>
#endif

#include "window.h"
#include "sdl3.h"

static SDL_Window *window;
static SDL_Renderer *renderer;
static SDL_Texture *picture;
static uint32_t picture_w, picture_h;
static int locked;
static uint32_t asked_mode;      /* the full-screen mode last asked for: SDL's events say only full screen or not */

uint64_t CTIL_N(win_now_ns)(void)
{
	return SDL_GetTicksNS();
}

int CTIL_N(win_available)(void)
{
	return CTIL_N(sdl3_available)();
}

/* the display's refresh, mHz; 0 unknown */
static uint32_t refresh_mhz(void)
{
	const SDL_DisplayMode *m = SDL_GetCurrentDisplayMode(SDL_GetDisplayForWindow(window));
	return m && m->refresh_rate > 0 ? (uint32_t)(m->refresh_rate * 1000.0f + 0.5f) : 0;
}

static uint32_t pixels_now(void)
{
	int w = 0, h = 0;
	SDL_GetWindowSizeInPixels(window, &w, &h);
	return (uint32_t)(w & 0xFFFF) | (uint32_t)(h & 0xFFFF) << 16;
}

/* the window's events as SDL queues them (an event watch: the pumping thread, in order) */
static bool SDLCALL watch(void *userdata, SDL_Event *e)
{
	uint64_t ns = e->common.timestamp;
	(void)userdata;
	if (e->type == SDL_EVENT_QUIT) {
		CTIL_N(win_note)(CTIL_WIN_EV_CLOSE, 0, ns);
		return true;
	}
	if (!window || e->type < SDL_EVENT_WINDOW_FIRST || e->type > SDL_EVENT_WINDOW_LAST ||
	    e->window.windowID != SDL_GetWindowID(window))
		return true;
	switch (e->type) {
	case SDL_EVENT_WINDOW_PIXEL_SIZE_CHANGED:
		CTIL_N(win_note)(CTIL_WIN_EV_RESIZE, (uint32_t)(e->window.data1 & 0xFFFF) |
				 (uint32_t)(e->window.data2 & 0xFFFF) << 16, ns);
		break;
	case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
		CTIL_N(win_note)(CTIL_WIN_EV_CLOSE, 0, ns);
		break;
	case SDL_EVENT_WINDOW_FOCUS_GAINED:
	case SDL_EVENT_WINDOW_FOCUS_LOST:
		CTIL_N(win_note)(CTIL_WIN_EV_FOCUS, e->type == SDL_EVENT_WINDOW_FOCUS_GAINED, ns);
		break;
	case SDL_EVENT_WINDOW_MINIMIZED:
	case SDL_EVENT_WINDOW_RESTORED:
		CTIL_N(win_note)(CTIL_WIN_EV_MINIMISE, e->type == SDL_EVENT_WINDOW_MINIMIZED, ns);
		break;
	case SDL_EVENT_WINDOW_ENTER_FULLSCREEN:
		CTIL_N(win_note)(CTIL_WIN_EV_MODE, asked_mode ? asked_mode : CTIL_WIN_BORDERLESS, ns);
		break;
	case SDL_EVENT_WINDOW_LEAVE_FULLSCREEN:
		CTIL_N(win_note)(CTIL_WIN_EV_MODE, CTIL_WIN_WINDOWED, ns);
		break;
	case SDL_EVENT_WINDOW_DISPLAY_SCALE_CHANGED:
		CTIL_N(win_note)(CTIL_WIN_EV_SCALE, (uint32_t)(SDL_GetWindowDisplayScale(window) * 65536.0f + 0.5f), ns);
		break;
	case SDL_EVENT_WINDOW_DISPLAY_CHANGED:
		CTIL_N(win_note)(CTIL_WIN_EV_REFRESH, refresh_mhz(), ns);
		break;
	default:
		break;
	}
	return true;
}

int CTIL_N(win_open)(uint32_t width, uint32_t height, uint32_t flags)
{
	SDL_WindowFlags wf = SDL_WINDOW_RESIZABLE | SDL_WINDOW_HIGH_PIXEL_DENSITY;
	uint64_t ns;
	if (window)
		return 0;
	/* SIGTERM and SIGINT are the binary's (unix.c's stop_handlers), not an event to poll */
	SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1");
	if (!SDL_InitSubSystem(SDL_INIT_VIDEO)) {
		SDL_Log(CTIL_NAME ": SDL_Init: %s", SDL_GetError());
		return -1;
	}
	if (flags & CTIL_WIN_OPEN_VULKAN)
		wf |= SDL_WINDOW_VULKAN;
	if (flags & CTIL_WIN_OPEN_METAL)
		wf |= SDL_WINDOW_METAL;
	/* full screen is the desktop's mode, borderless over the display (SDL's default full screen) */
	if (flags & CTIL_WIN_OPEN_FULLSCREEN) {
		wf |= SDL_WINDOW_FULLSCREEN;
		asked_mode = CTIL_WIN_BORDERLESS;
	}
	/* its title is the run's to write (host-win-title), right after it opens */
	window = SDL_CreateWindow("", (int)width, (int)height, wf);
	if (!window) {
		SDL_Log(CTIL_NAME ": SDL_CreateWindow: %s", SDL_GetError());
		return -1;
	}
#ifdef CTIL_SDL3_ICON
	{
		SDL_Surface *icon = CTIL_N(sdl3_icon)();
		if (icon) {
			SDL_SetWindowIcon(window, icon);
			SDL_DestroySurface(icon);
		}
	}
#endif
	if (flags & CTIL_WIN_OPEN_PICTURE) {
		renderer = SDL_CreateRenderer(window, NULL);
		if (!renderer) {
			SDL_Log(CTIL_NAME ": SDL_CreateRenderer: %s", SDL_GetError());
			SDL_DestroyWindow(window);
			window = NULL;
			return -1;
		}
		SDL_SetRenderVSync(renderer, 1);
	}
	CTIL_N(win_reset)();
	ns = SDL_GetTicksNS();
	CTIL_N(win_note)(CTIL_WIN_EV_SCALE, (uint32_t)(SDL_GetWindowDisplayScale(window) * 65536.0f + 0.5f), ns);
	CTIL_N(win_note)(CTIL_WIN_EV_RESIZE, pixels_now(), ns);
	CTIL_N(win_note)(CTIL_WIN_EV_REFRESH, refresh_mhz(), ns);
	if (flags & CTIL_WIN_OPEN_FULLSCREEN)
		CTIL_N(win_note)(CTIL_WIN_EV_MODE, CTIL_WIN_BORDERLESS, ns);
	if (SDL_GetWindowFlags(window) & SDL_WINDOW_INPUT_FOCUS)
		CTIL_N(win_note)(CTIL_WIN_EV_FOCUS, 1, ns);
	CTIL_N(win).flags |= CTIL_WIN_OPEN;
	SDL_AddEventWatch(watch, NULL);
	return 0;
}

void CTIL_N(win_close)(void)
{
	if (!window)
		return;
	SDL_RemoveEventWatch(watch, NULL);
	if (picture)
		SDL_DestroyTexture(picture);
	picture = NULL;
	picture_w = picture_h = 0;
	locked = 0;
	if (renderer)
		SDL_DestroyRenderer(renderer);
	renderer = NULL;
	SDL_DestroyWindow(window);
	window = NULL;
	CTIL_N(win).flags &= ~(uint32_t)CTIL_WIN_OPEN;
	SDL_QuitSubSystem(SDL_INIT_VIDEO);
}

/* the size W x H (logical), or the largest of its shape the display's usable area takes */
static void fit(uint32_t width, uint32_t height)
{
	SDL_Rect r;
	uint64_t w = width, h = height;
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

/* the wants, those that changed since the last pump; the window system's answers come back as events */
static void apply_wants(void)
{
	struct ctil_window_state *s = &CTIL_N(win);
	uint32_t m = s->want[CTIL_WIN_WANT_MODE], c = s->want[CTIL_WIN_WANT_CURSOR], f = s->want[CTIL_WIN_WANT_FIT];
	if (s->want_serial == s->applied)
		return;
	s->applied = s->want_serial;
	if (m <= CTIL_WIN_BORDERLESS && m != s->mode) {
		asked_mode = m;
		if (m == CTIL_WIN_FULLSCREEN) {
			/* exclusive: the display's own mode, set */
			const SDL_DisplayMode *dm = SDL_GetDesktopDisplayMode(SDL_GetDisplayForWindow(window));
			SDL_SetWindowFullscreenMode(window, dm);
		} else if (m == CTIL_WIN_BORDERLESS)
			SDL_SetWindowFullscreenMode(window, NULL);
		SDL_SetWindowFullscreen(window, m != CTIL_WIN_WINDOWED);
	}
	if (f && s->mode == CTIL_WIN_WINDOWED) {
		fit(f & 0xFFFF, f >> 16);
		s->want[CTIL_WIN_WANT_FIT] = 0;
	}
	if (c & 1)
		SDL_HideCursor();
	else
		SDL_ShowCursor();
	SDL_SetWindowRelativeMouseMode(window, (c & 2) != 0);
	s->flags = (s->flags & ~(uint32_t)(CTIL_WIN_CURSOR_HIDDEN | CTIL_WIN_CURSOR_CAPTURED)) |
		   (c & 1 ? CTIL_WIN_CURSOR_HIDDEN : 0) | (c & 2 ? CTIL_WIN_CURSOR_CAPTURED : 0);
	/* SDL's renderer has vsync or none: the picture's present mode (the Vulkan presenter sets its own) */
	if (renderer && s->want[CTIL_WIN_WANT_PRESENT] <= CTIL_WIN_IMMEDIATE) {
		int v = s->want[CTIL_WIN_WANT_PRESENT] == CTIL_WIN_IMMEDIATE ? 0 : 1;
		if (SDL_SetRenderVSync(renderer, v))
			s->present = v ? CTIL_WIN_FIFO : CTIL_WIN_IMMEDIATE;
	}
}

uint32_t CTIL_N(win_pump)(void)
{
	uint32_t head = CTIL_N(win).head;
	CTIL_N(win_note_injected)();
	if (window) {
		SDL_PumpEvents();
		/* the queue drained for the input back end (sdl3.c's handle); the window's events were noted as they came */
		CTIL_N(sdl3_poll)();
		apply_wants();
		if (CTIL_N(win).title_serial != CTIL_N(win).title_applied) {
			CTIL_N(win).title_applied = CTIL_N(win).title_serial;
			if (!SDL_SetWindowTitle(window, CTIL_N(win).title))
				SDL_Log(CTIL_NAME ": SDL_SetWindowTitle(\"%s\"): %s", CTIL_N(win).title, SDL_GetError());
		}
	}
	return CTIL_N(win).head - head;
}

uint32_t *CTIL_N(win_pic_begin)(uint32_t width, uint32_t height)
{
	void *pixels;
	int pitch;
	if (!renderer || width == 0 || height == 0)
		return NULL;
	if (locked) {
		SDL_UnlockTexture(picture);
		locked = 0;
	}
	if (!picture || picture_w != width || picture_h != height) {
		if (picture)
			SDL_DestroyTexture(picture);
		/* R G B A bytes in memory: SDL's ABGR8888 on a little-endian host, the description's order */
		picture = SDL_CreateTexture(renderer, SDL_PIXELFORMAT_RGBA32, SDL_TEXTUREACCESS_STREAMING, (int)width,
					    (int)height);
		if (!picture)
			return NULL;
		SDL_SetTextureScaleMode(picture, SDL_SCALEMODE_NEAREST);
		picture_w = width;
		picture_h = height;
	}
	if (!SDL_LockTexture(picture, NULL, &pixels, &pitch))
		return NULL;
	locked = 1;
	/* rows packed, as the stores have them; a texture with padded rows takes the screen's copy instead */
	if ((uint32_t)pitch != width * 4) {
		SDL_UnlockTexture(picture);
		locked = 0;
		return NULL;
	}
	return pixels;
}

int CTIL_N(win_pic_show)(uint32_t width, uint32_t height)
{
	if (!renderer || !picture || width != picture_w || height != picture_h)
		return -1;
	if (locked) {
		SDL_UnlockTexture(picture);
		locked = 0;
	}
	SDL_RenderClear(renderer);
	SDL_RenderTexture(renderer, picture, NULL, NULL);
	SDL_RenderPresent(renderer);
	return 0;
}

void *CTIL_N(win_native)(uint32_t what)
{
	return what == CTIL_WIN_NATIVE_SDL ? (void *)window : NULL;
}

#ifndef CTIL_SDL3_NO_VULKAN
const char *const *CTIL_N(win_vk_extensions)(uint32_t *count)
{
	Uint32 n = 0;
	const char *const *e = SDL_Vulkan_GetInstanceExtensions(&n);
	*count = n;
	return e;
}

int CTIL_N(win_vk_surface)(VkInstance instance, VkSurfaceKHR *surface)
{
	if (!SDL_Vulkan_CreateSurface(window, instance, NULL, surface)) {
		SDL_Log(CTIL_NAME ": SDL_Vulkan_CreateSurface: %s", SDL_GetError());
		return -1;
	}
	return 0;
}
#endif

int CTIL_N(win_dxgi_hwnd)(void **out)
{
	(void)out;
	fprintf(stderr, "window: a DXGI swapchain's window is the win_raw back end's (XSPE_WINDOW_HOST=win)\n");
	return -1;
}

int CTIL_N(win_metal_layer)(void **out)
{
	(void)out;
	fprintf(stderr, "window: Metal's layer is still the sdl3 resolute's own (metal/present.m, sdl3_open_metal)\n");
	return -1;
}

int CTIL_N(win_dmabuf_present)(int fd, uint32_t width, uint32_t height, uint32_t stride, uint32_t fourcc)
{
	(void)fd;
	(void)width;
	(void)height;
	(void)stride;
	(void)fourcc;
	fprintf(stderr, "window: a dma-buf's present is not done on SDL 3\n");
	return -1;
}
