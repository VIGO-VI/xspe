/* ppmdiff.c - two binary PPM (P6) frames compared pixel by pixel: the software rasterizer's against a GPU's.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 *   ppmdiff A.ppm B.ppm [TOL [LIST [DIFF.ppm]]]
 *
 * Prints the size, the pixels that differ at all, those that differ by more than TOL in some channel (default
 * 0), the largest channel difference, and the first LIST (default 16) of the latter as "(x,y) RRGGBB RRGGBB".
 * DIFF.ppm: the differing pixels white (over TOL) or grey (within it) on black. Exit 0 when no pixel is over
 * TOL, 1 when some are, 2 for a file that cannot be read or frames of other sizes.
 */
#include <stdio.h>
#include <stdlib.h>

static unsigned char *load(const char *path, int *w, int *h)
{
	FILE *f = fopen(path, "rb");
	int max, c;
	unsigned char *p;
	if (!f)
		return NULL;
	if (fgetc(f) != 'P' || fgetc(f) != '6') {
		fclose(f);
		return NULL;
	}
	/* comments between the header's fields */
	for (int k = 0; k < 3; k++) {
		int *dst = k == 0 ? w : k == 1 ? h : &max;
		for (;;) {
			c = fgetc(f);
			if (c == '#') {
				while (c != '\n' && c != EOF)
					c = fgetc(f);
			} else if (c != ' ' && c != '\n' && c != '\r' && c != '\t')
				break;
		}
		ungetc(c, f);
		if (fscanf(f, "%d", dst) != 1) {
			fclose(f);
			return NULL;
		}
	}
	fgetc(f);
	if (*w <= 0 || *h <= 0 || max != 255) {
		fclose(f);
		return NULL;
	}
	p = malloc((size_t)*w * *h * 3);
	if (!p || fread(p, 3, (size_t)*w * *h, f) != (size_t)*w * *h) {
		free(p);
		fclose(f);
		return NULL;
	}
	fclose(f);
	return p;
}

int main(int argc, char **argv)
{
	int wa, ha, wb, hb, tol = 0, list = 16, listed = 0, maxd = 0;
	long differ = 0, over = 0;
	unsigned char *a, *b, *d = NULL;
	if (argc < 3) {
		fprintf(stderr, "usage: ppmdiff A.ppm B.ppm [TOL [LIST [DIFF.ppm]]]\n");
		return 2;
	}
	if (argc > 3)
		tol = atoi(argv[3]);
	if (argc > 4)
		list = atoi(argv[4]);
	a = load(argv[1], &wa, &ha);
	b = load(argv[2], &wb, &hb);
	if (!a || !b) {
		printf("ppmdiff: cannot read %s\n", !a ? argv[1] : argv[2]);
		return 2;
	}
	if (wa != wb || ha != hb) {
		printf("ppmdiff: sizes %dx%d and %dx%d\n", wa, ha, wb, hb);
		return 2;
	}
	if (argc > 5)
		d = calloc((size_t)wa * ha, 3);
	for (int y = 0; y < ha; y++)
		for (int x = 0; x < wa; x++) {
			const unsigned char *pa = a + 3 * ((size_t)y * wa + x), *pb = b + 3 * ((size_t)y * wa + x);
			int m = 0;
			for (int c = 0; c < 3; c++) {
				int e = abs((int)pa[c] - (int)pb[c]);
				if (e > m)
					m = e;
			}
			if (m == 0)
				continue;
			differ++;
			if (m > maxd)
				maxd = m;
			if (m > tol) {
				over++;
				if (listed < list) {
					printf("(%d,%d) %02X%02X%02X %02X%02X%02X\n", x, y, pa[0], pa[1], pa[2], pb[0], pb[1], pb[2]);
					listed++;
				}
			}
			if (d) {
				unsigned char v = m > tol ? 255 : 96;
				d[3 * ((size_t)y * wa + x)] = d[3 * ((size_t)y * wa + x) + 1] = d[3 * ((size_t)y * wa + x) + 2] = v;
			}
		}
	printf("size %dx%d differ %ld over %d: %ld max %d\n", wa, ha, differ, tol, over, maxd);
	if (d) {
		FILE *f = fopen(argv[5], "wb");
		if (f) {
			fprintf(f, "P6\n%d %d\n255\n", wa, ha);
			fwrite(d, 3, (size_t)wa * ha, f);
			fclose(f);
		}
	}
	return over ? 1 : 0;
}
