/* SPDX-License-Identifier: GPL-3.0-or-later
   win/sys/utsname.h: uname() on Windows (winport.c): sysname "Windows", the machine from the native system's
   processor (x86_64, i686, aarch64) */
#ifndef GUI_WIN_UTSNAME_H
#define GUI_WIN_UTSNAME_H

struct utsname {
	char sysname[64], nodename[256], release[64], version[64], machine[64];
};
int uname(struct utsname *u);

#endif
