/* SPDX-License-Identifier: GPL-3.0-or-later
   icons.c: a game's icon from its file name's extension (icons.h). Four pictures, drawn with flat rectangles: a
   disc (a disc image: .iso, .cue, .bin...), a box (a package: .pkg, .nsp...), a cartridge (a cartridge's dump:
   .xci, .nes, .gba...) and a window (a program: .elf, .self, .nro...). The hints only put the consoles in an
   order for the Play dialog; the user still chooses. */
#include "port.h"
#include "icons.h"
#include "front.h"
#include "ftext.h"
#include "metro.h"

#include <ctype.h>
#include <string.h>

static const uint32_t kind_col[IC_NKINDS] = {M_VIOLET, M_YELLOW, M_GREEN, M_MIST};
static const char *const kind_words[IC_NKINDS] = {"Disc image", "Package", "Cartridge", "Program"};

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
