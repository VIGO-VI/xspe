/* hidsdl.c - the sdl3 input back end (XSPE_INPUT_HOST=sdl3): the abstract HID state (tools/ctil/resolute/hid)
 * from SDL 3's gamepads, keyboard and mouse.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Compiled only in a build whose input host is sdl3 (cmake/kit.cmake, CTIL_INPUT_SDL3). Its functions are
 * hid.h's back end side; the window's events come here from sdl3.c's poll (sdl3_hid_event).
 *
 * In place, with no copy of an event: the keyboard's state is SDL's own array (SDL_GetKeyboardState, indexed
 * by scancode, which is the key's USB HID usage, page 07h [SDL3PAD] [HID-UT]); a gamepad's buttons and axes
 * are read from SDL's state of the device (SDL_GetGamepadButton, SDL_GetGamepadAxis) at the guest's sample,
 * after SDL_PumpEvents has read the devices. The events serve only for their stamps (SDL_CommonEvent's
 * timestamp, SDL_GetTicksNS's clock) and for the key events' order, which a guest keyboard's FIFO keeps.
 *
 * Slots: slot 0 is the first gamepad and, while the window has focus, the keyboard as a pad; slot k the
 * (k+1)th gamepad, in the order SDL found them.
 */
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>

#include <SDL3/SDL.h>

#include "sdl3.h"
#include "../hid/hid.h"

static SDL_Gamepad *pads[CTIL_HID_SLOTS];
static uint64_t pad_stamp[CTIL_HID_SLOTS];
static int input_ready;

/* the window's key events, for hidb_key_event: oldest first */
static uint32_t keys_queued[256];
static unsigned keys_at, keys_n;

/* SDL's modifiers as the HID boot report's byte: left Ctrl, Shift, Alt, GUI, then the right ones */
static uint32_t hid_mods(SDL_Keymod m)
{
	return (m & SDL_KMOD_LCTRL ? 0x01u : 0) | (m & SDL_KMOD_LSHIFT ? 0x02u : 0) | (m & SDL_KMOD_LALT ? 0x04u : 0) |
	       (m & SDL_KMOD_LGUI ? 0x08u : 0) | (m & SDL_KMOD_RCTRL ? 0x10u : 0) | (m & SDL_KMOD_RSHIFT ? 0x20u : 0) |
	       (m & SDL_KMOD_RALT ? 0x40u : 0) | (m & SDL_KMOD_RGUI ? 0x80u : 0);
}

static int slot_of(SDL_JoystickID id)
{
	int i;
	for (i = 0; i < CTIL_HID_SLOTS; i++)
		if (pads[i] && SDL_GetGamepadID(pads[i]) == id)
			return i;
	return -1;
}

static void pad_open(SDL_JoystickID id)
{
	int i;
	if (slot_of(id) >= 0)
		return;
	for (i = 0; i < CTIL_HID_SLOTS; i++)
		if (!pads[i]) {
			pads[i] = SDL_OpenGamepad(id);
			return;
		}
}

/* an event of the window's poll (sdl3.c): a key queued, a gamepad opened or closed, a stamp kept */
void CTIL_N(sdl3_hid_event)(const SDL_Event *e)
{
	int s;
	switch (e->type) {
	case SDL_EVENT_KEY_DOWN:
	case SDL_EVENT_KEY_UP:
		pad_stamp[0] = e->key.timestamp;
		/* an SDL scancode is the key's USB HID usage (page 7); those past the keyboard page's E7h are not keys */
		if (e->key.scancode == SDL_SCANCODE_UNKNOWN || (unsigned)e->key.scancode > 0xE7 || keys_n == 256)
			return;
		keys_queued[(keys_at + keys_n++) & 255] =
			(uint32_t)e->key.scancode | (e->key.down ? 1u << 16 : 0) | hid_mods(e->key.mod) << 24;
		return;
	case SDL_EVENT_GAMEPAD_ADDED:
		pad_open(e->gdevice.which);
		return;
	case SDL_EVENT_GAMEPAD_REMOVED:
		s = slot_of(e->gdevice.which);
		if (s >= 0) {
			SDL_CloseGamepad(pads[s]);
			pads[s] = NULL;
		}
		return;
	case SDL_EVENT_GAMEPAD_BUTTON_DOWN:
	case SDL_EVENT_GAMEPAD_BUTTON_UP:
		s = slot_of(e->gbutton.which);
		if (s >= 0)
			pad_stamp[s] = e->gbutton.timestamp;
		return;
	case SDL_EVENT_GAMEPAD_AXIS_MOTION:
		s = slot_of(e->gaxis.which);
		if (s >= 0)
			pad_stamp[s] = e->gaxis.timestamp;
		return;
	default:
		return;
	}
}

