/* SPDX-License-Identifier: GPL-3.0-or-later
   icons.c: a game's icon from its file name's extension (icons.h). Four pictures, drawn with flat rectangles: a
   disc (a disc image: .iso, .cue, .bin...), a box (a package: .pkg, .nsp...), a cartridge (a cartridge's dump:
   .xci, .nes, .gba...) and a window (a program: .elf, .self, .nro...). The hints only put the consoles in an
   order for the Play dialog; the user still chooses. */
#include "port.h"
#include "icons.h"
#include "ftext.h"
#include "metro.h"

#include <ctype.h>
#include <string.h>

static const GameExt exts[] = {
	{"iso", IC_DISC, "ps2 ps3 psp gc xbox ps1"},
	{"cue", IC_DISC, "ps1"},
	{"bin", IC_DISC, "ps1 md a2600"},
	{"chd", IC_DISC, "ps1 ps2"},
	{"cso", IC_DISC, "psp"},
	{"pkg", IC_PACKAGE, "ps3 ps4 ps5"},
	{"vpk", IC_PACKAGE, "vita"},
	{"nsp", IC_PACKAGE, "nx ounce"},
	{"cia", IC_PACKAGE, "ctr"},
	{"xci", IC_CART, "nx ounce"},
	{"nes", IC_CART, "nes"},
	{"gb", IC_CART, "gb gbc"},
	{"gbc", IC_CART, "gbc"},
	{"gba", IC_CART, "gba"},
	{"nds", IC_CART, "nds"},
	{"3ds", IC_CART, "ctr"},
	{"z64", IC_CART, "n64"},
	{"n64", IC_CART, "n64"},
	{"v64", IC_CART, "n64"},
	{"md", IC_CART, "md"},
	{"gen", IC_CART, "md"},
	{"smd", IC_CART, "md"},
	{"a26", IC_CART, "a2600"},
	{"elf", IC_PROGRAM, "ps3 ps2 ps1 psp"},
	{"self", IC_PROGRAM, "ps3"},
	{"nro", IC_PROGRAM, "nx"},
	{"nso", IC_PROGRAM, "nx"},
	{"xbe", IC_PROGRAM, "xbox"},
	{"exe", IC_PROGRAM, "win32 ps1"},
	{"dol", IC_PROGRAM, "gc"},
	{"pbp", IC_PROGRAM, "psp"},
	{"jar", IC_PROGRAM, "jvm"},
	{"swf", IC_PROGRAM, "flash"},
};

static const uint32_t kind_col[IC_NKINDS] = {M_VIOLET, M_YELLOW, M_GREEN, M_MIST};
static const char *const kind_words[IC_NKINDS] = {"Disc image", "Package", "Cartridge", "Program"};

const GameExt *game_ext(const char *name)
{
	const char *dot = strrchr(name, '.');
	if (!dot || dot == name || strlen(dot + 1) >= 8)
		return NULL;
	char e[8];
	size_t n = 0;
	for (const char *p = dot + 1; *p; p++)
		e[n++] = (char)tolower((unsigned char)*p);
	e[n] = 0;
	for (size_t i = 0; i < sizeof exts / sizeof *exts; i++)
		if (!strcmp(exts[i].ext, e))
			return &exts[i];
	return NULL;
}

int game_console(const char *machine)
{
	size_t n = strlen(machine);
	for (size_t i = 0; i < sizeof exts / sizeof *exts; i++)
		for (const char *h = exts[i].hint; (h = strstr(h, machine)) != NULL; h += n)
			if ((h == exts[i].hint || h[-1] == ' ') && (h[n] == ' ' || !h[n]))
				return 1;
	return 0;
}

const char *icon_words(int kind) { return kind >= 0 && kind < IC_NKINDS ? kind_words[kind] : "File"; }

void icon_draw(Canvas *c, Rect r, int kind, const char *ext, int t)
{
	uint32_t bg = mt_mix(kind_col[kind], 0xffffff, t * 40 / 255);
	uint32_t fg = M_INK;
	mt_fill(c, r, bg, 255);
	int u = r.w / 48 > 1 ? r.w / 48 : 1; /* a unit: the picture is 48 units wide */
	int cx = r.x + r.w / 2, cy = r.y + r.h * 2 / 5;
	switch (kind) {
	case IC_DISC: {
		/* a disc seen flat: a square ring and the hole in the middle */
		int s = 22 * u, h = 6 * u;
		mt_fill(c, (Rect){cx - s / 2, cy - s / 2, s, s}, fg, 255);
		mt_fill(c, (Rect){cx - s / 2 + 2 * u, cy - s / 2 + 2 * u, 3 * u, 3 * u}, bg, 90);
		mt_fill(c, (Rect){cx - h / 2, cy - h / 2, h, h}, bg, 255);
		mt_frame(c, (Rect){cx - h / 2 - u, cy - h / 2 - u, h + 2 * u, h + 2 * u}, u, bg, 120);
		break;
	}
	case IC_PACKAGE: {
		/* a box: its lid, a seam and the tape over both */
		int w = 24 * u, h = 16 * u, lid = 5 * u;
		mt_fill(c, (Rect){cx - w / 2, cy - h / 2 + lid, w, h - lid}, fg, 255);
		mt_fill(c, (Rect){cx - w / 2 - u, cy - h / 2, w + 2 * u, lid}, fg, 255);
		mt_fill(c, (Rect){cx - w / 2, cy - h / 2 + lid, w, u}, bg, 160);
		mt_fill(c, (Rect){cx - 2 * u, cy - h / 2, 4 * u, h}, bg, 200);
		break;
	}
	case IC_CART: {
		/* a cartridge: a body with a cut corner, its label and its contacts */
		int w = 20 * u, h = 22 * u, x = cx - w / 2, y = cy - h / 2;
		mt_fill(c, (Rect){x, y, w, h}, fg, 255);
		mt_fill(c, (Rect){x + w - 4 * u, y, 4 * u, 4 * u}, bg, 255);
		mt_fill(c, (Rect){x + 3 * u, y + 3 * u, w - 9 * u, 9 * u}, bg, 200);
		for (int i = 0; i < 5; i++)
			mt_fill(c, (Rect){x + 3 * u + i * 3 * u, y + h - 4 * u, 2 * u, 3 * u}, bg, 200);
		break;
	}
	default: {
		/* a program: a window with its title bar and a prompt */
		int w = 26 * u, h = 20 * u, x = cx - w / 2, y = cy - h / 2;
		mt_frame(c, (Rect){x, y, w, h}, u + u / 2 > 1 ? u + u / 2 : 2, fg, 255);
		mt_fill(c, (Rect){x, y, w, 4 * u}, fg, 255);
		int px = 8 * u;
		ft_draw(c, x + 3 * u, y + 6 * u, ">_", 2, FT_BOLD, px > 6 ? px : 6, fg, 255);
		break;
	}
	}
	/* the extension under the picture */
	char e[12];
	size_t n = 0;
	for (; ext && ext[n] && n < sizeof e - 1; n++)
		e[n] = (char)toupper((unsigned char)ext[n]);
	e[n] = 0;
	int px = r.h / 7 > 8 ? r.h / 7 : 8;
	int tw = ft_width(e, -1, FT_BOLD, px);
	ft_draw(c, cx - tw / 2, r.y + r.h - px * 2, e, -1, FT_BOLD, px, fg, 230);
}
