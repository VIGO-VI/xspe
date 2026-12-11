/* SPDX-License-Identifier: GPL-3.0-or-later
   ftext.c: the dumb GUI's letters (ftext.h): the system's FreeType renders each glyph into 8-bit coverage, which
   is blended onto the canvas. The fonts are the system's: fontconfig's choice for "sans-serif" in the regular,
   bold and light weights and for "monospace" (with -DHAVE_FC), else the first file of a fixed list that FreeType
   can open. No font is in the tree. */
#include "port.h"
#include "ftext.h"
#include "metro.h"

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include <ft2build.h>
#include FT_FREETYPE_H
#ifdef HAVE_FC
#include <fontconfig/fontconfig.h>
#endif

static FT_Library lib;
static FT_Face faces[FT_NFACES];
static int face_px[FT_NFACES];
static char files[FT_NFACES][512];

/* the usual places of the usual fonts, when fontconfig is not there or finds nothing: Linux's distributions,
   the BSDs' /usr/local, macOS and Windows */
static const char *const try_reg[] = {
	"/usr/share/fonts/noto/NotoSans-Regular.ttf",
	"/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
	"/usr/share/fonts/google-noto/NotoSans-Regular.ttf",
	"/usr/share/fonts/TTF/DejaVuSans.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
	"/usr/share/fonts/dejavu/DejaVuSans.ttf",
	"/usr/share/fonts/dejavu-sans-fonts/DejaVuSans.ttf",
	"/usr/local/share/fonts/dejavu/DejaVuSans.ttf",
	"/usr/local/share/fonts/noto/NotoSans-Regular.ttf",
	"/usr/share/fonts/liberation/LiberationSans-Regular.ttf",
	"/usr/share/fonts/truetype/liberation/LiberationSans-Regular.ttf",
	"/usr/share/fonts/liberation-sans/LiberationSans-Regular.ttf",
	"/usr/X11R6/lib/X11/fonts/TTF/DejaVuSans.ttf",
	"/System/Library/Fonts/Supplemental/Arial.ttf",
	"/Library/Fonts/Arial.ttf",
	"C:/Windows/Fonts/segoeui.ttf",
	NULL};
static const char *const try_bold[] = {
	"/usr/share/fonts/noto/NotoSans-Bold.ttf",
	"/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf",
	"/usr/share/fonts/google-noto/NotoSans-Bold.ttf",
	"/usr/share/fonts/TTF/DejaVuSans-Bold.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
	"/usr/share/fonts/dejavu/DejaVuSans-Bold.ttf",
	"/usr/share/fonts/dejavu-sans-fonts/DejaVuSans-Bold.ttf",
	"/usr/local/share/fonts/dejavu/DejaVuSans-Bold.ttf",
	"/usr/local/share/fonts/noto/NotoSans-Bold.ttf",
	"/usr/share/fonts/liberation/LiberationSans-Bold.ttf",
	"/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
	"/System/Library/Fonts/Supplemental/Arial Bold.ttf",
	"C:/Windows/Fonts/segoeuib.ttf",
	NULL};
static const char *const try_light[] = {
	"/usr/share/fonts/noto/NotoSans-Light.ttf",
	"/usr/share/fonts/truetype/noto/NotoSans-Light.ttf",
	"/usr/share/fonts/google-noto/NotoSans-Light.ttf",
	"/usr/share/fonts/TTF/DejaVuSans-ExtraLight.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSans-ExtraLight.ttf",
	"/usr/local/share/fonts/noto/NotoSans-Light.ttf",
	"C:/Windows/Fonts/segoeuil.ttf",
	NULL};
static const char *const try_mono[] = {
	"/usr/share/fonts/noto/NotoSansMono-Regular.ttf",
	"/usr/share/fonts/truetype/noto/NotoSansMono-Regular.ttf",
	"/usr/share/fonts/TTF/DejaVuSansMono.ttf",
	"/usr/share/fonts/truetype/dejavu/DejaVuSansMono.ttf",
	"/usr/share/fonts/dejavu/DejaVuSansMono.ttf",
	"/usr/local/share/fonts/dejavu/DejaVuSansMono.ttf",
	"/usr/share/fonts/liberation/LiberationMono-Regular.ttf",
	"/usr/share/fonts/truetype/liberation/LiberationMono-Regular.ttf",
	"/System/Library/Fonts/Menlo.ttc",
	"C:/Windows/Fonts/consola.ttf",
	NULL};

static int open_face(int i, const char *path)
{
	FT_Face f;
	if (!path || !path[0] || FT_New_Face(lib, path, 0, &f))
		return 0;
	faces[i] = f;
	face_px[i] = 0;
	snprintf(files[i], sizeof files[i], "%s", path);
	return 1;
}

#ifdef HAVE_FC
static int fc_face(int i, const char *pattern)
{
	FcPattern *p = FcNameParse((const FcChar8 *)pattern);
	if (!p)
		return 0;
	FcConfigSubstitute(NULL, p, FcMatchPattern);
	FcDefaultSubstitute(p);
	FcResult r;
	FcPattern *m = FcFontMatch(NULL, p, &r);
	FcPatternDestroy(p);
	int ok = 0;
	FcChar8 *file;
	if (m && FcPatternGetString(m, FC_FILE, 0, &file) == FcResultMatch)
		ok = open_face(i, (const char *)file);
	if (m)
		FcPatternDestroy(m);
	return ok;
}
#endif

