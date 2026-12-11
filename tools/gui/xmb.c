/* SPDX-License-Identifier: GPL-3.0-or-later
   xmb.c: the cross-bar front end (README.md, "The cross-bar GUI"): the categories on one horizontal line, the
   items of the chosen category in a column under it, the items before it above the line. A choice opens a panel
   at the side (a sheet from the bottom on a narrow screen). It does what dumb.c does, with the same shell
   (front.c: the consoles, the kits, the games, the build, a game, the options) and the same SDL parts (sdlfe.c);
   only the look and the input are its own. All the pictures are drawn here in code: the icons, the moving
   background of lights and specks, the fades and the moves of the bar. The keyboard, the mouse, touch (SDL's
   mouse events from a finger, and drags) and an SDL gamepad move it. */
#include "port.h"
#include "front.h"
#include "proc.h"
#include "cmk.h"
#include "mach.h"
#include "draw.h"
#include "metro.h"
#include "ftext.h"
#include "icons.h"
#include "mopts.h"
#include "sdlfe.h"

#include <errno.h>
#include <math.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <SDL3/SDL.h>

/* ---- the state ---- */

enum { C_GAMES, C_CONSOLES, C_MAKE, C_MESSAGES, C_SETTINGS, NCAT };
static const char *const cat_name[NCAT] = {"Games", "Consoles", "Making", "Messages", "Settings"};

/* what an item or a row does */
enum {
	A_NONE, A_PICK_GAMES, A_GAME, A_STOP_GAME, A_CONSOLE, A_ALLCONS, A_TO_CONSOLES, A_LOG, A_BUILD_STOP,
	A_BUILD_AGAIN, A_LOG_CLEAR, A_JOBS, A_VK, A_QUIT,
	/* the rows of a panel */
	P_MODE, P_MAKE, P_PROGRESS, P_TOGAMES, P_GPU, P_FLAG, P_PATH, P_CLEAR, P_PLAY
};
/* the panels */
enum { PN_NONE, PN_CONSOLE, PN_PLAY, PN_LOG };
enum { DL_NONE, DL_QUIT, DL_MSG, DL_NEED };
/* the glyphs of the items that are not a game or a console */
enum { G_GAMES, G_CONSOLES, G_MAKE, G_MESSAGES, G_SETTINGS, G_FOLDER, G_STOP, G_AGAIN, G_PAGE, G_CLEAR, G_JOBS,
       G_LIMITS, G_QUIT, G_MORE };
/* an icon: a glyph, a game's kind, or a console's name */
enum { IK_GLYPH, IK_GAME, IK_CONSOLE };
/* the rows of a panel */
enum { R_HEAD, R_INFO, R_ITEM };

/* what can be pressed: a kind and an index */
enum { H_CAT = 1, H_ITEM, H_ROW, H_DBTN, H_BACK, H_SHADE };
#define HID(k, i) ((k) << 16 | ((i) & 0xffff))

enum { MAXHOT = 512, MAXITEM = 4200, MAXROW = 160 };

typedef struct {
	int act, arg, icon, glyph, kind;
	const char *ext;
	char title[200], sub[240];
	uint32_t col;
} Item;

typedef struct {
	int kind, act, arg, on, en, tag; /* tag: 1 Needed (a file), 2 the usual choice */
	char label[300], value[300];
} Row;

typedef struct {
	int id;
	Rect r;
} Hot;

typedef struct {
	SdlView v;
	Fe f;
	double scale, t, last; /* t: the clock of the animations (a picture's in --shot: 1/60 s each) */
	int quit, shot, narrow;

	int cat, isel[NCAT], all; /* all: every console, not only those whose games the library has */
	double catpos, itempos[NCAT], intro;
	Item *items;
	int nitems;

	int panel, panel_for, psel, nrows; /* panel_for: the console or the game of the panel */
	double panelv, pscroll, pscroll_to;
	Row rows[MAXROW];
	int logback; /* the lines from the end that the log panel is scrolled */

	int dlg, dsel, ndbtn;
	double dlgv;

	Hot hot[MAXHOT];
	int nhot;
	int down, dragging, downx, downy, mx, my;
	double dragx, dragy;

	char toast[256];
	double toast_t;
	SDL_Gamepad *pad;
	int padx, pady; /* the left stick's last direction, for one step each time it leaves the middle */

	int nclick, click_xy[2 * SV_MAXCLICK];
} App;

static double now_s(void) { return (double)SDL_GetTicks() / 1000.0; }
static int S(const App *a, double v) { return (int)(v * a->scale + 0.5); }
static int inside(Rect r, int x, int y) { return x >= r.x && y >= r.y && x < r.x + r.w && y < r.y + r.h; }
static double clampd(double v, double lo, double hi) { return v < lo ? lo : v > hi ? hi : v; }

static void hot(App *a, int id, Rect r)
{
	if (a->nhot < MAXHOT)
		a->hot[a->nhot++] = (Hot){id, r};
}

/* ---- the drawing: discs, rings and the background, all our own ---- */

/* a disc of radius R at (CX, CY), its edge smoothed */
static void disc(Canvas *c, double cx, double cy, double r, uint32_t col, int a)
{
	int x0 = (int)floor(cx - r - 1), x1 = (int)ceil(cx + r + 1), y0 = (int)floor(cy - r - 1),
	    y1 = (int)ceil(cy + r + 1);
	for (int y = y0; y <= y1; y++)
		for (int x = x0; x <= x1; x++) {
			double dx = x + 0.5 - cx, dy = y + 0.5 - cy, k = r + 0.5 - sqrt(dx * dx + dy * dy);
			if (k > 0)
				mt_dot(c, x, y, col, k >= 1 ? a : (int)(a * k));
		}
}

/* a ring of radius R (its outer edge) and thickness T */
static void ring(Canvas *c, double cx, double cy, double r, double t, uint32_t col, int a)
{
	int x0 = (int)floor(cx - r - 1), x1 = (int)ceil(cx + r + 1), y0 = (int)floor(cy - r - 1),
	    y1 = (int)ceil(cy + r + 1);
	for (int y = y0; y <= y1; y++)
		for (int x = x0; x <= x1; x++) {
			double dx = x + 0.5 - cx, dy = y + 0.5 - cy, d = sqrt(dx * dx + dy * dy);
			double k = fmin(r + 0.5 - d, d - (r - t) + 0.5);
			if (k > 0)
				mt_dot(c, x, y, col, k >= 1 ? a : (int)(a * k));
		}
}

/* a rectangle with round corners of radius RAD */
static void rrect(Canvas *c, Rect r, int rad, uint32_t col, int a)
{
	if (rad * 2 > r.h)
		rad = r.h / 2;
	if (rad * 2 > r.w)
		rad = r.w / 2;
	mt_fill(c, (Rect){r.x + rad, r.y, r.w - 2 * rad, r.h}, col, a);
	mt_fill(c, (Rect){r.x, r.y + rad, rad, r.h - 2 * rad}, col, a);
	mt_fill(c, (Rect){r.x + r.w - rad, r.y + rad, rad, r.h - 2 * rad}, col, a);
	for (int y = 0; y < rad; y++)
		for (int x = 0; x < rad; x++) {
			double dx = rad - x - 0.5, dy = rad - y - 0.5, k = rad + 0.5 - sqrt(dx * dx + dy * dy);
			if (k <= 0)
				continue;
			int al = k >= 1 ? a : (int)(a * k);
			mt_dot(c, r.x + x, r.y + y, col, al);
			mt_dot(c, r.x + r.w - 1 - x, r.y + y, col, al);
			mt_dot(c, r.x + x, r.y + r.h - 1 - y, col, al);
			mt_dot(c, r.x + r.w - 1 - x, r.y + r.h - 1 - y, col, al);
		}
}

/* a triangle, filled: its points in XY */
static void tri(Canvas *c, const double *p, uint32_t col, int a)
{
	double y0 = fmin(p[1], fmin(p[3], p[5])), y1 = fmax(p[1], fmax(p[3], p[5]));
	for (int y = (int)floor(y0); y <= (int)ceil(y1); y++) {
		double yc = y + 0.5, lo = 1e9, hi = -1e9;
		for (int e = 0; e < 3; e++) {
			const double *u = p + 2 * e, *v = p + 2 * ((e + 1) % 3);
			if ((u[1] <= yc && v[1] > yc) || (v[1] <= yc && u[1] > yc)) {
				double x = u[0] + (yc - u[1]) * (v[0] - u[0]) / (v[1] - u[1]);
				lo = fmin(lo, x), hi = fmax(hi, x);
			}
		}
		for (int x = (int)floor(lo); x < (int)ceil(hi); x++) {
			double cov = fmin(1, fmin(x + 1 - lo, hi - x));
			if (cov > 0)
				mt_dot(c, x, y, col, (int)(a * cov));
		}
	}
}

/* the hues the background goes through: dark tints of the palette's violet, yellow and green */
static const uint32_t bg_hue[3] = {0x2a2140, 0x332c17, 0x16302a};

static uint32_t hue_at(double t)
{
	double k = fmod(t / 24.0, 3.0);
	int i = (int)k;
	return mt_mix(bg_hue[i], bg_hue[(i + 1) % 3], (int)(mt_ease(k - i) * 255));
}

