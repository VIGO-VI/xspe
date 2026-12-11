/* SPDX-License-Identifier: GPL-3.0-or-later
   wwin.c: the GUI's Windows back end (plat.h): a window of the Win32 API, the picture given to GDI as a 32-bit
   top-down DIB straight from the canvas (no copy), the messages turned into plat.h's events. A child's pipe has
   no event to wait on (proc.c), so plat_wait looks at the pipes between short waits for a message. */
#ifdef _WIN32
#include "port.h"
#include "plat.h"
#include "proc.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <windows.h>
#include <windowsx.h>

#define NQ 64

struct Plat {
	HWND win;
	int w, h, visible;
	Ev q[NQ];
	int qh, qt; /* the events the window procedure queued: from qh to qt */
};

static Plat *the; /* the one window */

static void put(Plat *p, const Ev *e)
{
	int next = (p->qt + 1) % NQ;
	if (next == p->qh)
		return; /* full: the oldest stay, as a slow reader would see them */
	p->q[p->qt] = *e;
	p->qt = next;
}

static int key_of(WPARAM vk)
{
	switch (vk) {
	case VK_LEFT: return K_LEFT;
	case VK_RIGHT: return K_RIGHT;
	case VK_UP: return K_UP;
	case VK_DOWN: return K_DOWN;
	case VK_HOME: return K_HOME;
	case VK_END: return K_END;
	case VK_PRIOR: return K_PGUP;
	case VK_NEXT: return K_PGDN;
	case VK_BACK: return K_BACKSPACE;
	case VK_DELETE: return K_DELETE;
	case VK_RETURN: return K_RETURN;
	case VK_TAB: return K_TAB;
	case VK_ESCAPE: return K_ESCAPE;
	}
	return K_NONE;
}

static LRESULT CALLBACK proc(HWND hw, UINT msg, WPARAM wp, LPARAM lp)
{
	Plat *p = the;
	Ev e;
	memset(&e, 0, sizeof e);
	switch (msg) {
	case WM_CLOSE:
		e.type = EV_QUIT;
		break;
	case WM_PAINT: {
		PAINTSTRUCT ps;
		BeginPaint(hw, &ps);
		EndPaint(hw, &ps);
		e.type = EV_EXPOSE;
		break;
	}
	case WM_SIZE:
		if (!p)
			return 0;
		p->visible = wp != SIZE_MINIMIZED;
		if (wp == SIZE_MINIMIZED)
			return 0;
		e.type = EV_RESIZE, e.w = LOWORD(lp), e.h = HIWORD(lp);
		break;
	case WM_LBUTTONDOWN:
	case WM_LBUTTONUP:
		e.type = msg == WM_LBUTTONDOWN ? EV_PRESS : EV_RELEASE;
		e.x = GET_X_LPARAM(lp), e.y = GET_Y_LPARAM(lp);
		if (msg == WM_LBUTTONDOWN)
			SetCapture(hw);
		else
			ReleaseCapture();
		break;
	case WM_MOUSEMOVE:
		e.type = EV_MOTION, e.x = GET_X_LPARAM(lp), e.y = GET_Y_LPARAM(lp);
		break;
	case WM_MOUSEWHEEL:
		e.type = EV_WHEEL, e.dir = GET_WHEEL_DELTA_WPARAM(wp) > 0 ? -1 : 1;
		break;
	case WM_KEYDOWN:
		e.type = EV_KEY, e.key = key_of(wp);
		if (!e.key)
			return 0; /* a character comes as WM_CHAR */
		break;
	case WM_CHAR:
		if (wp < 32 || wp == 127)
			return 0;
		e.type = EV_KEY, e.ntext = 1, e.text[0] = wp < 128 ? (char)wp : '?';
		break;
	default:
		return DefWindowProcA(hw, msg, wp, lp);
	}
	if (p)
		put(p, &e);
	return 0;
}