static int input_open(void)
{
	if (!input_ready) {
		input_ready = SDL_InitSubSystem(SDL_INIT_GAMEPAD) ? 1 : -1;
		if (input_ready > 0) {
			int n = 0, i;
			SDL_JoystickID *ids = SDL_GetGamepads(&n);
			for (i = 0; ids && i < n; i++)
				pad_open(ids[i]);
			SDL_free(ids);
		}
	}
	return input_ready > 0;
}

void CTIL_N(hidb_pump)(void)
{
	if (!input_open())
		return;
	SDL_PumpEvents();
	CTIL_N(sdl3_poll)();
}

/* the abstract buttons (src/lib/hid.lisp *HID-CONTROLS*: CellPadData's digital1 | digital2 << 8) */
enum { SELECT = 0x01, L3 = 0x02, R3 = 0x04, START = 0x08, UP = 0x10, RIGHT = 0x20, DOWN = 0x40, LEFT = 0x80,
       L2 = 0x100, R2 = 0x200, L1 = 0x400, R1 = 0x800, TRIANGLE = 0x1000, CIRCLE = 0x2000, CROSS = 0x4000,
       SQUARE = 0x8000, HOME = 0x10000, MISC1 = 0x20000 };

/* the keyboard as slot 0's pad (docs/run.md, "Window, pad and audio") */
static const struct { SDL_Scancode key; unsigned bit; } keys[] = {
	{SDL_SCANCODE_UP, UP}, {SDL_SCANCODE_DOWN, DOWN}, {SDL_SCANCODE_LEFT, LEFT}, {SDL_SCANCODE_RIGHT, RIGHT},
	{SDL_SCANCODE_X, CROSS}, {SDL_SCANCODE_C, CIRCLE}, {SDL_SCANCODE_Z, SQUARE}, {SDL_SCANCODE_V, TRIANGLE},
	{SDL_SCANCODE_Q, L1}, {SDL_SCANCODE_E, R1}, {SDL_SCANCODE_1, L2}, {SDL_SCANCODE_3, R2},
	{SDL_SCANCODE_F, L3}, {SDL_SCANCODE_H, R3}, {SDL_SCANCODE_RETURN, START}, {SDL_SCANCODE_BACKSPACE, SELECT},
};

/* SDL's standard gamepad, by place [SDL3PAD] */
static const struct { SDL_GamepadButton b; unsigned bit; } buttons[] = {
	{SDL_GAMEPAD_BUTTON_DPAD_UP, UP}, {SDL_GAMEPAD_BUTTON_DPAD_DOWN, DOWN},
	{SDL_GAMEPAD_BUTTON_DPAD_LEFT, LEFT}, {SDL_GAMEPAD_BUTTON_DPAD_RIGHT, RIGHT},
	{SDL_GAMEPAD_BUTTON_SOUTH, CROSS}, {SDL_GAMEPAD_BUTTON_EAST, CIRCLE},
	{SDL_GAMEPAD_BUTTON_WEST, SQUARE}, {SDL_GAMEPAD_BUTTON_NORTH, TRIANGLE},
	{SDL_GAMEPAD_BUTTON_LEFT_SHOULDER, L1}, {SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER, R1},
	{SDL_GAMEPAD_BUTTON_LEFT_STICK, L3}, {SDL_GAMEPAD_BUTTON_RIGHT_STICK, R3},
	{SDL_GAMEPAD_BUTTON_START, START}, {SDL_GAMEPAD_BUTTON_BACK, SELECT},
	{SDL_GAMEPAD_BUTTON_GUIDE, HOME}, {SDL_GAMEPAD_BUTTON_MISC1, MISC1},
};