/* the moving background: a gradient of a slowly changing hue, soft lights that drift, and specks that rise */
static void background(App *a)
{
	Canvas *c = &a->v.cv;
	int w = c->w, h = c->h;
	uint32_t top = hue_at(a->t), bottom = 0x0b0b10;
	for (int y = 0; y < h; y++) {
		double k = (double)y / (h > 1 ? h - 1 : 1);
		uint32_t col = mt_mix(top, bottom, (int)(k * k * 255));
		uint32_t *p = c->px + (size_t)y * (size_t)w;
		for (int x = 0; x < w; x++)
			p[x] = col;
	}
	/* the lights: each a soft disc on its own slow path */
	static const uint32_t lc[4] = {M_VIOLET, M_YELLOW, M_GREEN, M_MIST};
	double m = w > h ? w : h;
	for (int i = 0; i < 4; i++) {
		double cx = w * (0.5 + 0.42 * sin(a->t * (0.05 + 0.013 * i) + i * 1.7));
		double cy = h * (0.45 + 0.35 * sin(a->t * (0.037 + 0.011 * i) + i * 2.3));
		double r = m * (0.28 + 0.06 * i);
		int x0 = (int)fmax(0, cx - r), x1 = (int)fmin(w, cx + r), y0 = (int)fmax(0, cy - r),
		    y1 = (int)fmin(h, cy + r);
		for (int y = y0; y < y1; y += 2) {
			uint32_t *p = c->px + (size_t)y * (size_t)w;
			uint32_t *q = y + 1 < h ? p + w : p;
			double dy = (y + 1 - cy) / r;
			for (int x = x0; x < x1; x += 2) {
				double dx = (x + 1 - cx) / r, d2 = dx * dx + dy * dy;
				if (d2 >= 1)
					continue;
				int al = (int)(34 * (1 - d2) * (1 - d2));
				if (!al)
					continue;
				/* 2x2 dots at once: the light is soft, so the half resolution does not show */
				uint32_t v = mt_mix(p[x], lc[i], al);
				p[x] = v, q[x] = v;
				if (x + 1 < w)
					p[x + 1] = v, q[x + 1] = v;
			}
		}
	}
	/* the specks: they rise and twinkle */
	for (int i = 0; i < 46; i++) {
		double sx = fmod(i * 0.6180339887 * 7.3, 1.0), sy = fmod(i * 0.4142135623 * 5.1, 1.0);
		double sp = 0.008 + 0.012 * fmod(i * 0.37, 1.0);
		double x = fmod(sx * w + 9 * sin(a->t * 0.3 + i), w);
		double y = h - fmod(sy * h + a->t * sp * h, h);
		int al = (int)(70 + 60 * sin(a->t * (0.8 + 0.05 * i) + i));
		disc(c, x, y, S(a, 1.2 + (i % 3) * 0.5), 0xffffff, al);
	}
}

/* ---- the icons: drawn in code ---- */

static void glyph(App *a, int g, double cx, double cy, double sz, uint32_t col, int al)
{
	Canvas *c = &a->v.cv;
	double r = sz / 2, t = fmax(1.5, sz / 16);
	switch (g) {
	case G_GAMES: {
		ring(c, cx, cy, r, t, col, al);
		double p[6] = {cx - r * 0.28, cy - r * 0.42, cx - r * 0.28, cy + r * 0.42, cx + r * 0.46, cy};
		tri(c, p, col, al);
		break;
	}
	case G_CONSOLES: {
		Rect b = {(int)(cx - r), (int)(cy - r * 0.45), (int)(2 * r), (int)(r * 0.9)};
		rrect(c, b, (int)(r * 0.18), col, al);
		Rect s = {(int)(cx - r * 0.7), (int)(cy - r * 0.12), (int)(r * 0.8), (int)fmax(2, r * 0.12)};
		mt_fill(c, s, 0x101014, al);
		disc(c, cx + r * 0.55, cy, r * 0.12, 0x101014, al);
		break;
	}
	case G_MAKE: {
		/* a cog: a ring with eight teeth */
		ring(c, cx, cy, r * 0.62, r * 0.26, col, al);
		for (int i = 0; i < 8; i++) {
			double an = i * M_PI / 4;
			mt_line(c, (int)(cx + cos(an) * r * 0.6), (int)(cy + sin(an) * r * 0.6), (int)(cx + cos(an) * r * 0.92),
				(int)(cy + sin(an) * r * 0.92), (int)fmax(2, r * 0.22), col, al);
		}
		break;
	}
	case G_MESSAGES:
	case G_PAGE: {
		Rect b = {(int)(cx - r * 0.75), (int)(cy - r * 0.85), (int)(r * 1.5), (int)(r * 1.7)};
		rrect(c, b, (int)(r * 0.15), col, al);
		for (int i = 0; i < 4; i++)
			mt_fill(c, (Rect){(int)(cx - r * 0.5), (int)(cy - r * 0.5 + i * r * 0.32), (int)(r * (i == 3 ? 0.6 : 1.0)),
					  (int)fmax(2, r * 0.1)},
				0x101014, al);
		break;
	}
	case G_SETTINGS:
	case G_JOBS:
	case G_LIMITS:
		for (int i = 0; i < 3; i++) {
			double y = cy - r * 0.6 + i * r * 0.6, kx = cx + r * (i == 1 ? 0.35 : i ? -0.1 : -0.45);
			mt_fill(c, (Rect){(int)(cx - r), (int)(y - t / 2), (int)(2 * r), (int)t}, col, al);
			disc(c, kx, y, r * 0.2, col, al);
		}
		break;
	case G_FOLDER: {
		rrect(c, (Rect){(int)(cx - r), (int)(cy - r * 0.6), (int)(r * 0.9), (int)(r * 0.4)}, (int)(r * 0.1), col, al);
		rrect(c, (Rect){(int)(cx - r), (int)(cy - r * 0.4), (int)(2 * r), (int)(r * 1.1)}, (int)(r * 0.12), col, al);
		break;
	}
	case G_STOP:
		rrect(c, (Rect){(int)(cx - r * 0.6), (int)(cy - r * 0.6), (int)(r * 1.2), (int)(r * 1.2)}, (int)(r * 0.15), col,
		      al);
		break;
	case G_AGAIN: {
		ring(c, cx, cy, r * 0.8, t * 1.4, col, al);
		double p[6] = {cx + r * 0.5, cy - r * 0.95, cx + r * 1.05, cy - r * 0.45, cx + r * 0.35, cy - r * 0.25};
		tri(c, p, col, al);
		break;
	}
	case G_CLEAR:
		mt_line(c, (int)(cx - r * 0.6), (int)(cy - r * 0.6), (int)(cx + r * 0.6), (int)(cy + r * 0.6), (int)(t * 1.6),
			col, al);
		mt_line(c, (int)(cx + r * 0.6), (int)(cy - r * 0.6), (int)(cx - r * 0.6), (int)(cy + r * 0.6), (int)(t * 1.6),
			col, al);
		break;
	case G_QUIT:
		ring(c, cx, cy, r * 0.8, t * 1.4, col, al);
		mt_fill(c, (Rect){(int)(cx - t), (int)(cy - r), (int)(2 * t), (int)r}, col, al);
		break;
	case G_MORE:
		for (int i = -1; i <= 1; i++)
			disc(c, cx + i * r * 0.6, cy, r * 0.18, col, al);
		break;
	}
}

/* a console's icon: a rounded box with its short name */
static void console_icon(App *a, const char *name, double cx, double cy, double sz, uint32_t col, int al)
{
	Canvas *c = &a->v.cv;
	Rect b = {(int)(cx - sz / 2), (int)(cy - sz * 0.36), (int)sz, (int)(sz * 0.72)};
	rrect(c, b, (int)(sz * 0.12), col, al);
	char up[16];
	size_t n = 0;
	for (; name[n] && n < 6; n++)
		up[n] = (char)(name[n] >= 'a' && name[n] <= 'z' ? name[n] - 32 : name[n]);
	up[n] = 0;
	int px = (int)(sz * (n > 4 ? 0.2 : 0.26));
	int tw = ft_width(up, -1, FT_BOLD, px);
	ft_draw(c, (int)(cx - tw / 2.0), (int)(cy - ft_line(FT_BOLD, px) / 2.0), up, -1, FT_BOLD, px, M_INK, al);
}

static void item_icon(App *a, const Item *it, double cx, double cy, double sz, int al)
{
	if (it->icon == IK_GAME) {
		int s = (int)sz, old = mt_layer;
		mt_layer = old * al / 255;
		icon_draw(&a->v.cv, (Rect){(int)(cx - s / 2.0), (int)(cy - s / 2.0), s, s}, it->kind, it->ext, 255);
		mt_layer = old;
	} else if (it->icon == IK_CONSOLE) {
		console_icon(a, it->ext, cx, cy, sz, it->col, al);
	} else {
		glyph(a, it->glyph, cx, cy, sz * 0.8, it->col, al);
	}
}

/* ---- the items of each category, made again for each picture from the shell's state ---- */

static Item *add(App *a, int act, int arg, int icon, int g)
{
	if (a->nitems == MAXITEM)
		return &a->items[MAXITEM - 1];
	Item *it = &a->items[a->nitems++];
	memset(it, 0, sizeof *it);
	it->act = act, it->arg = arg, it->icon = icon, it->glyph = g, it->col = 0xffffff;
	return it;
}

static int building(const App *a) { return a->f.b.pid != 0; }