static int list_face(int i, const char *const *paths)
{
	for (int k = 0; paths[k]; k++)
		if (open_face(i, paths[k]))
			return 1;
	return 0;
}

int ft_init(const char *force, char *err, size_t errsize)
{
	if (FT_Init_FreeType(&lib)) {
		snprintf(err, errsize, "FreeType did not start (FT_Init_FreeType)");
		return -1;
	}
	if (force) {
		if (!open_face(FT_REG, force)) {
			snprintf(err, errsize, "FreeType cannot open the font %s", force);
			return -1;
		}
		for (int i = 1; i < FT_NFACES; i++)
			open_face(i, force);
		return 0;
	}
	static const char *const pattern[FT_NFACES] = {"sans-serif:weight=regular", "sans-serif:weight=bold",
							"sans-serif:weight=light", "monospace"};
	static const char *const *const lists[FT_NFACES] = {try_reg, try_bold, try_light, try_mono};
	for (int i = 0; i < FT_NFACES; i++) {
		int ok = 0;
#ifdef HAVE_FC
		ok = fc_face(i, pattern[i]);
#else
		(void)pattern;
#endif
		if (!ok)
			list_face(i, lists[i]);
	}
	if (!faces[FT_REG]) {
		size_t k = (size_t)snprintf(err, errsize,
					    "No font was found. Install a TrueType font (for example DejaVu Sans or Noto "
					    "Sans), or give one with --font FILE.%s Paths tried:",
#ifdef HAVE_FC
					    " fontconfig found no sans-serif font.");
#else
					    " This build has no fontconfig.");
#endif
		for (int i = 0; try_reg[i] && k < errsize; i++)
			k += (size_t)snprintf(err + k, errsize - k, " %s", try_reg[i]);
		return -1;
	}
	for (int i = 1; i < FT_NFACES; i++)
		if (!faces[i])
			open_face(i, files[FT_REG]);
	return 0;
}

/* ---- the glyphs, each rendered once for its face and size ---- */

typedef struct {
	uint32_t cp;
	int face, px; /* px 0: an empty slot */
	int w, h, left, top, adv;
	unsigned char *bm;
} Glyph;

enum { NCACHE = 4096 };
static Glyph cache[NCACHE];
static int ncached;

static void cache_clear(void)
{
	for (int i = 0; i < NCACHE; i++) {
		free(cache[i].bm);
		cache[i].bm = NULL;
		cache[i].px = 0;
	}
	ncached = 0;
}

void ft_done(void)
{
	cache_clear();
	for (int i = 0; i < FT_NFACES; i++)
		if (faces[i]) {
			FT_Done_Face(faces[i]);
			faces[i] = NULL;
		}
	if (lib)
		FT_Done_FreeType(lib);
	lib = NULL;
}

const char *ft_file(int face) { return files[face]; }

static FT_Face sized(int face, int px)
{
	FT_Face f = faces[face] ? faces[face] : faces[FT_REG];
	if (f && face_px[face] != px) {
		FT_Set_Pixel_Sizes(f, 0, (FT_UInt)px);
		face_px[face] = px;
	}
	return f;
}

static const Glyph *glyph(uint32_t cp, int face, int px)
{
	unsigned h = (cp * 2654435761u) ^ (unsigned)(face * 97 + px * 7919);
	for (unsigned k = 0; k < NCACHE; k++) {
		Glyph *g = &cache[(h + k) % NCACHE];
		if (!g->px)
			break;
		if (g->cp == cp && g->face == face && g->px == px)
			return g;
	}
	if (ncached >= NCACHE * 3 / 4)
		cache_clear();
	FT_Face f = sized(face, px);
	if (f && !FT_Get_Char_Index(f, cp) && face != FT_REG) {
		/* a character the face lacks: the regular face's, which may have it */
		FT_Face r = sized(FT_REG, px);
		if (r && FT_Get_Char_Index(r, cp))
			f = r;
	}
	Glyph *g = NULL;
	for (unsigned k = 0; k < NCACHE; k++)
		if (!cache[(h + k) % NCACHE].px) {
			g = &cache[(h + k) % NCACHE];
			break;
		}
	if (!g) {
		/* cannot be: the table is emptied when it is three quarters full */
		cache_clear();
		g = &cache[h % NCACHE];
	}
	memset(g, 0, sizeof *g);
	g->cp = cp, g->face = face, g->px = px;
	ncached++;
	if (!f || FT_Load_Char(f, cp, FT_LOAD_RENDER | FT_LOAD_TARGET_LIGHT))
		return g;
	FT_GlyphSlot s = f->glyph;
	FT_Bitmap *b = &s->bitmap;
	g->w = (int)b->width, g->h = (int)b->rows, g->left = s->bitmap_left, g->top = s->bitmap_top;
	g->adv = (int)((s->advance.x + 32) >> 6);
	if (g->w > 0 && g->h > 0) {
		g->bm = malloc((size_t)g->w * (size_t)g->h);
		for (int y = 0; y < g->h; y++)
			for (int x = 0; x < g->w; x++) {
				const unsigned char *row = b->buffer + (ptrdiff_t)y * b->pitch;
				g->bm[y * g->w + x] = b->pixel_mode == FT_PIXEL_MODE_MONO ? (row[x >> 3] >> (7 - (x & 7)) & 1) * 255
											  : row[x];
			}
	}
	return g;
}