Plat *plat_open(int *w, int *h, const char *title)
{
	Plat *p = calloc(1, sizeof *p);
	if (!p)
		return NULL;
	WNDCLASSA wc;
	memset(&wc, 0, sizeof wc);
	wc.lpfnWndProc = proc;
	wc.hInstance = GetModuleHandleA(NULL);
	wc.hCursor = LoadCursor(NULL, IDC_ARROW);
	wc.lpszClassName = "XspeGui";
	RegisterClassA(&wc);
	RECT r = {0, 0, *w, *h};
	AdjustWindowRect(&r, WS_OVERLAPPEDWINDOW, FALSE);
	the = p;
	p->win = CreateWindowA("XspeGui", title, WS_OVERLAPPEDWINDOW, CW_USEDEFAULT, CW_USEDEFAULT, r.right - r.left,
			       r.bottom - r.top, NULL, NULL, wc.hInstance, NULL);
	if (!p->win) {
		fprintf(stderr, "gui: the window did not open (error %lu)\n", (unsigned long)GetLastError());
		the = NULL;
		free(p);
		return NULL;
	}
	p->w = *w, p->h = *h, p->visible = 1;
	ShowWindow(p->win, SW_SHOWDEFAULT);
	return p;
}

void plat_present(Plat *p, const Canvas *c, Rect r)
{
	BITMAPINFO bi;
	memset(&bi, 0, sizeof bi);
	bi.bmiHeader.biSize = sizeof bi.bmiHeader;
	bi.bmiHeader.biWidth = c->w;
	bi.bmiHeader.biHeight = -c->h; /* top-down: the canvas's own rows */
	bi.bmiHeader.biPlanes = 1;
	bi.bmiHeader.biBitCount = 32;
	bi.bmiHeader.biCompression = BI_RGB;
	HDC dc = GetDC(p->win);
	SetDIBitsToDevice(dc, r.x, r.y, (DWORD)r.w, (DWORD)r.h, r.x, c->h - r.y - r.h, 0, (UINT)c->h, c->px, &bi,
			  DIB_RGB_COLORS);
	ReleaseDC(p->win, dc);
}

int plat_wait(Plat *p, const int *fds, int nfds, int timeout_ms, Ev *ev, int *ready)
{
	DWORD start = GetTickCount();
	for (;;) {
		MSG m;
		while (p->qh == p->qt && PeekMessageA(&m, NULL, 0, 0, PM_REMOVE)) {
			TranslateMessage(&m);
			DispatchMessageA(&m);
		}
		if (p->qh != p->qt) {
			*ev = p->q[p->qh];
			p->qh = (p->qh + 1) % NQ;
			return 1;
		}
		int live[16], n = 0, idx[16];
		for (int i = 0; i < nfds && n < 16; i++)
			if (fds[i] >= 0)
				idx[n] = i, live[n++] = fds[i];
		int got[16];
		if (n && proc_poll(live, n, 0, got) > 0) {
			for (int k = 0; k < n; k++)
				if (got[k])
					ready[idx[k]] = 1;
			return 0;
		}
		DWORD spent = GetTickCount() - start;
		if (timeout_ms >= 0 && spent >= (DWORD)timeout_ms)
			return 0;
		/* a message wakes it at once; a pipe is looked at again within 4 ms */
		DWORD slice = n ? 4 : timeout_ms < 0 ? INFINITE : (DWORD)timeout_ms - spent;
		if (timeout_ms >= 0 && slice > (DWORD)timeout_ms - spent)
			slice = (DWORD)timeout_ms - spent;
		MsgWaitForMultipleObjects(0, NULL, FALSE, slice, QS_ALLINPUT);
	}
}

int plat_fd(Plat *p) { return (void)p, -1; }
int plat_visible(Plat *p) { return p->visible; }
const unsigned char *plat_font8(Plat *p) { return (void)p, NULL; }
const uint32_t *plat_palette(Plat *p) { return (void)p, NULL; }

void plat_close(Plat *p)
{
	DestroyWindow(p->win);
	the = NULL;
	free(p);
}

#else
typedef int wwin_unused; /* the Windows back end: built on Windows only */
#endif