static void make_items(App *a, int cat)
{
	Fe *f = &a->f;
	a->nitems = 0;
	char t[128];
	switch (cat) {
	case C_GAMES:
		if (f->r.pid) {
			Item *it = add(a, A_STOP_GAME, 0, IK_GLYPH, G_STOP);
			snprintf(it->title, sizeof it->title, "Stop %.190s", f->rgame);
			snprintf(it->sub, sizeof it->sub, "It runs on the %s.", f->rcons);
			it->col = M_RED;
		}
		for (int i = 0; i < f->ng; i++) {
			Item *it = add(a, A_GAME, i, IK_GAME, 0);
			it->kind = f->gv[i].ext->kind, it->ext = f->gv[i].ext->ext;
			snprintf(it->title, sizeof it->title, "%s", f->gv[i].name);
			snprintf(it->sub, sizeof it->sub, "%s, .%s", icon_words(it->kind), it->ext);
		}
		{
			Item *it = add(a, A_PICK_GAMES, 0, IK_GLYPH, G_FOLDER);
			snprintf(it->title, sizeof it->title, "%s", f->games[0] ? "Change the games folder" : "Choose the games folder");
			snprintf(it->sub, sizeof it->sub, "%.230s",
				 f->games[0] ? f->games : "xspe lists the games in a folder. It never changes them.");
			it->col = f->games[0] ? 0xffffff : M_VIOLET;
		}
		break;
	case C_CONSOLES: {
		int hidden = 0;
		for (int i = 0; i < f->nmach; i++) {
			if (!fe_listed(f, i, a->all)) {
				hidden++;
				continue;
			}
			const MachInfo *m = &f->machs[i];
			Item *it = add(a, A_CONSOLE, i, IK_CONSOLE, 0);
			it->ext = m->name;
			fe_title(m, it->title, sizeof it->title);
			int ready = fe_kit_for(f, m->name, NULL) != NULL;
			it->col = m->refused[0] ? M_OFF : ready ? M_GREEN : M_VIOLET;
			snprintf(it->sub, sizeof it->sub, "%s",
				 m->refused[0]		    ? "Not finished in xspe yet."
				 : building(a) && f->bmach == i ? "Being made now."
				 : ready			    ? "Ready to play."
								    : "Not made yet. Open it to make it.");
		}
		Item *it = add(a, A_ALLCONS, 0, IK_GLYPH, G_MORE);
		snprintf(it->title, sizeof it->title, "%s", a->all ? "Show fewer consoles" : "Show all consoles");
		snprintf(it->sub, sizeof it->sub, a->all ? "Only those whose games the library lists."
							 : "%d more, some not finished.",
			 hidden);
		break;
	}
	case C_MAKE:
		if (f->phase == B_NONE && !building(a)) {
			Item *it = add(a, A_TO_CONSOLES, 0, IK_GLYPH, G_MAKE);
			snprintf(it->title, sizeof it->title, "Nothing is being made");
			snprintf(it->sub, sizeof it->sub, "Open a console in Consoles, then Make it.");
		} else {
			char buf[96];
			fe_title(&f->machs[f->bmach], t, sizeof t);
			Item *it = add(a, A_LOG, 0, IK_GLYPH, G_MAKE);
			snprintf(it->title, sizeof it->title, "%s %s", building(a) ? "Making" : "The emulator of the", t);
			snprintf(it->sub, sizeof it->sub, "%s", fe_phase_words(f, buf, sizeof buf));
			it->col = f->phase == B_DONE ? M_GREEN : f->phase == B_FAILED ? M_RED : M_YELLOW;
			if (building(a)) {
				it = add(a, A_BUILD_STOP, 0, IK_GLYPH, G_STOP);
				snprintf(it->title, sizeof it->title, "Stop");
				snprintf(it->sub, sizeof it->sub, "What is made so far stays: the next time is faster.");
				it->col = M_RED;
			} else {
				it = add(a, A_BUILD_AGAIN, 0, IK_GLYPH, G_AGAIN);
				snprintf(it->title, sizeof it->title, "Make it again");
				snprintf(it->sub, sizeof it->sub, "%s, the mode %s.", t, f->bmode);
			}
			it = add(a, A_LOG, 0, IK_GLYPH, G_PAGE);
			snprintf(it->title, sizeof it->title, "See what it says");
			snprintf(it->sub, sizeof it->sub, "%.230s", f->lastline[0] ? f->lastline : "The messages of the build.");
		}
		break;
	case C_MESSAGES: {
		Item *it = add(a, A_LOG, 0, IK_GLYPH, G_PAGE);
		snprintf(it->title, sizeof it->title, "All the messages");
		snprintf(it->sub, sizeof it->sub, "%d line%s from the builds and the games.", f->nlog, f->nlog == 1 ? "" : "s");
		it = add(a, A_LOG_CLEAR, 0, IK_GLYPH, G_CLEAR);
		snprintf(it->title, sizeof it->title, "Clear the messages");
		snprintf(it->sub, sizeof it->sub, "The file log.txt of each build keeps them.");
		break;
	}
	case C_SETTINGS: {
		Item *it = add(a, A_JOBS, 0, IK_GLYPH, G_JOBS);
		snprintf(it->title, sizeof it->title, "Jobs at once: %d", f->jobs);
		snprintf(it->sub, sizeof it->sub, "How many parts the build makes at the same time. Left and right change it.");
		it = add(a, A_VK, 0, IK_GLYPH, G_LIMITS);
		snprintf(it->title, sizeof it->title, "Graphics limits: %s", f->vkdev ? "this computer's" : "standard");
		snprintf(it->sub, sizeof it->sub, "Standard limits make an emulator that runs on any computer.");
		it = add(a, A_QUIT, 0, IK_GLYPH, G_QUIT);
		snprintf(it->title, sizeof it->title, "Quit");
		snprintf(it->sub, sizeof it->sub, "Close xspe.");
		break;
	}
	}
}

/* ---- the panels: rows made again for each picture ---- */

static Row *row(App *a, int kind, int act, int arg, const char *label, const char *value)
{
	if (a->nrows == MAXROW)
		return &a->rows[MAXROW - 1];
	Row *r = &a->rows[a->nrows++];
	memset(r, 0, sizeof *r);
	r->kind = kind, r->act = act, r->arg = arg, r->en = 1;
	snprintf(r->label, sizeof r->label, "%s", label);
	snprintf(r->value, sizeof r->value, "%s", value ? value : "");
	return r;
}

static const char *cur_mode(const App *a) { return fe_cur_mode(&a->f); }

static void make_rows(App *a)
{
	Fe *f = &a->f;
	a->nrows = 0;
	char t[128], v[PATH_MAX + 64];
	if (a->panel == PN_PLAY) {
		if (a->panel_for < 0 || a->panel_for >= f->ng)
			return;
		const Game *g = &f->gv[a->panel_for];
		row(a, R_HEAD, 0, 0, g->name, NULL);
		int ch[64], hinted, n = fe_play_choices(f, g, ch, 64, &hinted);
		if (!n) {
			row(a, R_INFO, 0, 0,
			    "No emulator that can play it is made yet. Make one in Consoles: it takes some minutes, once.",
			    NULL);
			row(a, R_ITEM, A_TO_CONSOLES, 0, "Go to Consoles", NULL);
			return;
		}
		row(a, R_INFO, 0, 0, "Play it on:", NULL);
		for (int i = 0; i < n; i++) {
			fe_title(&f->machs[ch[i]], t, sizeof t);
			Row *r = row(a, R_ITEM, P_PLAY, ch[i], t, i < hinted ? "Its file is one of this console's." : NULL);
			r->tag = i < hinted ? 2 : 0;
			r->en = !f->r.pid;
		}
		if (f->r.pid)
			row(a, R_INFO, 0, 0, "A game runs now. Stop it first, in Games.", NULL);
		return;
	}
	if (a->panel != PN_CONSOLE || f->cur < 0)
		return;
	const MachInfo *m = &f->machs[f->cur];
	const char *mode = cur_mode(a), *kit = fe_kit_for(f, m->name, mode);
	int mine = building(a) && f->bmach == f->cur;
	fe_title(m, t, sizeof t);
	row(a, R_HEAD, 0, 0, t, NULL);
	if (m->refused[0]) {
		row(a, R_INFO, 0, 0, "xspe cannot make this console yet:", m->refused);
		return;
	}
	row(a, R_INFO, 0, 0,
	    kit ? "You can play its games now. Make it again after you update xspe."
		: "Before you can play its games, xspe makes an emulator for it on this computer. This takes some minutes.",
	    NULL);
	if (mine)
		row(a, R_ITEM, P_PROGRESS, 0, "See the progress", NULL);
	else
		row(a, R_ITEM, P_MAKE, 0, kit ? "Make it again" : "Make it", NULL)->en = !building(a);
	if (kit && !mine)
		row(a, R_ITEM, P_TOGAMES, 0, "Play a game", NULL);
	if (m->nmodes > 1) {
		row(a, R_HEAD, 0, 0, "What do you want to play?", NULL);
		for (int i = 0; i < m->nmodes; i++) {
			Row *r = row(a, R_ITEM, P_MODE, i, fe_mode_title(m->modes[i]), fe_mode_words(m->modes[i]));
			r->on = i == f->modei;
			r->en = !building(a);
		}
	}
	fe_opts_request(f);
	row(a, R_HEAD, 0, 0, "Graphics", NULL);
	if (f->ostate == 1)
		row(a, R_INFO, 0, 0, "Reading the choices...", NULL);
	else if (f->ostate == 3)
		row(a, R_INFO, 0, 0, "xspe could not read them:", f->oerr);
	else {
		char gk[64];
		snprintf(gk, sizeof gk, "gpu.%s", m->name);
		const char *gsel = fe_conf_get(f, gk);
		for (int i = 0; i < f->ngpu; i++) {
			if (!f->gpuok[i])
				continue;
			int def = !strcmp(f->gpuv[i], f->gpudef);
			Row *r = row(a, R_ITEM, P_GPU, i, fe_gpu_words(f->gpuv[i]), def ? "The usual choice." : NULL);
			r->on = gsel ? !strcmp(gsel, f->gpuv[i]) : def;
			r->en = !building(a);
			r->tag = def ? 2 : 0;
		}
	}
	fe_mo_refresh(f, m, mode, kit);
	int mbit = mopts_mode_bit(mode), needed, shown = fe_opts_shown(f, mode, &needed);
	row(a, R_HEAD, 0, 0, "Files and options", NULL);
	if (f->mostate == 0)
		row(a, R_INFO, 0, 0, "Reading them...", NULL);
	else if (f->mostate == 2)
		row(a, R_INFO, 0, 0, "xspe could not read them:", f->moerr);
	else if (!shown)
		row(a, R_INFO, 0, 0, "This console needs nothing more.", NULL);
	else
		row(a, R_INFO, 0, 0,
		    needed ? "You can leave all of these as they are, except a file marked Needed."
			   : "You can leave all of these as they are.",
		    NULL);
	for (int pass = 0; f->mostate == 1 && pass < 2; pass++)
		for (int i = 0; i < f->mo.n; i++) {
			const MOpt *o = &f->mo.v[i];
			int need = (o->needs & mbit) != 0;
			if (o->kind == MO_OTHER || (o->needs && !need) || need != (pass == 0))
				continue;
			char key[160];
			snprintf(key, sizeof key, "opt.%s.%s.%s", m->name, mode, o->name);
			const char *val = fe_conf_get(f, key);
			if (o->kind == MO_FLAG) {
				Row *r = row(a, R_ITEM, P_FLAG, i, o->what, val ? "On" : "Off");
				r->on = val != NULL;
			} else {
				const char *base = val ? strrchr(val, '/') : NULL;
				Row *r = row(a, R_ITEM, P_PATH, i, o->what, val ? (base ? base + 1 : val) : "Not chosen");
				r->tag = need ? 1 : 0;
				r->on = val != NULL;
				if (val)
					row(a, R_ITEM, P_CLEAR, i, "Clear the file above", NULL);
			}
		}
	row(a, R_HEAD, 0, 0, "Details", NULL);
	snprintf(v, sizeof v, "%s (the mode %s)", m->name, mode);
	row(a, R_INFO, 0, 0, "Short name", v);
	const char *kn = fe_kit_name(f, m, mode);
	row(a, R_INFO, 0, 0, "Emulator file", kn[0] ? kn : "(not known)");
	default_out(f->src, m->name, mode, v, sizeof v);
	row(a, R_INFO, 0, 0, "Folder", v);
}