/* the next character of S (N bytes left) as a code point, and its length */
static uint32_t utf8(const unsigned char *s, int n, int *len)
{
	unsigned c = s[0];
	int k = c < 0x80 ? 1 : (c & 0xe0) == 0xc0 ? 2 : (c & 0xf0) == 0xe0 ? 3 : (c & 0xf8) == 0xf0 ? 4 : 0;
	if (!k || k > n) {
		*len = 1;
		return 0xfffd;
	}
	uint32_t cp = k == 1 ? c : c & (0xff >> (k + 1));
	for (int i = 1; i < k; i++) {
		if ((s[i] & 0xc0) != 0x80) {
			*len = 1;
			return 0xfffd;
		}
		cp = cp << 6 | (s[i] & 0x3f);
	}
	*len = k;
	return cp;
}

int ft_line(int face, int px)
{
	FT_Face f = sized(face, px);
	return f ? (int)((f->size->metrics.height + 63) >> 6) : px;
}

int ft_ascent(int face, int px)
{
	FT_Face f = sized(face, px);
	return f ? (int)((f->size->metrics.ascender + 63) >> 6) : px;
}

int ft_width(const char *s, int n, int face, int px)
{
	if (n < 0)
		n = (int)strlen(s);
	int w = 0;
	for (int i = 0; i < n;) {
		int len;
		uint32_t cp = utf8((const unsigned char *)s + i, n - i, &len);
		w += glyph(cp, face, px)->adv;
		i += len;
	}
	return w;
}

int ft_draw(Canvas *c, int x, int y, const char *s, int n, int face, int px, uint32_t col, int a)
{
	if (n < 0)
		n = (int)strlen(s);
	if (!c)
		return ft_width(s, n, face, px); /* measured only */
	int base = y + ft_ascent(face, px), x0 = x;
	for (int i = 0; i < n;) {
		int len;
		uint32_t cp = utf8((const unsigned char *)s + i, n - i, &len);
		i += len;
		const Glyph *g = glyph(cp, face, px);
		for (int gy = 0; g->bm && gy < g->h; gy++) {
			int py = base - g->top + gy;
			if (py < c->clip.y || py >= c->clip.y + c->clip.h)
				continue;
			for (int gx = 0; gx < g->w; gx++) {
				int v = g->bm[gy * g->w + gx];
				if (v)
					mt_dot(c, x + g->left + gx, py, col, v * a / 255);
			}
		}
		x += g->adv;
	}
	return x - x0;
}

int ft_draw_fit(Canvas *c, int x, int y, int w, const char *s, int face, int px, uint32_t col, int a)
{
	int n = (int)strlen(s);
	if (ft_width(s, n, face, px) <= w)
		return ft_draw(c, x, y, s, n, face, px, col, a);
	int dots = ft_width("...", 3, face, px), k = 0, used = 0;
	while (k < n) {
		int len;
		uint32_t cp = utf8((const unsigned char *)s + k, n - k, &len);
		int gw = glyph(cp, face, px)->adv;
		if (used + gw + dots > w)
			break;
		used += gw;
		k += len;
	}
	int d = ft_draw(c, x, y, s, k, face, px, col, a);
	return d + ft_draw(c, x + d, y, "...", 3, face, px, col, a);
}

int ft_draw_wrap(Canvas *c, int x, int y, int w, const char *s, int face, int px, uint32_t col, int a,
		 int maxlines)
{
	int lh = ft_line(face, px), y0 = y, lines = 0;
	while (*s) {
		/* the longest run of words that fits, or one word cut at the width */
		const char *nl = strchr(s, '\n');
		int n = nl ? (int)(nl - s) : (int)strlen(s), take = n;
		if (ft_width(s, n, face, px) > w) {
			take = 0;
			for (int i = 0; i <= n; i++)
				if ((i == n || s[i] == ' ') && ft_width(s, i, face, px) <= w)
					take = i;
			if (!take)
				for (take = 1; take < n && ft_width(s, take + 1, face, px) <= w; take++)
					;
		}
		lines++;
		if (maxlines && lines == maxlines && take < n) {
			char *last = malloc((size_t)n + 1);
			memcpy(last, s, (size_t)n);
			last[n] = 0;
			ft_draw_fit(c, x, y, w, last, face, px, col, a);
			free(last);
			return y + lh - y0;
		}
		ft_draw(c, x, y, s, take, face, px, col, a);
		y += lh;
		s += take;
		while (*s == ' ')
			s++;
		if (*s == '\n' && take == n)
			s++;
	}
	return y - y0;
}
