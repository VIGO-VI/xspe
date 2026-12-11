/* SPDX-License-Identifier: GPL-3.0-or-later
   front.h: what the two front ends share (README.md): the window of gui.c (Xlib or VGA, Motif's look) and the
   dumb GUI of dumb.c (SDL 3, for people who know little about computers). The program's own path, the source
   tree and the build folder, the kits already built, the children (a build is the program itself with --build),
   and the build without a window. Neither front end has its own copy of these. */
#ifndef GUI_FRONT_H
#define GUI_FRONT_H

#include "port.h"
#include "proc.h"
#include "mach.h"
#include "mopts.h"

#include <limits.h>
#include <stddef.h>
#include <stdio.h>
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

/* ---- the shell: what the SDL front ends (dumb.c, xmb.c) do, apart from how they look ----

   The consoles and the kits, the games library, the configuration file, the children (the build, a game, the
   options child) and their output, the options of a console from its description, and a file that a mode
   needs. A front end draws this state and calls these functions; it never has its own copy of them. */

/* the kinds of game file, for its icon */
enum { IC_DISC, IC_PACKAGE, IC_CART, IC_PROGRAM, IC_NKINDS };

typedef struct {
	const char *ext;  /* lower case, without the dot */
	int kind;
	const char *hint; /* the consoles that usually read it, most likely first, in src/sys's names */
} GameExt;

/* the extension of NAME (the part after its last dot, any case) as a game's, or NULL when it is not one */
const GameExt *game_ext(const char *name);
/* 1 when MACHINE (src/sys's name) is in a hint: a console whose games the library lists */
int game_console(const char *machine);

/* the build's phases and its end */
enum { B_NONE, B_CONFIG, B_STEPS, B_DONE, B_FAILED, B_STOPPED };
/* the kinds of a log line, for its colour */
enum { L_TEXT, L_CMD, L_STATUS, L_ERROR, L_WARN, L_GOOD };
/* the children */
enum { CH_BUILD, CH_GAME, CH_OPTS };
/* what the shell asks the front end to show: a message (msg), or the question for a needed file (need) */
enum { FE_ASK_NONE, FE_ASK_MSG, FE_ASK_NEED };
/* the kinds of a short message (say): any, or the end of a build */
enum { FE_SAY, FE_SAY_BUILD };
/* what a file dialog's answer did (fe_picked) */
enum { FE_PICK_NONE, FE_PICK_SETTING, FE_PICK_GAMES, FE_PICK_ERROR, FE_PICK_STARTED };

enum { FE_MAXLOG = 20000 };

typedef struct {
	char *s;
	unsigned char kind;
} LogLine;

typedef struct {
	char *path, *name;
	const GameExt *ext;
} Game;

/* a child's output, a line at a time */
typedef struct {
	Proc pid;
	int fd;
	char part[4096];
	int npart;
} Child;


typedef struct Fe {
	/* the front end: its name (the configuration's file, the options child's folder), and its short messages */
	const char *prog, *conf_file; /* conf_file: --conf FILE, else NULL: $XDG_CONFIG_HOME/xspe/<prog>.cfg */
	void (*say)(void *ui, const char *s, int kind);
	void *ui;
	int ask; /* FE_ASK_*: the front end shows it, then sets it to FE_ASK_NONE */

	char self[PATH_MAX], src[PATH_MAX];
	MachInfo *machs;
	int nmach, cur, modei, vkdev, jobs;
	char **kits;
	char (*kitmach)[48];
	int nkits;
	char kitname[256], kitfor[48]; /* the kit's file name for the console and mode kitfor ("ps3 hle") */

	Child b; /* the build */
	int phase, step, total, bmach;
	char bmode[4], bout[PATH_MAX], lastline[512];
	FILE *logf;

	Child r; /* the game that runs */
	char rgame[256], rcons[128];

	LogLine *log;
	int nlog, logtop, follow;

	char games[PATH_MAX];
	Game *gv;
	int ng, gsel, saveconf;
	char msg[1024];

	/* the configuration: NAME=VALUE lines: games, gpu.<machine>, opt.<machine>.<mode>.<option> */
	char **ckey, **cval;
	int nconf;
	char pick_key[256]; /* the setting that a file dialog chooses, or "" for the games folder */

	/* the GPU back ends that this console can build: `--options M MODE --format panel` (build.c) in a child */
	Child o;
	char optkey[48], oerr[512], gpudef[24], gpuv[32][24];
	int ostate, ngpu, gpuok[32]; /* ostate: 0 none, 1 reading, 2 read, 3 an error (oerr) */

	/* the console's own options, from its description (mopts.h) with the build's switches: a made kit's, else
	   the options child's @features */
	char **ofeat; /* the @features of optkey's configuration */
	MOpts mo;
	char mokey[PATH_MAX + 64], moerr[512];
	int mostate; /* 0: the switches are not known yet, 1: read, 2: an error (moerr) */

	/* a game waits for a file that its kit's mode needs (FE_ASK_NEED) */
	MOpt need;
	int need_game, need_go;
	char need_kit[PATH_MAX], need_cons[128], need_key[256];
} Fe;

/* the shell of PROG on the tree SRC (absolute), with this program SELF: the consoles, the kits, the configuration
   (read when READCONF; written on each change when SAVECONF) and the games of GAMES (NULL: the configuration's) */
void fe_init(Fe *a, const char *prog, const char *self, const char *src, const char *conf_file, int readconf,
	     int saveconf, const char *games);
/* the console of that name, in MODE when it has it (NULL: its default) -> 1, or 0 when there is none */
int fe_choose_name(Fe *a, const char *machine, const char *mode);
/* the log in a file, read as a build's output (--log): its progress too -> 0, or -1 */
int fe_load_log(Fe *a, const char *path);
/* the output that the children have now -> 1 when there was some */
int fe_read_children(Fe *a);
/* the children stopped, at the end of the program */
void fe_quit(Fe *a);
/* a file dialog's answer for pick_key: ST 1 a path, 2 cancelled, 3 an error (PATH its words) -> FE_PICK_* */
int fe_picked(Fe *a, int st, const char *path);

/* the words */
void fe_title(const MachInfo *m, char *out, size_t size);
const char *fe_mode_title(const char *m);
const char *fe_mode_words(const char *m);
const char *fe_gpu_words(const char *v);

void fe_log_add(Fe *a, const char *s);
void fe_log_clear(Fe *a);
void fe_find_kits(Fe *a);
const char *fe_kit_for(const Fe *a, const char *machine, const char *mode);
int fe_count_ready(const Fe *a);
const char *fe_cur_mode(const Fe *a);
int fe_default_mode(const MachInfo *m);
void fe_choose(Fe *a, int i);
void fe_find_games(Fe *a);
const char *fe_conf_get(const Fe *a, const char *key);
void fe_conf_put(Fe *a, const char *key, const char *value);
void fe_build_start(Fe *a);
void fe_build_stop(Fe *a);
void fe_game_start(Fe *a, int g, const char *kit, const char *console);
void fe_child_stop(Child *c);
void fe_opts_request(Fe *a);
void fe_mo_refresh(Fe *a, const MachInfo *m, const char *mode, const char *kit);
int fe_play_choices(const Fe *a, const Game *g, int *out, int max, int *hinted_n);
int fe_listed(const Fe *a, int i, int all);
const char *fe_kit_name(Fe *a, const MachInfo *m, const char *mode);
const char *fe_phase_words(const Fe *a, char *buf, size_t size);
int fe_opts_shown(const Fe *a, const char *mode, int *needed);

#endif