/* ---- the actions ---- */

static void open_panel(App *a, int p, int arg)
{
	a->panel = p, a->panel_for = arg, a->psel = -1, a->pscroll = a->pscroll_to = 0, a->logback = 0;
	make_rows(a);
	for (int i = 0; i < a->nrows && a->psel < 0; i++)
		if (a->rows[i].kind == R_ITEM && a->rows[i].en)
			a->psel = i;
}

static void close_panel(App *a) { a->panel = PN_NONE; }

static void open_dialog(App *a, int d)
{
	a->dlg = d, a->dsel = 0;
}

static void go_cat(App *a, int c)
{
	a->cat = c < 0 ? 0 : c >= NCAT ? NCAT - 1 : c;
	close_panel(a);
}

static void act_item(App *a, const Item *it)
{
	Fe *f = &a->f;
	switch (it->act) {
	case A_PICK_GAMES:
		f->pick_key[0] = 0;
		sv_pick(f, a->v.win, 1);
		break;
	case A_GAME:
		f->gsel = it->arg;
		open_panel(a, PN_PLAY, it->arg);
		break;
	case A_STOP_GAME:
		if (f->r.pid)
			child_kill(f->r.pid);
		break;
	case A_CONSOLE:
		fe_choose(f, it->arg);
		open_panel(a, PN_CONSOLE, it->arg);
		break;
	case A_ALLCONS:
		a->all = !a->all;
		break;
	case A_TO_CONSOLES:
		go_cat(a, C_CONSOLES);
		break;
	case A_LOG:
		open_panel(a, PN_LOG, 0);
		break;
	case A_BUILD_STOP:
		fe_build_stop(f);
		break;
	case A_BUILD_AGAIN:
		fe_choose_name(f, f->machs[f->bmach].name, f->bmode);
		fe_build_start(f);
		break;
	case A_LOG_CLEAR:
		fe_log_clear(f);
		break;
	case A_JOBS:
		f->jobs = f->jobs >= 64 ? 1 : f->jobs + 1;
		break;
	case A_VK:
		f->vkdev = !f->vkdev;
		break;
	case A_QUIT:
		open_dialog(a, DL_QUIT);
		break;
	}
}

static void act_row(App *a, const Row *r)
{
	Fe *f = &a->f;
	if (r->kind != R_ITEM || !r->en)
		return;
	const MachInfo *m = f->cur >= 0 ? &f->machs[f->cur] : NULL;
	char key[160];
	switch (r->act) {
	case A_TO_CONSOLES:
		go_cat(a, C_CONSOLES);
		break;
	case P_PLAY: {
		char t[128];
		fe_title(&f->machs[r->arg], t, sizeof t);
		close_panel(a);
		fe_game_start(f, a->panel_for, fe_kit_for(f, f->machs[r->arg].name, NULL), t);
		break;
	}
	case P_MAKE:
		fe_build_start(f);
		go_cat(a, C_MAKE);
		break;
	case P_PROGRESS:
		go_cat(a, C_MAKE);
		break;
	case P_TOGAMES:
		go_cat(a, C_GAMES);
		break;
	case P_MODE:
		f->modei = r->arg;
		f->kitname[0] = 0;
		break;
	case P_GPU: {
		char gk[64];
		snprintf(gk, sizeof gk, "gpu.%s", m->name);
		fe_conf_put(f, gk, !strcmp(f->gpuv[r->arg], f->gpudef) ? NULL : f->gpuv[r->arg]);
		break;
	}
	case P_FLAG:
	case P_PATH:
	case P_CLEAR: {
		const MOpt *o = &f->mo.v[r->arg];
		snprintf(key, sizeof key, "opt.%s.%s.%s", m->name, cur_mode(a), o->name);
		if (r->act == P_FLAG)
			fe_conf_put(f, key, r->on ? NULL : "1");
		else if (r->act == P_CLEAR)
			fe_conf_put(f, key, NULL);
		else {
			snprintf(f->pick_key, sizeof f->pick_key, "%s", key);
			f->need_go = 0;
			sv_pick(f, a->v.win, strstr(o->meta, "DIR") && !strstr(o->meta, "FILE"));
		}
		break;
	}
	}
}

/* the buttons of the dialog: their words, and what each does */
static int dlg_buttons(const App *a, const char **b)
{
	switch (a->dlg) {
	case DL_QUIT:
		b[0] = "Quit", b[1] = "Stay";
		return 2;
	case DL_NEED:
		b[0] = "Choose file", b[1] = "Cancel";
		return 2;
	case DL_MSG:
		b[0] = "OK";
		return 1;
	}
	return 0;
}

static void dlg_press(App *a, int i)
{
	Fe *f = &a->f;
	if (a->dlg == DL_QUIT && i == 0)
		a->quit = 1;
	if (a->dlg == DL_NEED && i == 0) {
		snprintf(f->pick_key, sizeof f->pick_key, "%s", f->need_key);
		f->need_go = 1;
		sv_pick(f, a->v.win, 0);
	}
	a->dlg = DL_NONE;
}

/* ---- the layout ---- */

typedef struct {
	double anchor, bar_y, sp, icon, ih; /* the chosen category's centre, the line's y, its spacing, the sizes */
	Rect pr;			     /* the panel when it is open */
} Lay;

static Lay layout(const App *a)
{
	const Canvas *c = &a->v.cv;
	Lay l;
	if (a->narrow) {
		l.anchor = c->w * 0.2, l.bar_y = c->h * 0.17, l.sp = S(a, 104), l.icon = S(a, 50), l.ih = S(a, 62);
		int ph = (int)(c->h * 0.74);
		l.pr = (Rect){0, c->h - ph, c->w, ph};
	} else {
		l.anchor = c->w * 0.24, l.bar_y = c->h * 0.27, l.sp = S(a, 150), l.icon = S(a, 64), l.ih = S(a, 70);
		int pw = (int)fmin(c->w * 0.46, S(a, 600));
		l.pr = (Rect){c->w - pw, 0, pw, c->h};
	}
	return l;
}

/* the y of the item at D items from the chosen one: under the line from 0, above it before */
static double item_y(const App *a, const Lay *l, double d)
{
	double below = l->bar_y + l->icon * 0.5 + S(a, 46) + l->ih * 0.5, above = l->bar_y - l->icon * 0.5 - S(a, 22) - l->ih * 0.5;
	if (d >= 0)
		return below + d * l->ih * (d < 1 ? 1.25 : 1) + (d >= 1 ? l->ih * 0.25 : 0);
	if (d <= -1)
		return above + (d + 1) * l->ih;
	return above + (below - above) * (d + 1);
}

/* ---- the picture ---- */

