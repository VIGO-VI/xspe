/* SPDX-License-Identifier: GPL-3.0-or-later
   front.h: what the two front ends share (README.md): the window of gui.c (Xlib or VGA, Motif's look) and the
   dumb GUI of dumb.c (SDL 3, for people who know little about computers). The program's own path, the source
   tree and the build folder, the kits already built, the children (a build is the program itself with --build),
   and the build without a window. Neither front end has its own copy of these. */
#ifndef GUI_FRONT_H
#define GUI_FRONT_H

#include "proc.h"
#include <stddef.h>
#include <sys/types.h>

/* the three modes, in the order of the radio buttons */
extern const char *const mode_name[3];

/* this program's absolute path, the build's CMAKE_COMMAND */
void self_path(const char *argv0, char *out, size_t size);
/* 1 when DIR has CMakeLists.txt and src/sys */
int is_tree(const char *dir);
/* the source tree when none is given: the working folder or one above it, else the tree the GUI was built in */
void default_src(char *out, size_t size);
/* SRC/build-kit/MACHINE.MODE */
void default_out(const char *src, const char *machine, const char *mode, char *out, size_t size);
int ncpu(void);

/* 1 when DIR/NAME is a kit (kit or kit.*, executable, not a .c or .h), its path into PATH */
int is_kit(const char *dir, const char *name, char *path, size_t size);
/* "machine mode" of a kit: from kit.<console>.<model>.<mode>, else from the XSPE_MACHINE and XSPE_MODE of the
   CMakeCache.txt beside it (a CMake build's kit is named kit) */
void kit_machine(const char *path, char *out, size_t size);
/* the kits already built: kit.* in SRC/build-kit/<console>.<mode>, kit and kit.* in CMake's SRC/build*. Their
   count, and their paths sorted into *PATHS (each malloc'd, and the array; NULL when none) */
int kit_list(const char *src, char ***paths);

/* a child in its own process group, its stdout and stderr into the pipe it returns (-1: none started, the reason
   in ERR) */
int spawn_piped(char *const argv[], Proc *pidp, char *err, size_t errsize);
/* the status of the child that spawn_piped started, once its output has ended: its exit code, or 128 + the
   signal that ended it (PROC_STOPPED: child_kill's), or -1 (proc.h) */
void child_wait(Proc pid, int *st);
/* the child's process group (Windows: its job) ended (Stop, Quit) */
void child_kill(Proc pid);

/* --build or --options without a window: configure and build MACHINE in MODE (NULL: its first) from SRC into
   OUT (NULL: default_out), or print the options in OPTFMT (NULL: build). VKSET: 1 when --vk-limits was given.
   DEFS: the -D NAME=VALUE, NULL-terminated. The exit status */
/* --machine-options MACHINE FEATURES: the console's own options as the GUI reads them from its description
   (mopts.h), for the switches FEATURES (a build.lisp's :features, with or without colons, apart by spaces or
   commas): one line each, NAME KIND META NEEDS -> the exit status */
int front_machine_options(const char *src, const char *machine, const char *features);
int front_build(const char *self, const char *src, const char *machine, const char *mode, const char *out,
		int jobs, const char *vk, int vkset, int cfg, const char **defs, const char *optfmt);

#endif
