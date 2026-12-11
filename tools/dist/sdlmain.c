/* SPDX-License-Identifier: GPL-3.0-or-later
   sdlmain.c: the entry of the dumb GUI where SDL 3 must own it (Android, iOS), for tools/dist/dist.sh. SDL_main.h
   makes this main SDL's: on iOS, SDL's own main starts UIKit and then calls it; on Android, SDLActivity calls it
   from Java [SDL3-MAIN]. dist.sh compiles tools/gui/dumb.c with -Dmain=xspe_dumb_main, so that dumb.c is not
   changed. On the other systems dist.sh does not use this file.

   The joint, named: tools/gui/ftext.c's list of font paths has none of Android's or iOS's, and an app starts with
   no arguments, so the dumb GUI would stop at its start ("no font"). Until ftext.c knows these systems, this entry
   gives --font with the first of the paths below that the app can read, when no --font is given. The paths are
   from memory *(unverified)*. */
#include <SDL3/SDL.h>
#include <SDL3/SDL_main.h>

#include <stdlib.h>
#include <string.h>
#include <unistd.h>

int xspe_dumb_main(int argc, char **argv);

static const char *const fonts[] = {
#if defined(SDL_PLATFORM_ANDROID)
	"/system/fonts/Roboto-Regular.ttf",
	"/system/fonts/NotoSans-Regular.ttf",
	"/system/fonts/DroidSans.ttf",
#elif defined(SDL_PLATFORM_IOS)
	"/System/Library/Fonts/Core/Helvetica.ttc",
	"/System/Library/Fonts/CoreUI/SFUI.ttf",
	"/System/Library/Fonts/Cache/Helvetica.ttc",
#endif
	NULL,
};

int main(int argc, char *argv[])
{
	for (int i = 1; i < argc; i++)
		if (!strcmp(argv[i], "--font"))
			return xspe_dumb_main(argc, argv);
	const char *font = NULL;
	for (int i = 0; fonts[i] && !font; i++)
		if (!access(fonts[i], R_OK))
			font = fonts[i];
	if (!font || argc < 1)
		return xspe_dumb_main(argc, argv); /* dumb.c names the paths it tried and stops */
	char **v = malloc(((size_t)argc + 3) * sizeof *v);
	if (!v)
		return 1;
	v[0] = argv[0];
	v[1] = "--font";
	v[2] = (char *)font;
	for (int i = 1; i < argc; i++)
		v[i + 2] = argv[i];
	v[argc + 2] = NULL;
	return xspe_dumb_main(argc + 2, v);
}