static void draw_cats(App *a, const Lay *l, int al)
{
	Canvas *c = &a->v.cv;
	for (int k = 0; k < NCAT; k++) {
		double d = k - a->catpos, x = l->anchor + d * l->sp + a->dragx;
		if (x < -l->sp || x > c->w + l->sp)
			continue;
		double near = 1 - fmin(1, fabs(d));
		double sz = l->icon * (0.7 + 0.3 * near);
		int ca = al * (int)(110 + 145 * near) / 255;
		if (near > 0.01)
			disc(c, x, l->bar_y, sz * 0.95, 0xffffff, (int)(18 * near * al / 255));
		glyph(a, k, x, l->bar_y, sz * 0.78, 0xffffff, ca);
		int px = S(a, a->narrow ? 14 : 16);
		int tw = ft_width(cat_name[k], -1, FT_REG, px);
		ft_draw(c, (int)(x - tw / 2.0), (int)(l->bar_y + l->icon * 0.5 + S(a, 10)), cat_name[k], -1, FT_REG, px,
			0xffffff, ca * (int)(60 + 195 * near) / 255);
		hot(a, HID(H_CAT, k), (Rect){(int)(x - l->sp / 2), (int)(l->bar_y - l->icon * 0.7), (int)l->sp,
					     (int)(l->icon * 1.4 + S(a, 30))});
	}
}

static void draw_items(App *a, const Lay *l, int al)
{
	Canvas *c = &a->v.cv;
	int k = (int)floor(a->catpos + 0.5);
	double off = fabs(k - a->catpos);
	if (off > 0.5)
		return;
	int ia = (int)(al * (1 - off * 2));
	if (k != a->cat)
		make_items(a, k);
	double pos = a->itempos[k] - a->dragy / l->ih;
	double x = l->anchor + (k - a->catpos) * l->sp + a->dragx;
	int tx = (int)(x + l->icon * 0.5 + S(a, 18)), tw = c->w - tx - S(a, 24);
	if (a->panel && !a->narrow)
		tw = l->pr.x - tx - S(a, 16);
	for (int i = 0; i < a->nitems; i++) {
		double d = i - pos;
		double y = item_y(a, l, d);
		if (y < -l->ih || y > c->h + l->ih)
			continue;
		double sel = 1 - fmin(1, fabs(d));
		double sz = l->icon * (0.62 + 0.38 * sel);
		/* an item that crosses the line fades there */
		double dl = fabs(y - l->bar_y) / (l->icon * 0.9);
		int a1 = (int)(ia * fmin(1, dl) * (d < 0 ? 0.55 : 0.75 + 0.25 * sel));
		if (a1 <= 0)
			continue;
		const Item *it = &a->items[i];
		if (sel > 0.05 && k == a->cat) {
			int gw = (int)fmin(tw + (tx - x) + l->icon, c->w);
			rrect(c, (Rect){(int)(x - l->icon * 0.62), (int)(y - l->ih * 0.62), gw, (int)(l->ih * 1.24)}, S(a, 10),
			      0xffffff, (int)(22 * sel * ia / 255));
		}
		item_icon(a, it, x, y, sz, a1);
		int px = S(a, (a->narrow ? 17 : 20) + 3 * sel);
		int th = ft_line(FT_BOLD, px);
		int ty = (int)(y - (sel > 0.5 ? th : th / 2.0));
		ft_draw_fit(c, tx, ty, tw, it->title, sel > 0.5 ? FT_BOLD : FT_REG, px, 0xffffff, a1);
		if (sel > 0.5)
			ft_draw_fit(c, tx, ty + th + S(a, 2), tw, it->sub, FT_REG, S(a, a->narrow ? 13 : 15), 0xd0d0d8,
				    (int)(a1 * (sel - 0.5) * 2));
		if (k == a->cat && it->act == A_LOG && a->cat == C_MAKE && i == 0 && a->f.total > 0 &&
		    a->f.phase == B_STEPS) {
			int bw = (int)fmin(tw, S(a, 360)), by = ty + th + S(a, 26);
			rrect(c, (Rect){tx, by, bw, S(a, 6)}, S(a, 3), 0xffffff, a1 / 5);
			rrect(c, (Rect){tx, by, (int)(bw * (double)a->f.step / a->f.total), S(a, 6)}, S(a, 3), M_YELLOW, a1);
		}
		if (k == a->cat)
			hot(a, HID(H_ITEM, i), (Rect){(int)(x - l->icon * 0.6), (int)(y - l->ih / 2), c->w, (int)l->ih});
	}
	if (k != a->cat)
		make_items(a, a->cat);
}

static void draw_log(App *a, Rect r, int al)
{
	Canvas *c = &a->v.cv;
	static const uint32_t kc[] = {0xe0e0e0, M_VIOLET, M_GREEN, M_RED, M_YELLOW, M_GREEN};
	int px = S(a, a->narrow ? 11 : 13), lh = ft_line(FT_MONO, px), rows = r.h / (lh ? lh : 1);
	int maxback = a->f.nlog > rows ? a->f.nlog - rows : 0;
	if (a->logback > maxback)
		a->logback = maxback;
	if (a->logback < 0)
		a->logback = 0;
	int first = a->f.nlog - rows - a->logback;
	if (first < 0)
		first = 0;
	cv_clip(c, r);
	if (!a->f.nlog)
		ft_draw(c, r.x, r.y, "No messages yet.", -1, FT_REG, S(a, 15), M_DIM, al);
	for (int i = 0; i < rows && first + i < a->f.nlog; i++) {
		const LogLine *ln = &a->f.log[first + i];
		ft_draw(c, r.x, r.y + i * lh, ln->s, -1, FT_MONO, px, kc[ln->kind], al);
	}
	cv_noclip(c);
}

static void draw_panel(App *a, const Lay *l)
{
	if (a->panelv <= 0.001)
		return;
	Canvas *c = &a->v.cv;
	double e = mt_ease(a->panelv);
	Rect pr = l->pr;
	if (a->narrow)
		pr.y += (int)((1 - e) * pr.h);
	else
		pr.x += (int)((1 - e) * pr.w);
	int al = (int)(255 * e);
	/* the shade over the rest: a press there closes the panel */
	mt_fill(c, (Rect){0, 0, c->w, c->h}, 0x000000, (int)(90 * e));
	hot(a, HID(H_SHADE, 0), (Rect){0, 0, c->w, c->h});
	if (a->narrow)
		rrect(c, pr, S(a, 18), 0x16161c, (int)(240 * e));
	else
		mt_fill(c, pr, 0x16161c, (int)(236 * e));
	mt_fill(c, a->narrow ? (Rect){pr.x, pr.y, pr.w, S(a, 2)} : (Rect){pr.x, pr.y, S(a, 2), pr.h},
		a->panel == PN_LOG ? M_YELLOW : a->panel == PN_PLAY ? M_GREEN : M_VIOLET, al);
	hot(a, HID(H_SHADE, 1), pr);
	int pad = S(a, a->narrow ? 18 : 28), x0 = pr.x + pad, w = pr.w - 2 * pad, y = pr.y + pad;
	if (a->narrow)
		mt_fill(c, (Rect){pr.x + pr.w / 2 - S(a, 22), pr.y + S(a, 8), S(a, 44), S(a, 4)}, 0xffffff, al / 3);
	/* the back arrow: for a finger and a mouse */
	int bs = S(a, 40);
	Rect back = {x0 - S(a, 6), y - S(a, 6), bs, bs};
	double p[6] = {back.x + bs * 0.62, back.y + bs * 0.25, back.x + bs * 0.62, back.y + bs * 0.75, back.x + bs * 0.3,
		       back.y + bs * 0.5};
	tri(c, p, 0xffffff, al);
	hot(a, HID(H_BACK, 0), back);
	if (a->panel == PN_LOG) {
		ft_draw(c, x0 + bs, y, "Messages", -1, FT_LIGHT, S(a, 26), 0xffffff, al);
		y += S(a, 48);
		draw_log(a, (Rect){x0, y, w, pr.y + pr.h - y - pad}, al);
		return;
	}
	make_rows(a);
	if (a->psel >= a->nrows)
		a->psel = a->nrows - 1;
	/* the rows' heights, and the scroll that keeps the chosen one in view */
	int top = y, bottom = pr.y + pr.h - pad, ys[MAXROW], hs[MAXROW], yy = 0;
	for (int i = 0; i < a->nrows; i++) {
		const Row *r = &a->rows[i];
		int h;
		if (r->kind == R_HEAD)
			h = i == 0 ? S(a, 48) : S(a, 44);
		else if (r->kind == R_INFO)
			h = ft_draw_wrap(NULL, 0, 0, w, r->label, FT_REG, S(a, 15), 0, 0, 3) +
			    (r->value[0] ? ft_draw_wrap(NULL, 0, 0, w, r->value, FT_REG, S(a, 14), 0, 0, 3) : 0) + S(a, 10);
		else
			h = S(a, 30) + (r->value[0] ? S(a, 22) : 0) + S(a, 14);
		ys[i] = yy, hs[i] = h, yy += h;
	}
	int view = bottom - top;
	if (a->psel >= 0) {
		if (ys[a->psel] - a->pscroll_to < 0)
			a->pscroll_to = ys[a->psel] - S(a, 8);
		if (ys[a->psel] + hs[a->psel] - a->pscroll_to > view)
			a->pscroll_to = ys[a->psel] + hs[a->psel] - view + S(a, 8);
	}
	a->pscroll_to = clampd(a->pscroll_to, 0, fmax(0, yy - view));
	cv_clip(c, (Rect){pr.x, top, pr.w, view});
	for (int i = 0; i < a->nrows; i++) {
		const Row *r = &a->rows[i];
		int ry = top + ys[i] - (int)a->pscroll;
		if (ry + hs[i] < top || ry > bottom)
			continue;
		if (r->kind == R_HEAD) {
			if (i == 0)
				ft_draw_fit(c, x0 + bs, ry, w - bs, r->label, FT_LIGHT, S(a, 26), 0xffffff, al);
			else
				ft_draw_fit(c, x0, ry + S(a, 14), w, r->label, FT_BOLD, S(a, 16), M_DIM, al);
			continue;
		}
		if (r->kind == R_INFO) {
			int hh = ft_draw_wrap(c, x0, ry, w, r->label, FT_REG, S(a, 15), 0xd8d8e0, al, 3);
			if (r->value[0])
				ft_draw_wrap(c, x0, ry + hh, w, r->value, FT_REG, S(a, 14), M_DIM, al, 3);
			continue;
		}
		int on = i == a->psel;
		Rect rr = {x0 - S(a, 10), ry, w + S(a, 20), hs[i] - S(a, 6)};
		if (on)
			rrect(c, rr, S(a, 10), 0xffffff, al / 7);
		hot(a, HID(H_ROW, i), rr);
		int ta = r->en ? al : al / 3, lx = x0 + S(a, 34);
		/* a radio, a switch or an arrow at the left */
		double cy = ry + S(a, 18);
		if (r->act == P_MODE || r->act == P_GPU) {
			ring(c, x0 + S(a, 10), cy, S(a, 9), S(a, 2), 0xffffff, ta);
			if (r->on)
				disc(c, x0 + S(a, 10), cy, S(a, 5), M_VIOLET, ta);
		} else if (r->act == P_FLAG) {
			rrect(c, (Rect){x0, (int)cy - S(a, 8), S(a, 26), S(a, 16)}, S(a, 8), r->on ? M_GREEN : 0x55555c, ta);
			disc(c, x0 + (r->on ? S(a, 18) : S(a, 8)), cy, S(a, 6), 0xffffff, ta);
		} else {
			double q[6] = {x0 + S(a, 4), cy - S(a, 6), x0 + S(a, 4), cy + S(a, 6), x0 + S(a, 14), cy};
			tri(c, q, r->act == P_MAKE ? M_VIOLET : 0xffffff, ta);
		}
		int tagw = 0;
		if (r->tag) {
			const char *tg = r->tag == 1 ? "Needed" : "Usual";
			tagw = ft_width(tg, -1, FT_BOLD, S(a, 12)) + S(a, 14);
			rrect(c, (Rect){x0 + w - tagw, ry + S(a, 8), tagw, S(a, 20)}, S(a, 10),
			      r->tag == 1 ? (r->on ? M_GREEN : M_YELLOW) : M_MIST, ta);
			ft_draw(c, x0 + w - tagw + S(a, 7), ry + S(a, 8) + (S(a, 20) - ft_line(FT_BOLD, S(a, 12))) / 2, tg, -1,
				FT_BOLD, S(a, 12), M_INK, ta);
		}
		ft_draw_fit(c, lx, ry + S(a, 6), w - (lx - x0) - tagw - S(a, 6), r->label, FT_REG, S(a, 17), 0xffffff, ta);
		if (r->value[0])
			ft_draw_fit(c, lx, ry + S(a, 30), w - (lx - x0), r->value, FT_REG, S(a, 14), M_DIM, ta);
	}
	cv_noclip(c);
}