/* one stick axis from two keys, when the gamepad's is centred */
static int16_t key_axis(const bool *k, SDL_Scancode minus, SDL_Scancode plus, int16_t pad)
{
	if (k[minus] && !k[plus])
		return -32768;
	if (k[plus] && !k[minus])
		return 32767;
	return pad;
}

int CTIL_N(hidb_pad)(uint32_t slot, uint32_t *digital, int16_t axis[6])
{
	unsigned d = 0;
	SDL_Gamepad *g = slot < CTIL_HID_SLOTS ? pads[slot] : NULL;
	SDL_Window *window = CTIL_N(sdl3_window)();
	size_t i;
	for (i = 0; i < 6; i++)
		axis[i] = 0;
	if (g) {
		for (i = 0; i < sizeof buttons / sizeof buttons[0]; i++)
			if (SDL_GetGamepadButton(g, buttons[i].b))
				d |= buttons[i].bit;
		axis[0] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_LEFTX);
		axis[1] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_LEFTY);
		axis[2] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_RIGHTX);
		axis[3] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_RIGHTY);
		axis[4] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_LEFT_TRIGGER);
		axis[5] = SDL_GetGamepadAxis(g, SDL_GAMEPAD_AXIS_RIGHT_TRIGGER);
		if (axis[4] > 16384)
			d |= L2;
		if (axis[5] > 16384)
			d |= R2;
	}
	if (slot == 0 && window) {
		const bool *k = SDL_GetKeyboardState(NULL);
		for (i = 0; i < sizeof keys / sizeof keys[0]; i++)
			if (k[keys[i].key])
				d |= keys[i].bit;
		axis[0] = key_axis(k, SDL_SCANCODE_A, SDL_SCANCODE_D, axis[0]);
		axis[1] = key_axis(k, SDL_SCANCODE_W, SDL_SCANCODE_S, axis[1]);
		axis[2] = key_axis(k, SDL_SCANCODE_J, SDL_SCANCODE_L, axis[2]);
		axis[3] = key_axis(k, SDL_SCANCODE_I, SDL_SCANCODE_K, axis[3]);
	}
	*digital = d;
	return slot == 0 || g ? 0 : -1;
}

/* SDL's own array of the keys down, by scancode = usage: the state's keyboard, read in place */
const unsigned char *CTIL_N(hidb_keys)(void)
{
	return CTIL_N(sdl3_window)() ? (const unsigned char *)SDL_GetKeyboardState(NULL) : NULL;
}

int CTIL_N(hidb_key_event)(uint32_t *event)
{
	if (!CTIL_N(sdl3_window)())
		return -1;
	if (!keys_n)
		CTIL_N(hidb_pump)();
	if (!keys_n)
		return -1;
	*event = keys_queued[keys_at];
	keys_at = (keys_at + 1) & 255;
	keys_n--;
	return 0;
}

/* the window's mouse as touch panel PANEL: its left button (PANEL 0) or its right button (1) held over the
   window -> 0 with X and Y its place, 0..65535 across the window from the top left */
int CTIL_N(hidb_pointer)(uint32_t panel, uint32_t *x, uint32_t *y)
{
	float fx = 0, fy = 0;
	int w = 0, h = 0;
	SDL_MouseButtonFlags b;
	SDL_Window *window = CTIL_N(sdl3_window)();
	if (!window || panel > 1)
		return -1;
	SDL_PumpEvents();
	b = SDL_GetMouseState(&fx, &fy);
	if (!(b & (panel ? SDL_BUTTON_RMASK : SDL_BUTTON_LMASK)) || SDL_GetMouseFocus() != window ||
	    !SDL_GetWindowSize(window, &w, &h) || w <= 0 || h <= 0)
		return -1;
	fx = fx < 0 ? 0 : fx > (float)w ? (float)w : fx;
	fy = fy < 0 ? 0 : fy > (float)h ? (float)h : fy;
	*x = (uint32_t)(fx / (float)w * 65535.0f + 0.5f);
	*y = (uint32_t)(fy / (float)h * 65535.0f + 0.5f);
	return 0;
}

uint64_t CTIL_N(hidb_now)(void)
{
	return SDL_GetTicksNS();
}

uint64_t CTIL_N(hidb_stamp)(uint32_t slot)
{
	return slot < CTIL_HID_SLOTS ? pad_stamp[slot] : 0;
}
