/* SPDX-License-Identifier: GPL-3.0-or-later
   icons.h: the icons of the dumb GUI's games (README.md, "The dumb GUI"). A game's icon comes from the extension of
   its file name only: the program never opens or reads a game's file. The icons are drawn in code, with
   rectangles and letters; there are no image files. */
#ifndef GUI_ICONS_H
#define GUI_ICONS_H

#include <stdint.h>

#include "draw.h"

/* the kinds of icon */
enum { IC_DISC, IC_PACKAGE, IC_CART, IC_PROGRAM, IC_NKINDS };

typedef struct {
	const char *ext;   /* lower case, without the dot */
	int kind;
	const char *hint;  /* the consoles that usually read it, most likely first, in src/sys's names */
} GameExt;

/* the extension of NAME (the part after its last dot, any case) as a game's, or NULL when it is not one */
const GameExt *game_ext(const char *name);
/* 1 when MACHINE (src/sys's name) is in a hint: a console whose games the library lists */
int game_console(const char *machine);
/* the kind's words ("Disc image", "Package", ...) */
const char *icon_words(int kind);
/* the icon of KIND in R, with the extension EXT in capitals under the picture; T is 0 to 255, the highlight */
void icon_draw(Canvas *c, Rect r, int kind, const char *ext, int t);

#endif