static void draw_dialog(App *a)
{
	if (a->dlgv <= 0.001)
		return;
	Canvas *c = &a->v.cv;
	Fe *f = &a->f;
	double e = mt_ease(a->dlgv);
	int al = (int)(255 * e);
	mt_fill(c, (Rect){0, 0, c->w, c->h}, 0x000000, (int)(150 * e));
	a->nhot = 0; /* a dialog takes all the presses */
	int w = (int)fmin(c->w - S(a, 32), S(a, 560)), pad = S(a, 26);
	char title[128], text[1200], small[700] = "";
	const char *b[2];
	int nb = dlg_buttons(a, b);
	if (a->dlg == DL_QUIT) {
		snprintf(title, sizeof title, "Quit xspe?");
		snprintf(text, sizeof text, "%s",
			 f->b.pid && f->r.pid ? "A build and a game run now. Quit stops both."
			 : f->b.pid	  ? "An emulator is being made now. Quit stops it; what is made so far stays."
			 : f->r.pid	  ? "A game runs now. Quit stops it."
					  : "Your choices are kept for the next time.");
	} else if (a->dlg == DL_NEED) {
		snprintf(title, sizeof title, "One file first");
		snprintf(text, sizeof text,
			 "%s needs a file from your own console before a game can start. Choose it once: xspe keeps it.",
			 f->need_cons);
		snprintf(small, sizeof small, "%s (%s)", f->need.what, f->need.name);
	} else {
		snprintf(title, sizeof title, "xspe");
		snprintf(text, sizeof text, "%s", f->msg);
	}
	int iw = w - 2 * pad;
	int h = pad + S(a, 40) + ft_draw_wrap(NULL, 0, 0, iw, text, FT_REG, S(a, 16), 0, 0, 6) +
		(small[0] ? ft_draw_wrap(NULL, 0, 0, iw, small, FT_REG, S(a, 14), 0, 0, 3) + S(a, 8) : 0) + S(a, 24) +
		S(a, 48) + pad;
	Rect r = {(c->w - w) / 2, (c->h - h) / 2 + (int)((1 - e) * S(a, 24)), w, h};
	rrect(c, r, S(a, 16), 0x1c1c24, (int)(250 * e));
	int x = r.x + pad, y = r.y + pad;
	ft_draw(c, x, y, title, -1, FT_LIGHT, S(a, 26), 0xffffff, al);
	y += S(a, 40);
	y += ft_draw_wrap(c, x, y, iw, text, FT_REG, S(a, 16), 0xe8e8f0, al, 6);
	if (small[0])
		y += S(a, 8) + ft_draw_wrap(c, x, y + S(a, 8), iw, small, FT_REG, S(a, 14), M_DIM, al, 3);
	y += S(a, 24);
	a->ndbtn = nb;
	int bw = (iw - S(a, 12) * (nb - 1)) / nb;
	for (int i = 0; i < nb; i++) {
		Rect br = {x + i * (bw + S(a, 12)), y, bw, S(a, 48)};
		int on = i == a->dsel;
		rrect(c, br, S(a, 24), on ? (a->dlg == DL_QUIT && i == 0 ? M_RED : M_VIOLET) : 0x3a3a44, al);
		int tw = ft_width(b[i], -1, FT_BOLD, S(a, 17));
		ft_draw(c, br.x + (br.w - tw) / 2, br.y + (br.h - ft_line(FT_BOLD, S(a, 17))) / 2, b[i], -1, FT_BOLD,
			S(a, 17), on ? M_INK : 0xffffff, al);
		hot(a, HID(H_DBTN, i), br);
	}
}

static void draw_status(App *a)
{
	Canvas *c = &a->v.cv;
	Fe *f = &a->f;
	int px = S(a, 14), y = S(a, 18), x = c->w - S(a, 20);
	char s[160], buf[96];
	const char *chips[2] = {NULL, NULL};
	char ga[300];
	if (f->b.pid) {
		char t[128];
		fe_title(&f->machs[f->bmach], t, sizeof t);
		snprintf(s, sizeof s, "Making %s: %s", t, fe_phase_words(f, buf, sizeof buf));
		chips[0] = s;
	}
	if (f->r.pid) {
		snprintf(ga, sizeof ga, "Playing %s", f->rgame);
		chips[1] = ga;
	}
	for (int i = 0; i < 2; i++) {
		if (!chips[i])
			continue;
		int tw = ft_width(chips[i], -1, FT_REG, px), cw = (int)fmin(tw + S(a, 28), c->w - S(a, 40));
		x = c->w - S(a, 20) - cw;
		rrect(c, (Rect){x, y, cw, S(a, 28)}, S(a, 14), 0x000000, 110);
		disc(c, x + S(a, 13), y + S(a, 14), S(a, 4), i ? M_GREEN : M_YELLOW,
		     (int)(160 + 95 * sin(a->t * 4)));
		ft_draw_fit(c, x + S(a, 22), y + (S(a, 28) - ft_line(FT_REG, px)) / 2, cw - S(a, 28), chips[i], FT_REG, px,
			    0xffffff, 230);
		y += S(a, 34);
	}
	if (!a->narrow) {
		ft_draw(c, S(a, 28), S(a, 22), "xspe", -1, FT_LIGHT, S(a, 22), 0xffffff, 200);
		const char *hint = a->dlg ? "Left, Right: choose   Enter: press   Esc: close"
				   : a->panel ? "Up, Down: choose   Enter: press   Esc: back"
					      : "Arrows: move   Enter: open   Esc: quit";
		ft_draw(c, S(a, 28), c->h - S(a, 34), hint, -1, FT_REG, S(a, 13), 0xffffff, 120);
	}
	if (a->toast[0]) {
		double k = a->t - a->toast_t;
		if (k > 4) {
			a->toast[0] = 0;
			return;
		}
		int ta = (int)(255 * fmin(1, fmin(k * 5, (4 - k) * 2)));
		int tw = (int)fmin(ft_width(a->toast, -1, FT_REG, S(a, 15)) + S(a, 36), c->w - S(a, 24));
		Rect r = {(c->w - tw) / 2, c->h - S(a, a->narrow ? 86 : 84), tw, S(a, 40)};
		rrect(c, r, S(a, 20), 0x2a2a34, ta * 230 / 255);
		ft_draw_fit(c, r.x + S(a, 18), r.y + (r.h - ft_line(FT_REG, S(a, 15))) / 2, tw - S(a, 36), a->toast, FT_REG,
			    S(a, 15), 0xffffff, ta);
	}
}

static void frame(App *a)
{
	Canvas *c = &a->v.cv;
	a->narrow = c->w < S(a, 640);
	a->nhot = 0;
	mt_layer = 255;
	cv_noclip(c);
	background(a);
	Lay l = layout(a);
	int al = (int)(255 * mt_ease(a->intro));
	if (a->panel && !a->narrow)
		al = al * (int)(255 - 120 * mt_ease(a->panelv)) / 255;
	make_items(a, a->cat);
	draw_cats(a, &l, al);
	draw_items(a, &l, al);
	mt_layer = 255;
	draw_panel(a, &l);
	draw_status(a);
	draw_dialog(a);
}

/* ---- the motion ---- */

static int step(App *a, double dt)
{
	double k = 1 - exp(-dt * 13), moving = 0;
	double tgt = a->cat;
	moving += fabs(tgt - a->catpos);
	a->catpos += (tgt - a->catpos) * k;
	for (int i = 0; i < NCAT; i++) {
		moving += fabs(a->isel[i] - a->itempos[i]);
		a->itempos[i] += (a->isel[i] - a->itempos[i]) * k;
	}
	double pt = a->panel ? 1 : 0, dt2 = a->dlg ? 1 : 0;
	moving += fabs(pt - a->panelv) + fabs(dt2 - a->dlgv) + fabs(a->pscroll_to - a->pscroll) / 100;
	a->panelv += (pt - a->panelv) * (1 - exp(-dt * 16));
	a->dlgv += (dt2 - a->dlgv) * (1 - exp(-dt * 18));
	a->pscroll += (a->pscroll_to - a->pscroll) * k;
	if (a->intro < 1)
		a->intro = fmin(1, a->intro + dt / 0.7), moving += 1;
	return moving > 0.002;
}

/* ---- the input ---- */

static void clamp_sel(App *a)
{
	make_items(a, a->cat);
	if (a->isel[a->cat] >= a->nitems)
		a->isel[a->cat] = a->nitems - 1;
	if (a->isel[a->cat] < 0)
		a->isel[a->cat] = 0;
}

static void row_step(App *a, int d)
{
	make_rows(a);
	for (int i = a->psel + d; i >= 0 && i < a->nrows; i += d)
		if (a->rows[i].kind == R_ITEM && a->rows[i].en) {
			a->psel = i;
			return;
		}
}

/* the moves: from the keys, the gamepad and the wheel */
enum { K_LEFT, K_RIGHT, K_UP, K_DOWN, K_OK, K_BACK, K_PGUP, K_PGDN };

static void nav(App *a, int k)
{
	if (a->dlg) {
		if (k == K_LEFT || k == K_UP)
			a->dsel = a->dsel > 0 ? a->dsel - 1 : 0;
		else if (k == K_RIGHT || k == K_DOWN)
			a->dsel = a->dsel + 1 < a->ndbtn ? a->dsel + 1 : a->dsel;
		else if (k == K_OK)
			dlg_press(a, a->dsel);
		else if (k == K_BACK)
			a->dlg = DL_NONE;
		return;
	}
	if (a->panel == PN_LOG) {
		if (k == K_UP || k == K_PGUP)
			a->logback += k == K_UP ? 1 : 20;
		else if (k == K_DOWN || k == K_PGDN)
			a->logback -= k == K_DOWN ? 1 : 20;
		else if (k == K_BACK || k == K_LEFT || k == K_OK)
			close_panel(a);
		return;
	}
	if (a->panel) {
		if (k == K_UP || k == K_DOWN)
			row_step(a, k == K_UP ? -1 : 1);
		else if (k == K_PGUP || k == K_PGDN)
			for (int i = 0; i < 6; i++)
				row_step(a, k == K_PGUP ? -1 : 1);
		else if (k == K_OK && a->psel >= 0) {
			make_rows(a);
			act_row(a, &a->rows[a->psel]);
		} else if (k == K_BACK || (k == K_LEFT && !a->narrow))
			close_panel(a);
		return;
	}
	make_items(a, a->cat);
	int *s = &a->isel[a->cat];
	switch (k) {
	case K_LEFT:
	case K_RIGHT:
		if (a->cat == C_SETTINGS && a->items[*s].act == A_JOBS) {
			a->f.jobs += k == K_LEFT ? -1 : 1;
			a->f.jobs = a->f.jobs < 1 ? 1 : a->f.jobs > 256 ? 256 : a->f.jobs;
			break;
		}
		go_cat(a, a->cat + (k == K_LEFT ? -1 : 1));
		break;
	case K_UP:
	case K_DOWN:
	case K_PGUP:
	case K_PGDN:
		*s += (k == K_UP ? -1 : k == K_DOWN ? 1 : k == K_PGUP ? -8 : 8);
		clamp_sel(a);
		break;
	case K_OK:
		if (*s < a->nitems)
			act_item(a, &a->items[*s]);
		break;
	case K_BACK:
		open_dialog(a, DL_QUIT);
		break;
	}
}

static void press_at(App *a, int x, int y)
{
	int id = 0;
	for (int i = a->nhot - 1; i >= 0 && !id; i--)
		if (inside(a->hot[i].r, x, y))
			id = a->hot[i].id;
	int kind = id >> 16, i = id & 0xffff;
	if (a->dlg) {
		if (kind == H_DBTN)
			dlg_press(a, i);
		return;
	}
	if (a->panel) {
		if (kind == H_ROW) {
			a->psel = i;
			make_rows(a);
			act_row(a, &a->rows[i]);
		} else if (kind == H_BACK || (kind == H_SHADE && i == 0))
			close_panel(a);
		return;
	}
	if (kind == H_CAT) {
		go_cat(a, i);
	} else if (kind == H_ITEM) {
		a->isel[a->cat] = i;
		make_items(a, a->cat);
		if (i < a->nitems)
			act_item(a, &a->items[i]);
	}
}

/* the end of a drag: the bar and the column move by the steps it crossed */
static void drag_end(App *a)
{
	Lay l = layout(a);
	if (a->panel == PN_LOG) {
		a->logback += (int)(a->dragy / ft_line(FT_MONO, S(a, 13)));
	} else if (a->panel) {
		a->pscroll_to = a->pscroll -= a->dragy;
		a->psel = -1;
	} else if (fabs(a->dragx) > fabs(a->dragy)) {
		int n = (int)floor(-a->dragx / l.sp + 0.5);
		a->catpos += a->dragx / l.sp;
		go_cat(a, a->cat + n);
	} else {
		int n = (int)floor(-a->dragy / l.ih + 0.5);
		a->itempos[a->cat] -= a->dragy / l.ih;
		a->isel[a->cat] += n;
		clamp_sel(a);
	}
	a->dragx = a->dragy = 0;
}

static void on_event(App *a, const SDL_Event *e)
{
	switch (e->type) {
	case SDL_EVENT_QUIT:
		if (a->f.b.pid || a->f.r.pid)
			open_dialog(a, DL_QUIT);
		else
			a->quit = 1;
		break;
	case SDL_EVENT_KEY_DOWN:
		switch (e->key.key) {
		case SDLK_LEFT: nav(a, K_LEFT); break;
		case SDLK_RIGHT: nav(a, K_RIGHT); break;
		case SDLK_UP: nav(a, K_UP); break;
		case SDLK_DOWN: nav(a, K_DOWN); break;
		case SDLK_PAGEUP: nav(a, K_PGUP); break;
		case SDLK_PAGEDOWN: nav(a, K_PGDN); break;
		case SDLK_RETURN:
		case SDLK_KP_ENTER:
		case SDLK_SPACE: nav(a, K_OK); break;
		case SDLK_ESCAPE:
		case SDLK_BACKSPACE:
		case SDLK_AC_BACK: nav(a, K_BACK); break;
		case SDLK_TAB: nav(a, (e->key.mod & SDL_KMOD_SHIFT) ? K_LEFT : K_RIGHT); break;
		}
		break;
	case SDL_EVENT_MOUSE_BUTTON_DOWN:
		if (e->button.button == SDL_BUTTON_LEFT)
			a->down = 1, a->dragging = 0, a->downx = (int)e->button.x, a->downy = (int)e->button.y;
		break;
	case SDL_EVENT_MOUSE_MOTION:
		a->mx = (int)e->motion.x, a->my = (int)e->motion.y;
		if (a->down && !a->dlg) {
			int dx = a->mx - a->downx, dy = a->my - a->downy;
			if (!a->dragging && dx * dx + dy * dy > S(a, 10) * S(a, 10))
				a->dragging = 1;
			if (a->dragging) {
				int horiz = abs(dx) > abs(dy) && !a->panel;
				a->dragx = horiz ? dx : 0, a->dragy = horiz ? 0 : dy;
			}
		}
		break;
	case SDL_EVENT_MOUSE_BUTTON_UP:
		if (e->button.button != SDL_BUTTON_LEFT || !a->down)
			break;
		a->down = 0;
		if (a->dragging)
			drag_end(a);
		else
			press_at(a, (int)e->button.x, (int)e->button.y);
		a->dragging = 0;
		break;
	case SDL_EVENT_MOUSE_WHEEL: {
		double wy = e->wheel.y, wx = e->wheel.x;
		if (fabs(wx) > fabs(wy) && !a->panel && !a->dlg)
			nav(a, wx > 0 ? K_RIGHT : K_LEFT);
		else if (a->panel == PN_LOG)
			a->logback += (int)(wy * 3);
		else if (a->panel)
			a->pscroll_to -= wy * S(a, 60), a->psel = -1;
		else if (wy)
			nav(a, wy > 0 ? K_UP : K_DOWN);
		break;
	}
	case SDL_EVENT_GAMEPAD_ADDED:
		if (!a->pad)
			a->pad = SDL_OpenGamepad(e->gdevice.which);
		break;
	case SDL_EVENT_GAMEPAD_REMOVED:
		if (a->pad && SDL_GetGamepadID(a->pad) == e->gdevice.which) {
			SDL_CloseGamepad(a->pad);
			a->pad = NULL;
		}
		break;
	case SDL_EVENT_GAMEPAD_BUTTON_DOWN:
		switch (e->gbutton.button) {
		case SDL_GAMEPAD_BUTTON_DPAD_LEFT: nav(a, K_LEFT); break;
		case SDL_GAMEPAD_BUTTON_DPAD_RIGHT: nav(a, K_RIGHT); break;
		case SDL_GAMEPAD_BUTTON_DPAD_UP: nav(a, K_UP); break;
		case SDL_GAMEPAD_BUTTON_DPAD_DOWN: nav(a, K_DOWN); break;
		case SDL_GAMEPAD_BUTTON_LEFT_SHOULDER: nav(a, K_PGUP); break;
		case SDL_GAMEPAD_BUTTON_RIGHT_SHOULDER: nav(a, K_PGDN); break;
		case SDL_GAMEPAD_BUTTON_SOUTH:
		case SDL_GAMEPAD_BUTTON_START: nav(a, K_OK); break;
		case SDL_GAMEPAD_BUTTON_EAST:
		case SDL_GAMEPAD_BUTTON_BACK: nav(a, K_BACK); break;
		}
		break;
	case SDL_EVENT_GAMEPAD_AXIS_MOTION: {
		/* the left stick: one step each time it leaves the middle */
		int v = e->gaxis.value, dir = v > 20000 ? 1 : v < -20000 ? -1 : 0;
		if (e->gaxis.axis == SDL_GAMEPAD_AXIS_LEFTX) {
			if (dir && dir != a->padx)
				nav(a, dir > 0 ? K_RIGHT : K_LEFT);
			a->padx = dir;
		} else if (e->gaxis.axis == SDL_GAMEPAD_AXIS_LEFTY) {
			if (dir && dir != a->pady)
				nav(a, dir > 0 ? K_DOWN : K_UP);
			a->pady = dir;
		}
		break;
	}
	default:
		if (e->type == sv_pick_event())
			sv_pick_take(&a->f);
		break;
	}
}

/* what the shell asks (front.h): its dialog */
static void take_ask(App *a)
{
	if (!a->f.ask)
		return;
	open_dialog(a, a->f.ask == FE_ASK_NEED ? DL_NEED : DL_MSG);
	a->f.ask = FE_ASK_NONE;
}

static void say(void *ui, const char *s, int kind)
{
	App *a = ui;
	(void)kind;
	snprintf(a->toast, sizeof a->toast, "%s", s);
	a->toast_t = a->t;
}

/* the window's loop; SHOT: the presses in turn, each when the screen is still, then WAIT ms, then the picture */
static int run(App *a, const char *shot, int wait_ms)
{
	int nc = 0, frames = 0, dirty = 1;
	double end = -1;
	a->last = now_s();
	while (!a->quit) {
		SDL_Event e;
		while (SDL_PollEvent(&e))
			on_event(a, &e), dirty = 1;
		if (fe_read_children(&a->f))
			dirty = 1;
		take_ask(a);
		double n = now_s(), dt = shot ? 1 / 60.0 : fmin(0.1, n - a->last);
		a->last = n;
		a->t += dt;
		int moving = step(a, dt);
		/* the background moves always: at 30 pictures a second when nothing else does, 60 when it does */
		SDL_Surface *s;
		if (sv_begin(&a->v, &s))
			dirty = 1;
		frame(a);
		sv_present(&a->v, s);
		frames++;
		(void)dirty;
		dirty = 0;
		if (shot) {
			int still = !moving && !a->down;
			if (nc < a->nclick && frames > 2 && still) {
				sv_click(a->click_xy[2 * nc], a->click_xy[2 * nc + 1]);
				nc++;
				continue;
			}
			/* the wait is in real time: a child (the options) has its time */
			if (nc == a->nclick && end < 0 && still)
				end = now_s() + wait_ms / 1000.0;
			if (end >= 0 && now_s() >= end) {
				if (sv_begin(&a->v, &s))
					frame(a);
				frame(a);
				int rc = cv_write_ppm(&a->v.cv, shot) ? 1 : 0;
				if (rc)
					fprintf(stderr, "xmb: cannot write %s\n", shot);
				return rc;
			}
			SDL_Delay(4);
			continue;
		}
		int busy = moving || a->down || a->f.b.pid || a->f.r.pid || a->f.o.pid;
		if (SDL_WaitEventTimeout(&e, busy ? 16 : 33))
			on_event(a, &e);
	}
	fe_quit(&a->f);
	return 0;
}

int main(int argc, char **argv)
{
	App *a = calloc(1, sizeof *a);
	SvArgs o = {0};
	o.w = 1280, o.h = 720;
	int rc = sv_args(argc, argv, "xmb", "games|consoles|console|build|log|settings", "play|quit", &o);
	if (rc >= 0)
		return rc;
	a->items = calloc(MAXITEM, sizeof *a->items);
	a->nclick = o.nclick;
	memcpy(a->click_xy, o.click_xy, sizeof a->click_xy);
	char err[2048];
	if (ft_init(o.font, err, sizeof err)) {
		fprintf(stderr, "xmb: %s\n", err);
		return 1;
	}
	if (o.shot && !getenv("SDL_VIDEODRIVER"))
		SDL_SetHint(SDL_HINT_VIDEO_DRIVER, "offscreen");
	if (!SDL_Init(SDL_INIT_VIDEO)) {
		fprintf(stderr, "xmb: SDL could not open the screen: %s\n", SDL_GetError());
		return 1;
	}
	/* a gamepad is a choice: without SDL's gamepads, the keys, the mouse and touch still work */
	if (!o.shot && !SDL_InitSubSystem(SDL_INIT_GAMEPAD))
		fprintf(stderr, "xmb: no gamepads: %s\n", SDL_GetError());
	sv_pick_init();
	a->v.win = SDL_CreateWindow("xspe", o.w, o.h, SDL_WINDOW_RESIZABLE);
	if (!a->v.win) {
		fprintf(stderr, "xmb: SDL could not open a window: %s\n", SDL_GetError());
		SDL_Quit();
		return 1;
	}
	a->scale = o.scale > 0 ? o.scale : SDL_GetWindowDisplayScale(a->v.win);
	if (a->scale <= 0)
		a->scale = 1;
	a->shot = o.shot != NULL;
	a->f.say = say, a->f.ui = a;
	fe_init(&a->f, "xmb", o.self, o.srcbuf, o.conf, !o.shot || o.conf, !o.shot, o.games);
	take_ask(a);
	fe_choose_name(&a->f, o.machine, o.mode);
	a->all = o.more;
	a->cat = C_GAMES;
	if (o.screen) {
		static const char *const names[] = {"games", "consoles", "console", "build", "log", "settings"};
		static const int cats[] = {C_GAMES, C_CONSOLES, C_CONSOLES, C_MAKE, C_MESSAGES, C_SETTINGS};
		for (int i = 0; i < 6; i++)
			if (!strcmp(o.screen, names[i]))
				a->cat = cats[i];
		if (!strcmp(o.screen, "console")) {
			if (a->f.cur < 0)
				for (int i = 0; i < a->f.nmach && a->f.cur < 0; i++)
					if (!a->f.machs[i].refused[0])
						fe_choose(&a->f, i);
			if (a->f.cur >= 0) {
				make_items(a, C_CONSOLES);
				for (int i = 0; i < a->nitems; i++)
					if (a->items[i].act == A_CONSOLE && a->items[i].arg == a->f.cur)
						a->isel[C_CONSOLES] = i;
				open_panel(a, PN_CONSOLE, a->f.cur);
			}
		}
		if (!strcmp(o.screen, "log"))
			open_panel(a, PN_LOG, 0);
	}
	if (o.logp && fe_load_log(&a->f, o.logp))
		fprintf(stderr, "xmb: %s: %s\n", o.logp, strerror(errno));
	if (o.dialog) {
		if (!strcmp(o.dialog, "quit"))
			open_dialog(a, DL_QUIT);
		else if (!strcmp(o.dialog, "play") && o.game >= 0 && o.game < a->f.ng) {
			a->cat = C_GAMES;
			make_items(a, C_GAMES);
			for (int i = 0; i < a->nitems; i++)
				if (a->items[i].act == A_GAME && a->items[i].arg == o.game)
					a->isel[C_GAMES] = i;
			a->f.gsel = o.game;
			open_panel(a, PN_PLAY, o.game);
		}
	}
	/* the first picture: the bar in place already, the column too; only the fade in moves */
	a->catpos = a->cat;
	clamp_sel(a);
	for (int i = 0; i < NCAT; i++)
		a->itempos[i] = a->isel[i];
	if (a->panel)
		a->panelv = 1;
	if (a->dlg)
		a->dlgv = 1;
#ifdef SIGPIPE /* Windows has none */
	signal(SIGPIPE, SIG_IGN);
#endif
	rc = run(a, o.shot, o.wait_ms);
	if (a->pad)
		SDL_CloseGamepad(a->pad);
	SDL_DestroyWindow(a->v.win);
	SDL_Quit();
	ft_done();
	return rc;
}
