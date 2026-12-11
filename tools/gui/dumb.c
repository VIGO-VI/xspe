/* SPDX-License-Identifier: GPL-3.0-or-later
   dumb.c: the dumb GUI (README.md, "The dumb GUI"): xspe's kit builder for people who know little about computers.
   It does what gui.c's window does: choose a console and a mode, build the kit, show the log; and it keeps a
   library of games. The words are plain, the basic choices come first, and the details are behind one "More".
   SDL 3 gives the window and the input; the pictures are drawn in software (metro.c, ftext.c, icons.c) into
   32-bit pixels, which go to SDL's window surface. The look is flat: large tiles, large letters, a small palette,
   short fades. The logic is gui.c's: mach.c reads the consoles, front.c finds the kits and runs the children,
   and the build is this program again with --build (build.c), so this program is also the build's `cmake -P`
   and `cmake -E` (cmk.c). */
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

#include <ctype.h>
#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <math.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <strings.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include <unistd.h>

#include <SDL3/SDL.h>

/* ---- the state ---- */

enum { SC_HOME, SC_CONSOLES, SC_CONSOLE, SC_BUILD, SC_GAMES, SC_LOG, NSCREENS };
enum { DL_NONE, DL_PLAY, DL_QUIT, DL_MSG, DL_NEED };
/* the build's phases and its end */
enum { B_NONE, B_CONFIG, B_STEPS, B_DONE, B_FAILED, B_STOPPED };
/* the kinds of a log line, for its colour */
enum { L_TEXT, L_CMD, L_STATUS, L_ERROR, L_WARN, L_GOOD };

/* what can be pressed: a kind and an index make an id */
enum {
	I_BACK = 1, I_GAMES, I_CONSOLES, I_LOG, I_PROGRESS, I_STOPGAME, I_TILE, I_MORE, I_MODE, I_MAKE, I_TOGAMES,
	I_VK, I_JOBSDN, I_JOBSUP, I_STOP, I_RETRY, I_GAME, I_CHOOSE, I_KIT, I_CANCEL, I_OK, I_QUIT, I_CLEAR, I_GPU,
	I_KOPT
};
#define ID(k, i) ((k) << 16 | ((i) & 0xffff))

enum { MAXHOT = 1024, MAXHOV = 64, MAXLOG = 20000, MAXCLICK = 16 };

typedef struct {
	int id;
	Rect r;
} Hot;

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

typedef struct {
	SDL_Window *win;
	Canvas cv;
	uint32_t *own;  /* the canvas's pixels when the window surface is not 32-bit XRGB */
	uint32_t *prev; /* the last screen, which fades out */
	double scale;
	int quit, redraw;
	Rect pg;           /* the page: the safe area less the margins */
	int narrow;        /* a page under 640 points wide: a phone held upright */
	int y0, content_h; /* the page's top as it is scrolled, and how high its content is */
	Rect logr;         /* the log's place in the last picture: the wheel and a drag over it move its lines */
	int logwheel, loglh;
	int held, dragging, drag_y0, drag_s0, drag_log, drag_top0; /* a drag that scrolls: a finger, or a mouse */

	/* the controls of the last picture, the pointer and the keys */
	Hot hot[MAXHOT];
	int nhot, modal; /* modal: the first control that a press can reach (a dialog's) */
	int mx, my, down_id, click_id, hover_id, focus_id, back, wheel;
	struct {
		int id;
		double v;
	} hov[MAXHOV];
	int nhov;
	int press_id;
	double press_t;

	int scr, next;
	double trans_t; /* when the screen changed; < 0: no fade */
	int dlg, dlg_open;
	double dlg_v, last_t;
	int scroll[NSCREENS], more[NSCREENS];
	char toast[256];
	double toast_t;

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

	int nclick, click_xy[2 * MAXCLICK]; /* --shot: presses to make, in turn */

	/* the configuration: the NAME=VALUE lines of dumb.cfg: games, gpu.<machine>, opt.<machine>.<mode>.<option> */
	char **ckey, **cval;
	int nconf;
	char pick_key[256]; /* the setting that a file dialog chooses, or "" for the games folder */

	/* the GPU back ends that this console can build: `--options M MODE --format panel` (build.c) in a child */
	Child o;
	char optkey[48], oerr[512], gpudef[24], gpuv[32][24];
	int ostate, ngpu, gpuok[32]; /* ostate: 0 none, 1 reading, 2 read, 3 an error (oerr) */

	/* the console's own options, from its description (mopts.h) with the build's switches: a made kit's, else
	   the options child's @features */
	char **ofeat;	/* the @features of optkey's configuration */
	MOpts mo;
	char mokey[PATH_MAX + 64], moerr[512];
	int mostate; /* 0: the switches are not known yet, 1: read, 2: an error (moerr) */

	/* a game waits for a file that its kit's mode needs (DL_NEED) */
	MOpt need;
	int need_game, need_go;
	char need_kit[PATH_MAX], need_cons[128], need_key[256];
} App;

static double now(void) { return (double)SDL_GetTicks() / 1000.0; }
static int S(const App *a, double v) { return (int)(v * a->scale + 0.5); }
static int inside(Rect r, int x, int y) { return x >= r.x && y >= r.y && x < r.x + r.w && y < r.y + r.h; }

/* ---- the words ---- */

/* the console's name for people: README.md's first heading without "the ", else its folder's name */
static void nice_title(const MachInfo *m, char *out, size_t size)
{
	const char *t = m->title;
	if (!t[0] || !strncmp(t, "src/sys/", 8)) {
		size_t i = 0;
		for (; m->name[i] && i + 1 < size; i++)
			out[i] = (char)toupper((unsigned char)m->name[i]);
		out[i] = 0;
		return;
	}
	if (!strncmp(t, "the ", 4) || !strncmp(t, "The ", 4))
		t += 4;
	snprintf(out, size, "%s", t);
	out[0] = (char)toupper((unsigned char)out[0]);
	/* a heading that names its own folder, or says that it is a skeleton: "Not finished" says that */
	static const char *const tails[] = {" (src/sys/", " (a skeleton)", " (skeleton)"};
	for (size_t i = 0; i < sizeof tails / sizeof *tails; i++) {
		char *p = strstr(out, tails[i]);
		if (p)
			*p = 0;
	}
}

/* a mode in plain words: its name and what it is for (CLAUDE.md, "Know what each mode is for") */
static const char *mode_title(const char *m)
{
	return !strcmp(m, "hle") ? "Games" : !strcmp(m, "mle") ? "Homebrew" : "Whole console";
}

static const char *mode_words(const char *m)
{
	return !strcmp(m, "hle")	? "The usual choice. The fastest way to play the console's own games."
	       : !strcmp(m, "mle") ? "For homebrew: programs that fans made for the console. xspe answers the "
				     "console's system."
				   : "The whole console, with its own system software. The slowest. It needs its "
				     "system files.";
}

/* a GPU back end (XSPE_GPU, src/files.cmake's doc) in plain words */
static const char *gpu_words(const char *v)
{
	static const char *const w[][2] = {
		{"vk", "Vulkan"},
		{"mtl", "Metal (Apple)"},
		{"dx12", "Direct3D 12 (Windows)"},
		{"vk-cuda", "Vulkan with CUDA (NVIDIA)"},
		{"cuda", "CUDA only (NVIDIA)"},
		{"vk-cuda-rop", "Vulkan, drawing in CUDA (NVIDIA)"},
		{"vk-rocm", "Vulkan with ROCm (AMD)"},
		{"rocm", "ROCm only (AMD)"},
		{"d3dkmt_nv", "NVIDIA on Windows, direct"},
		{"voodoo", "3dfx Voodoo card"},
		{"sgx", "PlayStation Vita's GPU"},
		{"pica", "Nintendo 3DS's GPU"},
		{"i915", "Intel GPU, direct"},
		{"amdgpu", "AMD GPU, direct"},
		{"sw", "No GPU: the processor draws"},
		{"adreno", "Adreno (Qualcomm), direct"},
	};
	for (size_t i = 0; i < sizeof w / sizeof *w; i++)
		if (!strcmp(w[i][0], v))
			return w[i][1];
	return v;
}

/* ---- the log ---- */

static int line_kind(const char *s)
{
	if (!strncmp(s, "$ ", 2))
		return L_CMD;
	if (!strncmp(s, "== made", 7))
		return L_GOOD;
	if (!strncmp(s, "== ", 3))
		return strstr(s, "failed") || strstr(s, "stopped") ? L_ERROR : L_STATUS;
	if (!strncmp(s, "-- ", 3))
		return L_STATUS;
	if (strstr(s, "error") || strstr(s, "Error") || strstr(s, "FAILED"))
		return L_ERROR;
	if (strstr(s, "warning"))
		return L_WARN;
	return L_TEXT;
}

static void log_add(App *a, const char *s)
{
	if (a->nlog == MAXLOG) {
		/* the oldest quarter goes: the file <build>/gui/log.txt keeps all of it */
		int drop = MAXLOG / 4;
		for (int i = 0; i < drop; i++)
			free(a->log[i].s);
		memmove(a->log, a->log + drop, (size_t)(MAXLOG - drop) * sizeof *a->log);
		a->nlog -= drop;
		a->logtop = a->logtop > drop ? a->logtop - drop : 0;
	}
	if (!a->log)
		a->log = xmalloc(MAXLOG * sizeof *a->log);
	a->log[a->nlog].s = xstrdup(s);
	a->log[a->nlog].kind = (unsigned char)line_kind(s);
	a->nlog++;
	if (a->logf) {
		fputs(s, a->logf);
		fputc('\n', a->logf);
	}
}

static void log_clear(App *a)
{
	for (int i = 0; i < a->nlog; i++)
		free(a->log[i].s);
	a->nlog = a->logtop = 0;
	a->follow = 1;
}

/* the build's progress from its lines: "-- " while it configures, "[n/total]" for each step */
static void build_line(App *a, const char *s)
{
	int n, t;
	if (s[0] == '[' && sscanf(s, "[%d/%d]", &n, &t) == 2) {
		a->phase = B_STEPS, a->step = n, a->total = t;
	}
	if (s[0])
		snprintf(a->lastline, sizeof a->lastline, "%s", s);
	log_add(a, s);
}

/* the children: KIND 0 the build, 1 a game, 2 the options of the CMake files, 3 a kit's --help */
enum { CH_BUILD, CH_GAME, CH_OPTS };
static void child_line(App *a, int kind, const char *s);

/* the bytes of a child as lines; 0 at the end of its output */
static int child_read(App *a, Child *c, int kind)
{
	char buf[8192];
	ssize_t n = read(c->fd, buf, sizeof buf);
	if (n < 0 && errno == EINTR)
		return 1;
	if (n > 0) {
		for (ssize_t i = 0; i < n; i++) {
			if (buf[i] == '\n' || c->npart == (int)sizeof c->part - 1) {
				c->part[c->npart] = 0;
				child_line(a, kind, c->part);
				c->npart = 0;
				if (buf[i] == '\n')
					continue;
			}
			if (buf[i] != '\r')
				c->part[c->npart++] = buf[i];
		}
		return 1;
	}
	if (c->npart) {
		c->part[c->npart] = 0;
		child_line(a, kind, c->part);
		c->npart = 0;
	}
	close(c->fd);
	c->fd = -1;
	return 0;
}

/* ---- the tree: the consoles and the kits ---- */

static void find_kits(App *a)
{
	for (int i = 0; i < a->nkits; i++)
		free(a->kits[i]);
	free(a->kits);
	a->nkits = kit_list(a->src, &a->kits);
	a->kitmach = xrealloc(a->kitmach, (size_t)(a->nkits + 1) * sizeof *a->kitmach);
	for (int i = 0; i < a->nkits; i++)
		kit_machine(a->kits[i], a->kitmach[i], sizeof a->kitmach[i]);
}

/* the kit of MACHINE, in MODE when one is built for it (MODE NULL: any mode), or NULL */
static const char *kit_for(const App *a, const char *machine, const char *mode)
{
	const char *any = NULL;
	for (int i = 0; i < a->nkits; i++) {
		char m[32] = "", md[8] = "";
		sscanf(a->kitmach[i], "%31s %7s", m, md);
		if (strcmp(m, machine))
			continue;
		if (mode && !strcmp(md, mode))
			return a->kits[i];
		if (!any)
			any = a->kits[i];
	}
	return mode ? NULL : any;
}

static int count_ready(const App *a)
{
	int n = 0;
	for (int i = 0; i < a->nmach; i++)
		n += !a->machs[i].refused[0] && kit_for(a, a->machs[i].name, NULL) != NULL;
	return n;
}

static const char *cur_mode(const App *a)
{
	if (a->cur < 0)
		return "hle";
	const MachInfo *m = &a->machs[a->cur];
	return m->nmodes ? m->modes[a->modei < m->nmodes ? a->modei : 0] : "hle";
}

/* the mode a console starts in: HLE where the machine has it, else its first (XSPE_MACHINE_MODES) */
static int default_mode(const MachInfo *m)
{
	for (int k = 0; k < m->nmodes; k++)
		if (!strcmp(m->modes[k], "hle"))
			return k;
	return 0;
}

static void choose(App *a, int i)
{
	if (i != a->cur)
		a->modei = default_mode(&a->machs[i]);
	a->cur = i;
	a->kitname[0] = 0;
}

/* ---- the games: the files of a folder whose extension is a game's, never opened ---- */

static int cmp_game(const void *x, const void *y)
{
	const Game *g = x, *h = y;
	return strcasecmp(g->name, h->name);
}

static void games_in(App *a, const char *dir, int depth)
{
	DIR *d = opendir(dir);
	struct dirent *e;
	while (d && (e = readdir(d)) != NULL && a->ng < 4000) {
		if (e->d_name[0] == '.')
			continue;
		char p[PATH_MAX];
		snprintf(p, sizeof p, "%s/%s", dir, e->d_name);
		struct stat st;
		if (stat(p, &st))
			continue;
		if (S_ISDIR(st.st_mode)) {
			if (depth < 2)
				games_in(a, p, depth + 1);
			continue;
		}
		const GameExt *x = game_ext(e->d_name);
		if (!x)
			continue;
		size_t n = strlen(e->d_name) - strlen(x->ext) - 1;
		if (!strcmp(x->ext, "bin")) {
			/* a track of a disc whose .cue is beside it: the .cue is the game */
			char cue[PATH_MAX];
			snprintf(cue, sizeof cue, "%s/%.*s.cue", dir, (int)n, e->d_name);
			if (!access(cue, F_OK))
				continue;
		}
		a->gv = xrealloc(a->gv, (size_t)(a->ng + 1) * sizeof *a->gv);
		Game *g = &a->gv[a->ng++];
		g->path = xstrdup(p);
		g->name = xmalloc(n + 1);
		memcpy(g->name, e->d_name, n);
		g->name[n] = 0;
		for (char *c = g->name; *c; c++)
			if (*c == '_')
				*c = ' ';
		g->ext = x;
	}
	if (d)
		closedir(d);
}

static void find_games(App *a)
{
	for (int i = 0; i < a->ng; i++)
		free(a->gv[i].path), free(a->gv[i].name);
	a->ng = 0;
	if (a->games[0])
		games_in(a, a->games, 0);
	if (a->ng > 1)
		qsort(a->gv, (size_t)a->ng, sizeof *a->gv, cmp_game);
}

/* the games folder is kept in $XDG_CONFIG_HOME/xspe/dumb.cfg (else ~/.config/xspe/dumb.cfg) as "games=PATH" */
static const char *conf_file; /* --conf FILE: the configuration read (and with --shot, never written) */

static int conf_path(char *out, size_t size, int dirs)
{
	if (conf_file) {
		snprintf(out, size, "%s", conf_file);
		return 1;
	}
	const char *x = getenv("XDG_CONFIG_HOME"), *h = getenv("HOME");
	char d[PATH_MAX];
	if (x && x[0])
		snprintf(d, sizeof d, "%s", x);
	else if (h && h[0])
		snprintf(d, sizeof d, "%s/.config", h);
	else
		return 0;
	if (dirs)
		mkdir(d, 0777);
	size_t n = strlen(d);
	snprintf(d + n, sizeof d - n, "/xspe");
	if (dirs)
		mkdir(d, 0777);
	snprintf(out, size, "%s/dumb.cfg", d);
	return 1;
}

static const char *conf_get(const App *a, const char *key)
{
	for (int i = 0; i < a->nconf; i++)
		if (!strcmp(a->ckey[i], key))
			return a->cval[i];
	return NULL;
}

static void conf_save(App *a)
{
	char p[PATH_MAX + 16];
	if (!a->saveconf || !conf_path(p, sizeof p, 1))
		return;
	FILE *f = fopen(p, "w");
	for (int i = 0; f && i < a->nconf; i++)
		fprintf(f, "%s=%s\n", a->ckey[i], a->cval[i]);
	if (f)
		fclose(f);
}

/* KEY set to VALUE (NULL or "": taken out), and the file written again */
static void conf_put(App *a, const char *key, const char *value)
{
	int i = 0;
	while (i < a->nconf && strcmp(a->ckey[i], key))
		i++;
	if (!value || !value[0]) {
		if (i < a->nconf) {
			free(a->ckey[i]), free(a->cval[i]);
			a->ckey[i] = a->ckey[a->nconf - 1], a->cval[i] = a->cval[a->nconf - 1];
			a->nconf--;
		}
	} else if (i < a->nconf) {
		free(a->cval[i]);
		a->cval[i] = xstrdup(value);
	} else {
		a->ckey = xrealloc(a->ckey, (size_t)(a->nconf + 1) * sizeof *a->ckey);
		a->cval = xrealloc(a->cval, (size_t)(a->nconf + 1) * sizeof *a->cval);
		a->ckey[a->nconf] = xstrdup(key), a->cval[a->nconf++] = xstrdup(value);
	}
	conf_save(a);
}

static void conf_load(App *a)
{
	char p[PATH_MAX + 16], l[PATH_MAX + 300];
	FILE *f = conf_path(p, sizeof p, 0) ? fopen(p, "r") : NULL;
	int save = a->saveconf;
	a->saveconf = 0;
	while (f && fgets(l, sizeof l, f)) {
		l[strcspn(l, "\n")] = 0;
		char *eq = strchr(l, '=');
		if (!eq)
			continue;
		*eq = 0;
		conf_put(a, l, eq + 1);
	}
	if (f)
		fclose(f);
	a->saveconf = save;
	const char *g = conf_get(a, "games");
	if (g)
		snprintf(a->games, sizeof a->games, "%s", g);
}

/* the folder dialog answers on its own thread, maybe: the path waits here for the loop */
static SDL_Mutex *pick_lock;
static char pick_path[PATH_MAX];
static int pick_state; /* 1: a path, 2: cancelled, 3: an error */
static Uint32 pick_event;

static void SDLCALL picked(void *user, const char *const *files, int filter)
{
	(void)user, (void)filter;
	SDL_LockMutex(pick_lock);
	if (!files) {
		pick_state = 3;
		snprintf(pick_path, sizeof pick_path, "%s", SDL_GetError());
	} else if (!files[0]) {
		pick_state = 2;
	} else {
		pick_state = 1;
		snprintf(pick_path, sizeof pick_path, "%s", files[0]);
#ifdef _WIN32
		for (char *c = pick_path; *c; c++) /* the tree's paths have / between their names (win/winport.c) */
			if (*c == '\\')
				*c = '/';
#endif
	}
	SDL_UnlockMutex(pick_lock);
	SDL_Event e;
	SDL_zero(e);
	e.type = pick_event;
	SDL_PushEvent(&e);
}

static void game_start(App *a, int g, const char *kit, const char *console);

static void pick_take(App *a)
{
	SDL_LockMutex(pick_lock);
	int st = pick_state;
	pick_state = 0;
	if (st == 1 && a->pick_key[0]) {
		conf_put(a, a->pick_key, pick_path);
		if (a->need_go) {
			a->need_go = 0;
			SDL_UnlockMutex(pick_lock);
			game_start(a, a->need_game, a->need_kit, a->need_cons);
			a->redraw = 1;
			return;
		}
	} else if (st == 1) {
		snprintf(a->games, sizeof a->games, "%s", pick_path);
		conf_put(a, "games", a->games);
		find_games(a);
		a->scroll[SC_GAMES] = 0;
	} else if (st == 3) {
		snprintf(a->msg, sizeof a->msg,
			 a->pick_key[0] ? "The window to choose a file did not open (%s)."
					: "The window to choose a folder did not open (%s). Start the program with --games "
					  "FOLDER instead.",
			 pick_path);
		a->dlg = DL_MSG, a->dlg_open = 1;
	}
	if (st != 1)
		a->need_go = 0;
	SDL_UnlockMutex(pick_lock);
	a->redraw = 1;
}

/* ---- the children: the build, and a game in a kit ---- */

static void say(App *a, const char *s)
{
	snprintf(a->toast, sizeof a->toast, "%s", s);
	a->toast_t = now();
}

static void build_start(App *a)
{
	if (a->b.pid || a->cur < 0 || a->machs[a->cur].refused[0])
		return;
	MachInfo *m = &a->machs[a->cur];
	snprintf(a->bmode, sizeof a->bmode, "%s", cur_mode(a));
	default_out(a->src, m->name, a->bmode, a->bout, sizeof a->bout);
	char jobs[16], gdir[PATH_MAX + 8], logp[PATH_MAX + 16];
	snprintf(jobs, sizeof jobs, "%d", a->jobs);
	char bk[PATH_MAX + 16];
	snprintf(bk, sizeof bk, "%s/build-kit", a->src);
	mkdir(bk, 0777);
	mkdir(a->bout, 0777);
	snprintf(gdir, sizeof gdir, "%s/gui", a->bout);
	mkdir(gdir, 0777);
	snprintf(logp, sizeof logp, "%s/gui/log.txt", a->bout);
	if (a->logf)
		fclose(a->logf);
	a->logf = fopen(logp, "w");
	char key[64], gpu[48];
	snprintf(key, sizeof key, "gpu.%s", m->name);
	const char *g = conf_get(a, key);
	snprintf(gpu, sizeof gpu, "XSPE_GPU=%s", g ? g : "");
	/* the GPU back end: the CMake files' default unless More chose another (-D, as cmake -D) */
	char *argv[] = {a->self, "--build", m->name, a->bmode, "--src", a->src, "--out", a->bout, "--jobs", jobs,
			"--vk-limits", a->vkdev ? "device" : "spec", g ? "-D" : NULL, gpu, NULL};
	char cmd[PATH_MAX * 4];
	size_t k = 0;
	for (int i = 0; argv[i]; i++)
		k += (size_t)snprintf(cmd + k, k < sizeof cmd ? sizeof cmd - k : 0, "%s%s", i ? " " : "$ ", argv[i]);
	log_add(a, "");
	log_add(a, cmd);
	char err[256] = "";
	a->b.fd = spawn_piped(argv, &a->b.pid, err, sizeof err);
	a->b.npart = 0;
	a->bmach = a->cur;
	a->step = a->total = 0;
	a->lastline[0] = 0;
	a->follow = 1;
	if (a->b.fd < 0) {
		a->b.pid = 0;
		a->phase = B_FAILED;
		snprintf(a->lastline, sizeof a->lastline, "%s", err);
		log_add(a, err);
		return;
	}
	a->phase = B_CONFIG;
}

static void build_end(App *a)
{
	int st = 0;
	child_wait(a->b.pid, &st);
	a->b.pid = 0;
	if (a->phase != B_STOPPED)
		a->phase = st == 0 ? B_DONE : B_FAILED;
	if (a->logf) {
		fclose(a->logf);
		a->logf = NULL;
	}
	find_kits(a);
	char t[128], s[256];
	nice_title(&a->machs[a->bmach], t, sizeof t);
	snprintf(s, sizeof s, a->phase == B_DONE ? "%s is ready." : a->phase == B_STOPPED ? "Making %s was stopped."
										   : "Making %s did not work.",
		 t);
	if (a->scr != SC_BUILD)
		say(a, s);
}

static void build_stop(App *a)
{
	if (a->b.pid) {
		child_kill(a->b.pid);
		a->phase = B_STOPPED;
		log_add(a, "== stopped by the Stop button");
	}
}

static int mo_read(App *a, const char *machine, const char *kit, char *const *feat, MOpts *out, char *err,
		   size_t errsz);

/* the first option that KIT's mode needs (its :needs) and that has no value -> 1 with it in A->need */
static int kit_needs(App *a, const char *kit)
{
	char km[48], mach[32] = "", mode[8] = "";
	kit_machine(kit, km, sizeof km);
	sscanf(km, "%31s %7s", mach, mode);
	int bit = mopts_mode_bit(mode);
	if (!bit)
		return 0; /* hle needs no file of the system */
	MOpts mo = {0};
	char err[512];
	if (mo_read(a, mach, kit, NULL, &mo, err, sizeof err) <= 0)
		return 0; /* the kit says it, if it needs one */
	int found = 0;
	for (int i = 0; i < mo.n && !found; i++) {
		snprintf(a->need_key, sizeof a->need_key, "opt.%s.%s.%s", mach, mode, mo.v[i].name);
		if ((mo.v[i].needs & bit) && mo.v[i].kind == MO_PATH && !conf_get(a, a->need_key)) {
			a->need = mo.v[i];
			found = 1;
		}
	}
	mopts_free(&mo);
	return found;
}

static void game_start(App *a, int g, const char *kit, const char *console)
{
	if (a->r.pid || g < 0 || g >= a->ng)
		return;
	if (kit_needs(a, kit)) {
		a->need_game = g;
		snprintf(a->need_kit, sizeof a->need_kit, "%s", kit);
		snprintf(a->need_cons, sizeof a->need_cons, "%s", console);
		a->dlg = DL_NEED, a->dlg_open = 1;
		return;
	}
	/* the kit's options from the configuration: opt.<machine>.<mode>.<option>, a flag's value "1" */
	char km[48], mach[32] = "", mode[8] = "", pre[64];
	kit_machine(kit, km, sizeof km);
	sscanf(km, "%31s %7s", mach, mode);
	snprintf(pre, sizeof pre, "opt.%s.%s.", mach, mode);
	char **argv = xmalloc((size_t)(2 * a->nconf + 3) * sizeof *argv);
	int na = 0;
	argv[na++] = (char *)kit;
	for (int i = 0; i < a->nconf; i++)
		if (!strncmp(a->ckey[i], pre, strlen(pre))) {
			argv[na++] = a->ckey[i] + strlen(pre);
			if (strcmp(a->cval[i], "1"))
				argv[na++] = a->cval[i];
		}
	argv[na++] = a->gv[g].path;
	argv[na] = NULL;
	char cmd[PATH_MAX * 3];
	size_t k = 0;
	for (int i = 0; argv[i]; i++)
		k += (size_t)snprintf(cmd + k, k < sizeof cmd ? sizeof cmd - k : 0, "%s%s", i ? " " : "$ ", argv[i]);
	log_add(a, "");
	log_add(a, cmd);
	char err[256] = "";
	a->r.fd = spawn_piped(argv, &a->r.pid, err, sizeof err);
	free(argv);
	a->r.npart = 0;
	snprintf(a->rgame, sizeof a->rgame, "%s", a->gv[g].name);
	snprintf(a->rcons, sizeof a->rcons, "%s", console);
	char s[512];
	if (a->r.fd < 0) {
		a->r.pid = 0;
		log_add(a, err);
		snprintf(s, sizeof s, "The game did not start. Messages has the reason.");
	} else {
		snprintf(s, sizeof s, "Starting %s on the %s.", a->rgame, a->rcons);
	}
	say(a, s);
}

static void game_end(App *a)
{
	int st = 0;
	child_wait(a->r.pid, &st);
	a->r.pid = 0;
	char s[512];
	if (st == 0)
		snprintf(s, sizeof s, "%s has stopped.", a->rgame);
	else if (st == PROC_STOPPED)
		snprintf(s, sizeof s, "%s was stopped.", a->rgame);
	else
		snprintf(s, sizeof s, "%s stopped with a problem. Messages has the details.", a->rgame);
	say(a, s);
}

/* a child that is not needed now: stopped, and waited for */
static void child_stop(Child *c)
{
	if (!c->pid)
		return;
	int st;
	child_kill(c->pid);
	if (c->fd >= 0)
		close(c->fd), c->fd = -1;
	child_wait(c->pid, &st);
	c->pid = 0;
}

/* the GPU back ends of the console and mode chosen: this program's `--options M MODE --format panel`, once for
   each console and mode (it configures the tree once for each back end: some seconds) */
static void opts_request(App *a)
{
	if (a->cur < 0 || a->machs[a->cur].refused[0])
		return;
	char key[48], gk[64], gd[48] = "";
	snprintf(gk, sizeof gk, "gpu.%s", a->machs[a->cur].name);
	const char *g = conf_get(a, gk);
	if (g)
		snprintf(gd, sizeof gd, "XSPE_GPU=%s", g);
	snprintf(key, sizeof key, "%s %s %s", a->machs[a->cur].name, cur_mode(a), g ? g : "");
	if (!strcmp(key, a->optkey))
		return;
	child_stop(&a->o);
	snprintf(a->optkey, sizeof a->optkey, "%s", key);
	a->ngpu = 0, a->gpudef[0] = 0, a->oerr[0] = 0;
	mopts_features_free(a->ofeat);
	a->ofeat = NULL;
	char out[PATH_MAX];
	snprintf(out, sizeof out, "%s/xspe-dumb-%ld-options", getenv("TMPDIR") ? getenv("TMPDIR") : "/tmp",
		 (long)getpid());
	/* the GPU chosen: the switches (@features) are those of the build that Make it starts */
	char *argv[] = {a->self, "--options", a->machs[a->cur].name, (char *)cur_mode(a), "--format", "panel",
			"--src", a->src, "--out", out, g ? "-D" : NULL, gd, NULL};
	a->o.fd = spawn_piped(argv, &a->o.pid, a->oerr, sizeof a->oerr);
	a->o.npart = 0;
	a->ostate = a->o.fd < 0 ? 3 : 1;
	if (a->o.fd < 0)
		a->o.pid = 0;
}

static void opts_line(App *a, const char *l)
{
	char f[4][2048] = {"", "", "", ""};
	int n = 0;
	for (const char *p = l; n < 4 && p;) {
		const char *t = strchr(p, '\t');
		snprintf(f[n++], sizeof f[0], "%.*s", t ? (int)(t - p) : (int)strlen(p), p);
		p = t ? t + 1 : NULL;
	}
	if (!strcmp(f[0], "@opt") && !strcmp(f[1], "XSPE_GPU")) {
		/* @opt NAME TYPE VALUE DEFAULT ...: the default is the 5th field */
		const char *t = l;
		for (int k = 0; k < 4 && t; k++)
			t = strchr(t, '\t'), t = t ? t + 1 : NULL;
		if (t)
			snprintf(a->gpudef, sizeof a->gpudef, "%.*s", (int)strcspn(t, "\t"), t);
	} else if (!strcmp(f[0], "@features")) {
		/* the switches of the configuration, as its build.lisp has them: ":hle :services ..." */
		int n = 0;
		mopts_features_free(a->ofeat);
		a->ofeat = xmalloc(sizeof *a->ofeat);
		for (char *t = strtok(f[1], " "); t; t = strtok(NULL, " ")) {
			a->ofeat = xrealloc(a->ofeat, (size_t)(n + 2) * sizeof *a->ofeat);
			a->ofeat[n++] = xstrdup(t[0] == ':' ? t + 1 : t);
		}
		a->ofeat[n] = NULL;
	} else if (!strcmp(f[0], "@gpu") && a->ngpu < 32) {
		snprintf(a->gpuv[a->ngpu], sizeof a->gpuv[0], "%s", f[1]);
		a->gpuok[a->ngpu++] = !f[2][0];
	} else if (!strcmp(f[0], "@end")) {
		a->ostate = 2;
	} else if (!strcmp(f[0], "@error")) {
		a->ostate = 3;
		snprintf(a->oerr, sizeof a->oerr, "%s", f[1]);
	}
}

/* the build folder of a kit: the folder of its file */
static void kit_dir(const char *kit, char *out, size_t size)
{
	snprintf(out, size, "%s", kit);
	char *sl = strrchr(out, '/');
	if (sl)
		*sl = 0;
}

/* the options of MACHINE (in MODE) from its description, with the switches of the kit KIT (its build's
   gen/build.lisp), else FEAT (the options child's) -> 1 read, 0 the switches are not known, -1 an error (ERR) */
static int mo_read(App *a, const char *machine, const char *kit, char *const *feat, MOpts *out, char *err,
		   size_t errsz)
{
	char **own = NULL;
	if (kit) {
		char d[PATH_MAX], bl[PATH_MAX + 32];
		kit_dir(kit, d, sizeof d);
		snprintf(bl, sizeof bl, "%s/gen/build.lisp", d);
		if (mopts_features(bl, &own) < 0) {
			mopts_features_free(own);
			own = NULL;
		}
	}
	if (!own && !feat)
		return 0;
	int r = mopts_read(a->src, machine, own ? own : feat, out, err, errsz);
	mopts_features_free(own);
	return r < 0 ? -1 : 1;
}

/* the options of the console on the screen, read again when its kit or its switches change */
static void mo_refresh(App *a, const MachInfo *m, const char *mode, const char *kit)
{
	char key[sizeof a->mokey], ok[64];
	snprintf(ok, sizeof ok, "%s %s ", m->name, mode);
	int have = a->ofeat && !strncmp(a->optkey, ok, strlen(ok));
	snprintf(key, sizeof key, "%s %s %s %s", m->name, mode, kit ? kit : "-", kit ? "" : have ? a->optkey : "?");
	if (!strcmp(key, a->mokey))
		return;
	snprintf(a->mokey, sizeof a->mokey, "%s", key);
	mopts_free(&a->mo);
	int r = mo_read(a, m->name, kit, have ? a->ofeat : NULL, &a->mo, a->moerr, sizeof a->moerr);
	a->mostate = r > 0 ? 1 : r < 0 ? 2 : 0;
	if (!r)
		a->mokey[0] = 0; /* asked again when the switches come */
}

static void child_line(App *a, int kind, const char *s)
{
	switch (kind) {
	case CH_BUILD:
		build_line(a, s);
		break;
	case CH_GAME:
		log_add(a, s);
		break;
	default:
		opts_line(a, s);
		break;
	}
}

/* ---- the controls: each picture records them, and the next press is tested against that record ---- */

static int hot_at(const App *a, int x, int y)
{
	for (int i = a->nhot - 1; i >= a->modal; i--)
		if (inside(a->hot[i].r, x, y))
			return a->hot[i].id;
	return 0;
}

/* the highlight of ID, 0 to 255: the pointer on it (with its fade) or the keyboard's focus */
static int hl(const App *a, int id)
{
	for (int i = 0; i < a->nhov; i++)
		if (a->hov[i].id == id)
			return (int)(a->hov[i].v * 255);
	return 0;
}

/* the press of ID, 0 to 255: held, then a short flash after it is let go */
static int pressed(const App *a, int id)
{
	if (id == a->down_id && id)
		return 255;
	if (id != a->press_id)
		return 0;
	double t = 1 - (now() - a->press_t) / 0.25;
	return t > 0 ? (int)(t * 255) : 0;
}

/* ID at R in this picture: 1 when it was pressed */
static int hot(App *a, int id, Rect r)
{
	if (a->nhot < MAXHOT)
		a->hot[a->nhot++] = (Hot){id, r};
	return a->click_id == id;
}

/* the fades of the highlights toward their targets: 1 while one moves */
static int hov_step(App *a, double dt)
{
	int moving = 0;
	int want[2] = {a->hover_id, a->focus_id};
	for (int k = 0; k < 2; k++) {
		if (!want[k])
			continue;
		int found = 0;
		for (int i = 0; i < a->nhov; i++)
			found |= a->hov[i].id == want[k];
		if (!found && a->nhov < MAXHOV)
			a->hov[a->nhov].id = want[k], a->hov[a->nhov++].v = 0;
	}
	for (int i = 0; i < a->nhov;) {
		double target = a->hov[i].id == a->hover_id || a->hov[i].id == a->focus_id ? 1 : 0;
		double v = a->hov[i].v, step = dt / 0.12;
		v = v < target ? (v + step > target ? target : v + step) : (v - step < target ? target : v - step);
		a->hov[i].v = v;
		if (v != target)
			moving = 1;
		if (v <= 0 && target == 0)
			a->hov[i] = a->hov[--a->nhov];
		else
			i++;
	}
	return moving;
}

static void go(App *a, int scr) { a->next = scr; }

/* a flat button: COL filled (0: the panel's grey), the label in the middle; 1 when pressed */
static int button(App *a, int id, Rect r, const char *label, uint32_t col, int enabled)
{
	Canvas *c = &a->cv;
	if (!enabled) {
		mt_fill(c, r, M_LINE, 255);
		int px = S(a, 17), tw = ft_width(label, -1, FT_BOLD, px);
		ft_draw(c, r.x + (r.w - tw) / 2, r.y + (r.h - ft_line(FT_BOLD, px)) / 2, label, -1, FT_BOLD, px, M_OFF,
			255);
		return 0;
	}
	int clicked = hot(a, id, r);
	uint32_t base = col ? col : M_PANEL;
	uint32_t f = mt_mix(base, 0xffffff, hl(a, id) * 45 / 255);
	f = mt_mix(f, 0x000000, pressed(a, id) * 70 / 255);
	mt_fill(c, r, f, 255);
	if (!col)
		mt_frame(c, r, S(a, 2), mt_mix(M_LINE, 0xffffff, hl(a, id) * 120 / 255), 255);
	if (id == a->focus_id)
		mt_frame(c, (Rect){r.x - S(a, 3), r.y - S(a, 3), r.w + S(a, 6), r.h + S(a, 6)}, S(a, 2), M_TEXT, 255);
	int px = S(a, 17), tw = ft_width(label, -1, FT_BOLD, px);
	ft_draw(c, r.x + (r.w - tw) / 2, r.y + (r.h - ft_line(FT_BOLD, px)) / 2, label, -1, FT_BOLD, px,
		col ? M_INK : M_TEXT, 255);
	return clicked;
}

/* a tile: its colour, with the highlight and the press; the caller draws what is on it. 1 when pressed */
static int tile(App *a, int id, Rect r, uint32_t col)
{
	Canvas *c = &a->cv;
	int clicked = hot(a, id, r);
	int h = hl(a, id), p = pressed(a, id);
	uint32_t f = mt_mix(mt_mix(col, 0xffffff, h * 30 / 255), 0x000000, p * 70 / 255);
	mt_fill(c, r, f, 255);
	if (h)
		mt_frame(c, r, S(a, 3), 0xffffff, h * 160 / 255);
	if (id == a->focus_id)
		mt_frame(c, (Rect){r.x - S(a, 4), r.y - S(a, 4), r.w + S(a, 8), r.h + S(a, 8)}, S(a, 2), M_TEXT, 255);
	return clicked;
}

/* a chevron, open (pointing down) or closed (pointing right), centred at (x, y) */
static void chevron(App *a, int x, int y, int open, uint32_t col)
{
	int s = S(a, 5), t = S(a, 2) > 1 ? S(a, 2) : 1;
	if (open) {
		mt_line(&a->cv, x - s, y - s / 2, x, y + s / 2, t, col, 255);
		mt_line(&a->cv, x, y + s / 2, x + s, y - s / 2, t, col, 255);
	} else {
		mt_line(&a->cv, x - s / 2, y - s, x + s / 2, y, t, col, 255);
		mt_line(&a->cv, x + s / 2, y, x - s / 2, y + s, t, col, 255);
	}
}

/* the one "More" of a screen: it opens and closes the details */
static int more_control(App *a, int x, int y)
{
	int id = ID(I_MORE, a->scr), px = S(a, 17);
	const char *l = a->more[a->scr] ? "Less" : "More";
	int w = ft_width(l, -1, FT_REG, px) + S(a, 40), h = S(a, 36);
	Rect r = {x, y, w, h};
	int clicked = hot(a, id, r);
	int k = hl(a, id) * 50 / 255 + pressed(a, id) * 40 / 255;
	if (k)
		mt_fill(&a->cv, r, 0xffffff, k);
	if (id == a->focus_id)
		mt_frame(&a->cv, r, S(a, 2), M_TEXT, 255);
	chevron(a, x + S(a, 14), y + h / 2, a->more[a->scr], M_DIM);
	ft_draw(&a->cv, x + S(a, 28), y + (h - ft_line(FT_REG, px)) / 2, l, -1, FT_REG, px, M_DIM, 255);
	if (clicked)
		a->more[a->scr] ^= 1;
	return h;
}

/* a check mark in a box of S dots at (x, y) */
static void check(App *a, int x, int y, int s, uint32_t col)
{
	int t = s / 6 > 1 ? s / 6 : 2;
	mt_line(&a->cv, x + s / 8, y + s / 2, x + s * 3 / 8, y + s * 3 / 4, t, col, 255);
	mt_line(&a->cv, x + s * 3 / 8, y + s * 3 / 4, x + s * 7 / 8, y + s / 4, t, col, 255);
}

/* the room of the page: the window's safe area (a phone's notch and bars) less the margins. Narrow: under 640
   points wide, as a phone held upright; the controls then stack, and the grids have fewer columns */
static void page_room(App *a)
{
	Rect r = {0, 0, a->cv.w, a->cv.h};
	SDL_Rect s;
	if (SDL_GetWindowSafeArea(a->win, &s) && s.w > 0 && s.h > 0)
		r = (Rect){s.x, s.y, s.w, s.h};
	a->narrow = r.w < S(a, 640);
	int mx = a->narrow ? S(a, 16) : S(a, 40), my = a->narrow ? S(a, 12) : S(a, 28);
	a->pg = (Rect){r.x + mx, r.y + my, r.w - 2 * mx, r.h - 2 * my};
}

/* the top of a screen at a->y0: the back button (BACK) and the title. AW > 0: a place for the screen's own
   action, AW wide, into *ACT: at the right of the title, or under it on a narrow screen. The y under all */
static int header(App *a, const char *title, int back, int aw, Rect *act)
{
	Canvas *c = &a->cv;
	int x = a->pg.x, y = a->y0, px = a->narrow ? S(a, 30) : S(a, 40), lh = ft_line(FT_LIGHT, px);
	int ah = S(a, 44);
	if (back) {
		int s = S(a, 44), id = ID(I_BACK, 0);
		Rect r = {x, y + (lh - s) / 2, s, s};
		if (hot(a, id, r))
			a->back = 1;
		int h = hl(a, id), p = pressed(a, id);
		mt_frame(c, r, S(a, 2), mt_mix(M_DIM, 0xffffff, h), 255);
		if (h || p)
			mt_fill(c, (Rect){r.x + S(a, 2), r.y + S(a, 2), r.w - S(a, 4), r.h - S(a, 4)}, 0xffffff,
				h * 40 / 255 + p * 60 / 255);
		if (id == a->focus_id)
			mt_frame(c, (Rect){r.x - S(a, 4), r.y - S(a, 4), r.w + S(a, 8), r.h + S(a, 8)}, S(a, 2), M_TEXT, 255);
		int cx = r.x + s / 2, cy = r.y + s / 2, k = S(a, 9), t = S(a, 3);
		mt_line(c, cx - k, cy, cx + k, cy, t, M_TEXT, 255);
		mt_line(c, cx - k, cy, cx - k / 3, cy - k * 2 / 3, t, M_TEXT, 255);
		mt_line(c, cx - k, cy, cx - k / 3, cy + k * 2 / 3, t, M_TEXT, 255);
		x += s + S(a, 16);
	}
	int room = a->pg.x + a->pg.w - x;
	if (aw > 0 && !a->narrow) {
		room -= aw + S(a, 16);
		*act = (Rect){a->pg.x + a->pg.w - aw, y + (lh - ah) / 2, aw, ah};
	}
	ft_draw_fit(c, x, y, room, title, FT_LIGHT, px, M_TEXT, 255);
	y += lh + S(a, a->narrow ? 12 : 20);
	if (aw > 0 && a->narrow) {
		*act = (Rect){a->pg.x, y, aw < a->pg.w ? aw : a->pg.w, ah};
		y += ah + S(a, 12);
	}
	return y;
}

/* the build's bar in R: its part done, or a block that moves while it configures */
static void progress_bar(App *a, Rect r, uint32_t col)
{
	Canvas *c = &a->cv;
	mt_fill(c, r, M_LINE, 255);
	if (a->phase == B_STEPS && a->total > 0) {
		mt_fill(c, (Rect){r.x, r.y, (int)((long)r.w * a->step / a->total), r.h}, col, 255);
	} else if (a->phase == B_CONFIG) {
		double t = fmod(now() * 0.5, 1.25) - 0.25;
		int bw = r.w / 5;
		Rect b = {r.x + (int)(t * r.w), r.y, bw, r.h};
		Canvas k = *c;
		k.clip = r;
		mt_fill(&k, b, col, 255);
	} else if (a->phase == B_DONE || a->phase == B_FAILED || a->phase == B_STOPPED) {
		mt_fill(c, r, a->phase == B_DONE ? M_GREEN : a->phase == B_FAILED ? M_RED : M_OFF, 255);
	}
}

static const char *phase_words(const App *a, char *buf, size_t size)
{
	switch (a->phase) {
	case B_CONFIG:
		return "Getting ready...";
	case B_STEPS:
		snprintf(buf, size, "Making it: step %d of %d", a->step, a->total);
		return buf;
	case B_DONE:
		return "Done. It is ready to play.";
	case B_FAILED:
		return "Something went wrong.";
	case B_STOPPED:
		return "Stopped.";
	}
	return "";
}

/* the columns of a grid in the page's width, each at least MINW wide, and their width into *TW */
static int grid(const App *a, int minw, int g, int *tw)
{
	int cols = (a->pg.w + g) / (minw + g);
	cols = cols < 1 ? 1 : cols;
	*tw = (a->pg.w - (cols - 1) * g) / cols;
	return cols;
}

/* ---- the screens ---- */

/* a console on the Consoles screen: the consoles of games first; the other machines, and those not finished,
   behind More */
static int listed(const App *a, int i, int all)
{
	return all || (!a->machs[i].refused[0] && game_console(a->machs[i].name));
}

static void draw_home(App *a)
{
	Canvas *c = &a->cv;
	int x0 = a->pg.x, w = a->pg.w, y = a->y0 + S(a, 8), big = a->narrow ? S(a, 48) : S(a, 64);
	ft_draw(c, x0, y, "xspe", -1, FT_LIGHT, big, M_TEXT, 255);
	y += ft_line(FT_LIGHT, big);
	y += ft_draw_wrap(c, x0, y, w, "Play the games of other consoles on this computer.", FT_REG, S(a, 20), M_DIM,
			  255, 2);
	y += S(a, a->narrow ? 20 : 36);

	/* the tiles: two wide ones, then square ones; on a narrow screen a wide tile is the page's width and two
	   square tiles share a row */
	int ready = count_ready(a), g = S(a, 10);
	int wide = a->narrow ? w : (S(a, 380) < w ? S(a, 380) : w), sq = a->narrow ? (w - g) / 2 : S(a, 186);
	int wide_h = a->narrow ? S(a, 132) : S(a, 186), sq_h = a->narrow ? (sq < S(a, 160) ? sq : S(a, 160)) : S(a, 186);
	struct {
		int id;
		const char *title;
		char sub[160];
		uint32_t col;
		int w, h;
	} t[5];
	int n = 0;
	t[n].id = ID(I_GAMES, 0), t[n].title = "Games", t[n].col = M_VIOLET, t[n].w = wide, t[n].h = wide_h;
	if (a->games[0])
		snprintf(t[n].sub, sizeof t[n].sub, "%d game%s", a->ng, a->ng == 1 ? "" : "s");
	else
		snprintf(t[n].sub, sizeof t[n].sub, "Choose your games folder");
	n++;
	t[n].id = ID(I_CONSOLES, 0), t[n].title = "Consoles", t[n].col = M_GREEN, t[n].w = wide, t[n].h = wide_h;
	snprintf(t[n].sub, sizeof t[n].sub, ready == 1 ? "1 ready to play" : "%d ready to play", ready);
	n++;
	if (a->phase != B_NONE) {
		char tt[128];
		nice_title(&a->machs[a->bmach], tt, sizeof tt);
		t[n].id = ID(I_PROGRESS, 0), t[n].title = "Making", t[n].col = M_YELLOW, t[n].w = sq, t[n].h = sq_h;
		snprintf(t[n].sub, sizeof t[n].sub, "%s", tt);
		n++;
	}
	if (a->r.pid) {
		t[n].id = ID(I_STOPGAME, 0), t[n].title = "Stop the game", t[n].col = M_RED, t[n].w = sq, t[n].h = sq_h;
		snprintf(t[n].sub, sizeof t[n].sub, "%s", a->rgame);
		n++;
	}
	t[n].id = ID(I_LOG, 0), t[n].title = "Messages", t[n].col = M_MIST, t[n].w = sq, t[n].h = sq_h;
	snprintf(t[n].sub, sizeof t[n].sub, a->nlog ? "%d lines" : "Nothing yet", a->nlog);
	n++;
	int x = x0, rowh = 0;
	for (int i = 0; i < n; i++) {
		if (x + t[i].w > x0 + w && x > x0)
			x = x0, y += rowh + g, rowh = 0;
		Rect r = {x, y, t[i].w, t[i].h};
		rowh = r.h > rowh ? r.h : rowh;
		if (tile(a, t[i].id, r, t[i].col)) {
			int k = t[i].id >> 16;
			if (k == I_GAMES)
				go(a, SC_GAMES);
			else if (k == I_CONSOLES)
				go(a, SC_CONSOLES);
			else if (k == I_LOG)
				go(a, SC_LOG);
			else if (k == I_PROGRESS)
				go(a, SC_BUILD);
			else if (k == I_STOPGAME && a->r.pid)
				child_kill(a->r.pid);
		}
		int pad = S(a, 14);
		ft_draw_fit(c, r.x + pad, r.y + pad, r.w - 2 * pad, t[i].sub, FT_REG, S(a, 16), M_INK, 200);
		int px = a->narrow && r.w < S(a, 200) ? S(a, 20) : S(a, 24);
		ft_draw_fit(c, r.x + pad, r.y + r.h - pad - ft_line(FT_REG, px), r.w - 2 * pad, t[i].title, FT_REG, px,
			    M_INK, 255);
		if ((t[i].id >> 16) == I_PROGRESS)
			progress_bar(a, (Rect){r.x + pad, r.y + r.h / 2, r.w - 2 * pad, S(a, 6)}, M_INK);
		x += t[i].w + g;
	}
	y += rowh + S(a, 28);
	const char *hint = !ready ? "Start with Consoles: choose a console, then press Make it."
		      : !a->games[0] ? "Next, choose Games and show xspe the folder that has your games."
				     : "Choose Games, then choose a game to play it.";
	y += ft_draw_wrap(c, x0, y, w, hint, FT_REG, S(a, 18), M_DIM, 255, 3);
	a->content_h = y - a->y0;
}

static void draw_consoles(App *a)
{
	Canvas *c = &a->cv;
	Rect act;
	int y = header(a, "Consoles", 1, S(a, 110), &act), x0 = a->pg.x, w = a->pg.w;
	int all = a->more[SC_CONSOLES];
	more_control(a, act.x, act.y + (act.h - S(a, 36)) / 2);
	const char *words = all ? "All the machines that xspe knows. The grey ones are not finished, and cannot be "
				  "made yet."
				: "Choose a console. A tick shows that it is ready to play. More shows the other machines.";
	y += ft_draw_wrap(c, x0, y, w, words, FT_REG, S(a, 17), M_DIM, 255, 3) + S(a, 12);
	int tw, th = a->narrow ? S(a, 108) : S(a, 124), g = S(a, 10);
	int cols = grid(a, a->narrow ? S(a, 150) : S(a, 220), g, &tw);
	int j = 0;
	for (int i = 0; i < a->nmach; i++) {
		const MachInfo *m = &a->machs[i];
		if (!listed(a, i, all))
			continue;
		Rect r = {x0 + j % cols * (tw + g), y + j / cols * (th + g), tw, th};
		j++;
		if (r.y + r.h < 0 || r.y > c->h)
			continue;
		uint32_t col = m->refused[0] ? M_LINE : mt_accent[i % 3], ink = m->refused[0] ? M_DIM : M_INK;
		if (tile(a, ID(I_TILE, i), r, col)) {
			choose(a, i);
			go(a, SC_CONSOLE);
		}
		char t[128];
		nice_title(m, t, sizeof t);
		int pad = S(a, 12), px = a->narrow ? S(a, 16) : S(a, 18);
		ft_draw_wrap(c, r.x + pad, r.y + pad, r.w - 2 * pad, t, FT_BOLD, px, ink, 255, 2);
		const char *st = m->refused[0] ? "Not finished" : kit_for(a, m->name, NULL) ? "Ready" : "Not made yet";
		int spx = S(a, 15), sx = r.x + pad;
		if (!m->refused[0] && kit_for(a, m->name, NULL)) {
			check(a, sx, r.y + r.h - pad - S(a, 18), S(a, 18), ink);
			sx += S(a, 24);
		}
		ft_draw(c, sx, r.y + r.h - pad - ft_line(FT_REG, spx), st, -1, FT_REG, spx, ink, 230);
	}
	y += (j + cols - 1) / cols * (th + g);
	a->content_h = y - a->y0;
}

/* a line of the details: the label at the left, or over the value on a narrow screen */
static void detail(App *a, int x, int *y, int w, const char *label, const char *value)
{
	int px = S(a, 15), lw = S(a, 190);
	ft_draw(&a->cv, x, *y, label, -1, FT_REG, px, M_DIM, 255);
	if (a->narrow)
		*y += ft_line(FT_REG, px), lw = 0;
	*y += ft_draw_wrap(&a->cv, x + lw, *y, w - lw, value, FT_REG, px, M_TEXT, 255, 3) + S(a, 8);
}

static void draw_console(App *a)
{
	Canvas *c = &a->cv;
	if (a->cur < 0) {
		go(a, SC_CONSOLES);
		return;
	}
	const MachInfo *m = &a->machs[a->cur];
	char t[128];
	nice_title(m, t, sizeof t);
	int y = header(a, t, 1, 0, NULL), x0 = a->pg.x, w = a->pg.w;
	const char *mode = cur_mode(a);
	const char *kit = m->refused[0] ? NULL : kit_for(a, m->name, mode);
	int building = a->b.pid != 0, mine = building && a->bmach == a->cur;
	/* what it is now */
	const char *state = m->refused[0] ? "This console is not finished yet."
			    : mine	  ? "It is being made now."
			    : kit	  ? "Ready to play."
				      : "Not made yet.";
	int spx = a->narrow ? S(a, 22) : S(a, 26), sx = x0;
	if (kit && !mine) {
		check(a, x0, y + S(a, 4), spx, M_GREEN);
		sx += spx + S(a, 10);
	}
	y += ft_draw_wrap(c, sx, y, x0 + w - sx, state, FT_REG, spx, M_TEXT, 255, 2) + S(a, 6);
	const char *why = m->refused[0] ? "xspe describes some of its parts, but not all of them. Look at it again "
					  "after the next update of xspe."
			  : kit ? "You can play its games now. Make it again after you update xspe."
				: "Before you can play its games, xspe makes an emulator for it on this computer. This "
				  "takes some minutes.";
	y += ft_draw_wrap(c, x0, y, w, why, FT_REG, S(a, 17), M_DIM, 255, 4) + S(a, 22);

	/* the mode, when there is a choice */
	if (!m->refused[0] && m->nmodes > 1) {
		y += ft_draw_wrap(c, x0, y, w, "What do you want to play?", FT_BOLD, S(a, 18), M_TEXT, 255, 2) + S(a, 10);
		int ow = a->narrow ? w : S(a, 270), oh = a->narrow ? S(a, 88) : S(a, 104), g = S(a, 10), x = x0;
		for (int i = 0; i < m->nmodes; i++) {
			if (x + ow > x0 + w && x > x0)
				x = x0, y += oh + g;
			Rect r = {x, y, ow, oh};
			int on = i == a->modei;
			if (tile(a, ID(I_MODE, i), r, on ? M_VIOLET : M_PANEL) && !building) {
				a->modei = i;
				a->kitname[0] = 0;
			}
			if (!on)
				mt_frame(c, r, S(a, 2), M_LINE, 255);
			int pad = S(a, 12);
			ft_draw(c, r.x + pad, r.y + pad, mode_title(m->modes[i]), -1, FT_BOLD, S(a, 18), on ? M_INK : M_TEXT,
				255);
			ft_draw_wrap(c, r.x + pad, r.y + pad + S(a, 28), r.w - 2 * pad, mode_words(m->modes[i]), FT_REG,
				     S(a, 14), on ? M_INK : M_DIM, 255, 3);
			x += ow + g;
		}
		y += oh + S(a, 24);
	}

	/* the actions: side by side, or one under the other on a narrow screen */
	int bh = S(a, 52), bw = a->narrow ? w : S(a, 200), x = x0;
#define NEXT_BUTTON() (a->narrow ? (y += bh + S(a, 10)) : (x += bw + S(a, 12)))
	if (!m->refused[0]) {
		if (mine) {
			if (button(a, ID(I_PROGRESS, 0), (Rect){x, y, bw, bh}, "See the progress", M_YELLOW, 1))
				go(a, SC_BUILD);
			NEXT_BUTTON();
		} else {
			const char *l = kit ? "Make it again" : "Make it";
			if (button(a, ID(I_MAKE, 0), (Rect){x, y, bw, bh}, l, kit ? 0 : M_VIOLET, !building)) {
				build_start(a);
				go(a, SC_BUILD);
			}
			NEXT_BUTTON();
		}
		if (kit && !mine) {
			if (button(a, ID(I_TOGAMES, 0), (Rect){x, y, bw, bh}, "Play a game", M_GREEN, 1))
				go(a, SC_GAMES);
			NEXT_BUTTON();
		}
		if (!a->narrow)
			y += bh + S(a, 10);
		if (building && !mine)
			y += ft_draw_wrap(c, x0, y, w, "Another console is being made now. Wait for it to finish.", FT_REG,
					  S(a, 15), M_DIM, 255, 2);
	}
#undef NEXT_BUTTON
	y += S(a, 14);

	/* the details */
	y += more_control(a, x0 - S(a, 6), y) + S(a, 8);
	if (!a->more[SC_CONSOLE]) {
		a->content_h = y - a->y0;
		return;
	}
	char out[PATH_MAX], v[PATH_MAX + 64];
	default_out(a->src, m->name, mode, out, sizeof out);
	if (!m->refused[0]) {
		/* the kit's name, from the CMake files as the build reads them: asked once for each console and mode */
		char key[48];
		snprintf(key, sizeof key, "%s %s", m->name, mode);
		if (strcmp(a->kitfor, key)) {
			char *d = mach_describe(a->src, m->name, mode, a->kitname, sizeof a->kitname, NULL);
			free(d);
			snprintf(a->kitfor, sizeof a->kitfor, "%s", key);
		}
	}
	snprintf(v, sizeof v, "%s (the mode %s)", m->name, mode);
	detail(a, x0, &y, w, "Short name", v);
	if (m->refused[0]) {
		detail(a, x0, &y, w, "What is missing", m->refused);
		a->content_h = y - a->y0;
		return;
	}
	detail(a, x0, &y, w, "Emulator file", a->kitname[0] ? a->kitname : "(not known)");
	detail(a, x0, &y, w, "Folder", out);
	detail(a, x0, &y, w, "Source", a->src);
	/* the Vulkan limits: the specification's, or this computer's GPU's */
	int px = S(a, 15), bh2 = S(a, 40), lw = a->narrow ? 0 : S(a, 190);
	ft_draw(c, x0, y + (a->narrow ? 0 : S(a, 8)), "Graphics limits", -1, FT_REG, px, M_DIM, 255);
	if (a->narrow)
		y += ft_line(FT_REG, px) + S(a, 4);
	const char *vl[2] = {"Standard", "This computer's"};
	int bx = x0 + lw;
	for (int i = 0; i < 2; i++) {
		int vw = ft_width(vl[i], -1, FT_BOLD, S(a, 17)) + S(a, 32);
		if (button(a, ID(I_VK, i), (Rect){bx, y, vw, bh2}, vl[i], a->vkdev == i ? M_VIOLET : 0, !building))
			a->vkdev = i;
		bx += vw + S(a, 6);
	}
	y += bh2 + S(a, 12);
	ft_draw(c, x0, y + (a->narrow ? 0 : S(a, 8)), "Jobs at once", -1, FT_REG, px, M_DIM, 255);
	if (a->narrow)
		y += ft_line(FT_REG, px) + S(a, 4);
	bx = x0 + lw;
	if (button(a, ID(I_JOBSDN, 0), (Rect){bx, y, bh2, bh2}, "-", 0, !building && a->jobs > 1))
		a->jobs--;
	char nj[16];
	snprintf(nj, sizeof nj, "%d", a->jobs);
	int nw = ft_width(nj, -1, FT_BOLD, S(a, 17));
	ft_draw(c, bx + bh2 + S(a, 28) - nw / 2, y + (bh2 - ft_line(FT_BOLD, S(a, 17))) / 2, nj, -1, FT_BOLD, S(a, 17),
		M_TEXT, 255);
	if (button(a, ID(I_JOBSUP, 0), (Rect){bx + bh2 + S(a, 56), y, bh2, bh2}, "+", 0, !building && a->jobs < 256))
		a->jobs++;
	y += bh2 + S(a, 24);

	/* the GPU back end: those that the CMake files take for this console and this computer; the default is
	   theirs */
	opts_request(a);
	y += ft_draw_wrap(c, x0, y, w, "Graphics driver", FT_BOLD, S(a, 18), M_TEXT, 255, 1) + S(a, 4);
	char gkey[64];
	snprintf(gkey, sizeof gkey, "gpu.%s", m->name);
	const char *gsel = conf_get(a, gkey);
	if (a->ostate == 1) {
		y += ft_draw_wrap(c, x0, y, w, "Looking at what this computer can use. This takes some seconds...",
				  FT_REG, S(a, 15), M_DIM, 255, 2) + S(a, 12);
	} else if (a->ostate == 3) {
		char e[700];
		snprintf(e, sizeof e, "xspe could not read the choices: %s", a->oerr);
		y += ft_draw_wrap(c, x0, y, w, e, FT_REG, S(a, 15), M_DIM, 255, 4) + S(a, 12);
	} else if (a->ostate == 2) {
		y += ft_draw_wrap(c, x0, y, w, "The usual one is chosen for you. Change it only if a helper tells you to.",
				  FT_REG, S(a, 15), M_DIM, 255, 2) + S(a, 8);
		int gx = x0;
		for (int i = 0; i < a->ngpu; i++) {
			if (!a->gpuok[i])
				continue;
			char l[96];
			int def = !strcmp(a->gpuv[i], a->gpudef);
			snprintf(l, sizeof l, "%s%s", gpu_words(a->gpuv[i]), def ? " (usual)" : "");
			int on = gsel ? !strcmp(gsel, a->gpuv[i]) : def;
			int gw = ft_width(l, -1, FT_BOLD, S(a, 17)) + S(a, 32);
			gw = gw > w ? w : gw;
			if (gx + gw > x0 + w && gx > x0)
				gx = x0, y += bh2 + S(a, 8);
			if (button(a, ID(I_GPU, i), (Rect){gx, y, gw, bh2}, l, on ? M_VIOLET : 0, !building))
				conf_put(a, gkey, def ? NULL : a->gpuv[i]);
			gx += gw + S(a, 8);
		}
		y += bh2 + S(a, 12);
		if (gsel && kit)
			y += ft_draw_wrap(c, x0, y, w, "Make it again to use the driver you chose.", FT_REG, S(a, 15),
					  M_DIM, 255, 2) + S(a, 8);
	}
	y += S(a, 12);

	/* the console's own options, from its description: before and after it is made. An option that only
	   other modes need is not shown; one that this mode needs comes first */
	y += ft_draw_wrap(c, x0, y, w, "Files and options of this console", FT_BOLD, S(a, 18), M_TEXT, 255, 1) +
	     S(a, 4);
	mo_refresh(a, m, mode, kit);
	int mbit = mopts_mode_bit(mode), shown = 0, needed_here = 0;
	for (int i = 0; i < a->mo.n; i++) {
		shown += a->mo.v[i].kind != MO_OTHER && (!a->mo.v[i].needs || (a->mo.v[i].needs & mbit));
		needed_here += a->mo.v[i].kind != MO_OTHER && (a->mo.v[i].needs & mbit) != 0;
	}
	if (a->mostate == 0)
		y += ft_draw_wrap(c, x0, y, w, "Reading them...", FT_REG, S(a, 15), M_DIM, 255, 1) + S(a, 12);
	else if (a->mostate == 2) {
		char e[700];
		snprintf(e, sizeof e, "xspe could not read them: %s", a->moerr);
		y += ft_draw_wrap(c, x0, y, w, e, FT_REG, S(a, 15), M_DIM, 255, 4) + S(a, 12);
	} else if (!shown)
		y += ft_draw_wrap(c, x0, y, w, "This console needs nothing more.", FT_REG, S(a, 15), M_DIM, 255, 2) +
		     S(a, 12);
	else
		y += ft_draw_wrap(c, x0, y, w,
				  needed_here ? "You can leave all of these as they are, except a file marked Needed."
					      : "You can leave all of these as they are.",
				  FT_REG, S(a, 15), M_DIM, 255, 2) + S(a, 8);
	for (int pass = 0; a->mostate == 1 && pass < 2; pass++)
		for (int i = 0; i < a->mo.n; i++) {
			const MOpt *o = &a->mo.v[i];
			int needed = (o->needs & mbit) != 0;
			if (o->kind == MO_OTHER || (o->needs && !needed) || needed != (pass == 0))
				continue;
			char key[160];
			snprintf(key, sizeof key, "opt.%s.%s.%s", m->name, mode, o->name);
			const char *v = conf_get(a, key);
			if (needed) {
				int nw = ft_width("Needed", -1, FT_BOLD, S(a, 13)) + S(a, 12);
				mt_fill(c, (Rect){x0, y, nw, S(a, 22)}, v ? M_GREEN : M_YELLOW, 255);
				ft_draw(c, x0 + S(a, 6), y + (S(a, 22) - ft_line(FT_BOLD, S(a, 13))) / 2, "Needed", -1, FT_BOLD,
					S(a, 13), M_INK, 255);
				y += S(a, 28);
			}
			y += ft_draw_wrap(c, x0, y, w, o->what, FT_REG, S(a, 15), M_TEXT, 255, 3) + S(a, 4);
			int bx2 = x0, bw2 = S(a, 120);
			if (o->kind == MO_FLAG) {
				if (button(a, ID(I_KOPT, 2 * i), (Rect){bx2, y, bw2, bh2}, "Off", v ? 0 : M_VIOLET, 1))
					conf_put(a, key, NULL);
				if (button(a, ID(I_KOPT, 2 * i + 1), (Rect){bx2 + bw2 + S(a, 8), y, bw2, bh2}, "On",
					   v ? M_VIOLET : 0, 1))
					conf_put(a, key, "1");
			} else {
				/* a file or a folder: chosen in SDL's dialog, or taken out */
				int dir = strstr(o->meta, "DIR") && !strstr(o->meta, "FILE");
				if (button(a, ID(I_KOPT, 2 * i), (Rect){bx2, y, bw2, bh2}, "Choose", needed && !v ? M_VIOLET : 0,
					   1)) {
					snprintf(a->pick_key, sizeof a->pick_key, "%s", key);
					a->need_go = 0;
					if (dir)
						SDL_ShowOpenFolderDialog(picked, NULL, a->win, NULL, false);
					else
						SDL_ShowOpenFileDialog(picked, NULL, a->win, NULL, 0, NULL, false);
				}
				if (v && button(a, ID(I_KOPT, 2 * i + 1), (Rect){bx2 + bw2 + S(a, 8), y, bw2, bh2}, "Clear",
						0, 1))
					conf_put(a, key, NULL);
				int tx = bx2 + 2 * (bw2 + S(a, 8));
				const char *base = v ? strrchr(v, '/') : NULL;
				ft_draw_fit(c, tx, y + (bh2 - ft_line(FT_REG, S(a, 15))) / 2, x0 + w - tx,
					    v ? (base ? base + 1 : v) : "Not chosen", FT_REG, S(a, 15), v ? M_TEXT : M_DIM, 255);
			}
			y += bh2 + S(a, 6);
			ft_draw_fit(c, x0, y, w, o->name, FT_MONO, S(a, 12), M_OFF, 255);
			y += ft_line(FT_MONO, S(a, 12)) + S(a, 10);
		}
	a->content_h = y - a->y0;
}

/* the log in R: the wheel or a drag over it moves its lines, and it follows the end while it is at the end */
static void draw_log(App *a, Rect r)
{
	Canvas *c = &a->cv;
	a->logr = r;
	mt_fill(c, r, M_PANEL, 255);
	int px = a->narrow ? S(a, 12) : S(a, 13), lh = ft_line(FT_MONO, px), pad = S(a, 10);
	a->loglh = lh;
	int rows = (r.h - 2 * pad) / lh;
	if (rows < 1)
		return;
	if (a->logwheel) {
		a->logtop -= a->logwheel * 3;
		a->follow = 0;
	}
	int max = a->nlog - rows > 0 ? a->nlog - rows : 0;
	if (a->logtop < 0)
		a->logtop = 0;
	if (a->follow || a->logtop >= max)
		a->logtop = max, a->follow = 1;
	Canvas k = *c;
	k.clip = (Rect){r.x + pad, r.y + pad, r.w - 2 * pad, r.h - 2 * pad};
	static const uint32_t kc[] = {0xd8d8d8, M_VIOLET, M_GREEN, M_RED, M_YELLOW, M_GREEN};
	for (int i = 0; i < rows && a->logtop + i < a->nlog; i++) {
		const LogLine *l = &a->log[a->logtop + i];
		ft_draw(&k, r.x + pad, r.y + pad + i * lh, l->s, -1, FT_MONO, px, kc[l->kind], 255);
	}
	if (!a->nlog)
		ft_draw(&k, r.x + pad, r.y + pad, "No messages yet.", -1, FT_REG, S(a, 15), M_DIM, 255);
	/* where the view is in the whole log */
	if (a->nlog > rows) {
		int th = r.h * rows / a->nlog, ty = r.y + (r.h - th) * a->logtop / (max ? max : 1);
		mt_fill(c, (Rect){r.x + r.w - S(a, 4), ty, S(a, 4), th > S(a, 16) ? th : S(a, 16)}, M_DIM, 160);
	}
}

/* the log from Y to the bottom of the page, at least MINH high */
static void log_to_bottom(App *a, int y, int minh)
{
	int h = a->pg.y + a->pg.h - y;
	h = h < minh ? minh : h;
	draw_log(a, (Rect){a->pg.x, y, a->pg.w, h});
	a->content_h = y + h - a->y0;
}

static void draw_build(App *a)
{
	Canvas *c = &a->cv;
	char t[128], h[160], buf[96];
	nice_title(&a->machs[a->bmach], t, sizeof t);
	snprintf(h, sizeof h, "Making %s", t);
	int y = header(a, h, 1, 0, NULL), x0 = a->pg.x, w = a->pg.w;
	int px = a->narrow ? S(a, 22) : S(a, 26);
	y += ft_draw_wrap(c, x0, y, w, phase_words(a, buf, sizeof buf), FT_REG, px, M_TEXT, 255, 2) + S(a, 14);
	progress_bar(a, (Rect){x0, y, w, S(a, 8)}, M_VIOLET);
	y += S(a, 8) + S(a, 12);
	const char *sub = a->phase == B_FAILED ? "Press More to see what went wrong. You can also try again."
			  : a->phase == B_DONE ? "Choose Play a game to start one."
			  : a->phase == B_STOPPED ? "Nothing was lost. Press Try again to go on."
						  : a->lastline;
	if (a->phase >= B_DONE)
		y += ft_draw_wrap(c, x0, y, w, sub, FT_REG, S(a, 17), M_DIM, 255, 3);
	else
		y += (ft_draw_fit(c, x0, y, w, sub, FT_MONO, S(a, 13), M_DIM, 255), ft_line(FT_MONO, S(a, 13)));
	y += S(a, 16);
	int bh = S(a, 52), bw = a->narrow ? w : S(a, 200);
	if (a->b.pid) {
		if (button(a, ID(I_STOP, 0), (Rect){x0, y, bw, bh}, "Stop", M_RED, 1))
			build_stop(a);
	} else if (a->phase == B_DONE) {
		if (button(a, ID(I_TOGAMES, 0), (Rect){x0, y, bw, bh}, "Play a game", M_GREEN, 1))
			go(a, SC_GAMES);
	} else if (button(a, ID(I_RETRY, 0), (Rect){x0, y, bw, bh}, "Try again", M_VIOLET, 1)) {
		a->cur = a->bmach;
		build_start(a);
	}
	y += bh + S(a, 18);
	y += more_control(a, x0 - S(a, 6), y) + S(a, 8);
	if (a->more[SC_BUILD])
		log_to_bottom(a, y, S(a, 200));
	else
		a->content_h = y - a->y0;
}

static void draw_messages(App *a)
{
	Rect act;
	int y = header(a, "Messages", 1, S(a, 120), &act);
	if (button(a, ID(I_CLEAR, 0), act, "Clear", 0, a->nlog > 0))
		log_clear(a);
	y += ft_draw_wrap(&a->cv, a->pg.x, y, a->pg.w,
			  "What xspe and the consoles wrote. Someone who helps you can read it to find a problem.",
			  FT_REG, S(a, 17), M_DIM, 255, 3) +
	     S(a, 10);
	log_to_bottom(a, y, S(a, 200));
}

static void draw_games(App *a)
{
	Canvas *c = &a->cv;
	Rect act;
	int y = header(a, "Games", 1, a->narrow ? a->pg.w : S(a, 200), &act), x0 = a->pg.x, w = a->pg.w;
	if (button(a, ID(I_CHOOSE, 0), act, a->games[0] ? "Change folder" : "Choose folder", a->games[0] ? 0 : M_VIOLET,
		   1))
{
		a->pick_key[0] = 0;
		SDL_ShowOpenFolderDialog(picked, NULL, a->win, a->games[0] ? a->games : getenv("HOME"), false);
	}
	if (!a->games[0]) {
		y += ft_draw_wrap(c, x0, y, w,
				  "Choose the folder that has your games. xspe only lists them: it does not change or move "
				  "them.",
				  FT_REG, S(a, 20), M_DIM, 255, 4);
		a->content_h = y - a->y0;
		return;
	}
	char line[PATH_MAX + 64];
	snprintf(line, sizeof line, "%d %s in %s", a->ng, a->ng == 1 ? "game" : "games", a->games);
	y += ft_draw_wrap(c, x0, y, w, line, FT_REG, S(a, 17), M_DIM, 255, 2) + S(a, 12);
	if (!a->ng) {
		y += ft_draw_wrap(c, x0, y, w,
				  "No games were found here. xspe looks for these files: .iso .cue .bin .chd .cso .pkg .vpk "
				  ".nsp .cia .xci .nes .gb .gbc .gba .nds .3ds .z64 .n64 .v64 .md .gen .smd .a26 .elf .self "
				  ".nro .nso .xbe .exe .dol .pbp .jar .swf",
				  FT_REG, S(a, 17), M_DIM, 255, 6);
		a->content_h = y - a->y0;
		return;
	}
	int tw, g = S(a, 12);
	int cols = grid(a, a->narrow ? S(a, 140) : S(a, 168), g, &tw);
	int ic = tw, th = ic + S(a, 64);
	for (int i = 0; i < a->ng; i++) {
		Rect r = {x0 + i % cols * (tw + g), y + i / cols * (th + g), tw, th};
		if (r.y + r.h < 0 || r.y > c->h)
			continue;
		int id = ID(I_GAME, i);
		if (tile(a, id, r, M_PANEL)) {
			a->gsel = i;
			a->dlg = DL_PLAY, a->dlg_open = 1;
		}
		icon_draw(c, (Rect){r.x, r.y, ic, ic}, a->gv[i].ext->kind, a->gv[i].ext->ext, hl(a, id));
		int pad = S(a, 8);
		ft_draw_wrap(c, r.x + pad, r.y + ic + pad, r.w - 2 * pad, a->gv[i].name, FT_REG, S(a, 15), M_TEXT, 255, 2);
		if (hl(a, id))
			mt_frame(c, r, S(a, 3), 0xffffff, hl(a, id) * 160 / 255);
	}
	y += (a->ng + cols - 1) / cols * (th + g);
	a->content_h = y - a->y0;
}

/* ---- the dialogs ---- */

/* the consoles that are ready, those that the game's extension hints at first (their count into *HINTED) */
static int play_choices(const App *a, const Game *g, int *out, int max, int *hinted_n)
{
	int n = 0;
	*hinted_n = 0;
	char hint[64];
	snprintf(hint, sizeof hint, " %s ", g->ext->hint);
	for (int pass = 0; pass < 2; pass++)
		for (int i = 0; i < a->nmach && n < max; i++) {
			char key[40];
			snprintf(key, sizeof key, " %s ", a->machs[i].name);
			int hinted = strstr(hint, key) != NULL;
			if (hinted == !pass && !a->machs[i].refused[0] && kit_for(a, a->machs[i].name, NULL)) {
				out[n++] = i;
				*hinted_n += hinted;
			}
		}
	return n;
}

static void draw_dialog(App *a)
{
	Canvas *c = &a->cv;
	int al = (int)(mt_ease(a->dlg_v) * 255);
	mt_fill(c, (Rect){0, 0, c->w, c->h}, 0x000000, al * 150 / 255);
	a->modal = a->nhot; /* only the dialog's controls can be pressed */
	mt_layer = al;
	int pw = a->pg.w < S(a, 640) ? a->pg.w : S(a, 640), pad = a->narrow ? S(a, 18) : S(a, 28);
	int bh = S(a, 48), is = a->narrow ? S(a, 72) : S(a, 96), kh = S(a, 54), kg = S(a, 8);
	int choices[64], nc = 0, nh = 0;
	const Game *g = a->dlg == DL_PLAY && a->gsel >= 0 && a->gsel < a->ng ? &a->gv[a->gsel] : NULL;
	/* the panel's height from what is in it */
	int ph = 2 * pad + bh + S(a, 200);
	if (g) {
		nc = play_choices(a, g, choices, a->narrow ? 4 : 6, &nh);
		ph = 2 * pad + is + S(a, 20) + S(a, 34) + (nc ? nc * (kh + kg) : S(a, 60)) + S(a, 12) + bh;
	}
	/* the panel slides up a little as it fades in */
	int dy = (int)((1 - mt_ease(a->dlg_v)) * S(a, 24));
	int py = a->pg.y + (a->pg.h - ph) / 2;
	py = py < a->pg.y ? a->pg.y : py;
	Rect p = {a->pg.x + (a->pg.w - pw) / 2, py + dy, pw, ph};
	mt_fill(c, p, M_PANEL, 255);
	mt_fill(c, (Rect){p.x, p.y, p.w, S(a, 4)}, a->dlg == DL_QUIT ? M_RED : M_VIOLET, 255);
	int x = p.x + pad, y = p.y + pad, w = p.w - 2 * pad, by = p.y + p.h - pad - bh;
	int bw = a->narrow ? (w - S(a, 10)) / 2 : S(a, 160);
	if (g) {
		icon_draw(c, (Rect){x, y, is, is}, g->ext->kind, g->ext->ext, 0);
		int tx = x + is + S(a, 16);
		int ty = y + ft_draw_wrap(c, tx, y, w - is - S(a, 16), g->name, FT_BOLD, S(a, a->narrow ? 20 : 24), M_TEXT,
					  255, 2);
		char k[64];
		snprintf(k, sizeof k, "%s (.%s)", icon_words(g->ext->kind), g->ext->ext);
		ft_draw_fit(c, tx, ty + S(a, 4), w - is - S(a, 16), k, FT_REG, S(a, 15), M_DIM, 255);
		y += is + S(a, 20);
		if (!nc) {
			ft_draw_wrap(c, x, y, w, "No console is ready yet. Make one first: choose Consoles.", FT_REG,
				     S(a, 17), M_DIM, 255, 3);
			if (button(a, ID(I_CONSOLES, 1), (Rect){x, by, bw, bh}, "Consoles", M_GREEN, a->dlg_open)) {
				a->dlg_open = 0;
				go(a, SC_CONSOLES);
			}
		} else {
			ft_draw_fit(c, x, y, w, a->r.pid ? "A game is running. Stop it first, on the start screen."
							  : "Play it with:",
				    FT_REG, S(a, 17), M_DIM, 255);
			y += S(a, 34);
			for (int i = 0; i < nc; i++) {
				const MachInfo *m = &a->machs[choices[i]];
				char t[128];
				nice_title(m, t, sizeof t);
				Rect r = {x, y, w, kh};
				int sug = i < nh; /* the extension names this console */
				if (button(a, ID(I_KIT, choices[i]), r, "", sug ? M_VIOLET : 0, a->dlg_open && !a->r.pid)) {
					a->dlg_open = 0;
					game_start(a, a->gsel, kit_for(a, m->name, NULL), t);
				}
				int px = S(a, 18), sw = 0;
				if (sug) {
					const char *s = "Suggested";
					sw = ft_width(s, -1, FT_REG, S(a, 14)) + S(a, 16);
					ft_draw(c, r.x + r.w - sw, r.y + (r.h - ft_line(FT_REG, S(a, 14))) / 2, s, -1, FT_REG,
						S(a, 14), M_INK, 200);
				}
				ft_draw_fit(c, r.x + S(a, 16), r.y + (r.h - ft_line(FT_BOLD, px)) / 2, r.w - S(a, 32) - sw, t,
					    FT_BOLD, px, a->r.pid ? M_OFF : sug ? M_INK : M_TEXT, 255);
				y += kh + kg;
			}
		}
		if (button(a, ID(I_CANCEL, 0), (Rect){p.x + p.w - pad - bw, by, bw, bh}, "Cancel", 0, a->dlg_open))
			a->dlg_open = 0;
	} else if (a->dlg == DL_NEED) {
		/* a file that the kit's mode needs (its :needs): asked for before the game starts */
		ft_draw(c, x, y, "One file first", -1, FT_LIGHT, S(a, 30), M_TEXT, 255);
		y += ft_line(FT_LIGHT, S(a, 30)) + S(a, 8);
		char t[512];
		snprintf(t, sizeof t,
			 "%s needs a file from your own console before a game can start. Choose it once: xspe keeps it.",
			 a->need_cons);
		y += ft_draw_wrap(c, x, y, w, t, FT_REG, S(a, 17), M_TEXT, 255, 4) + S(a, 8);
		y += ft_draw_wrap(c, x, y, w, a->need.what, FT_REG, S(a, 15), M_DIM, 255, 3) + S(a, 4);
		ft_draw_fit(c, x, y, w, a->need.name, FT_MONO, S(a, 12), M_OFF, 255);
		if (button(a, ID(I_OK, 1), (Rect){x, by, bw, bh}, "Choose file", M_VIOLET, a->dlg_open)) {
			snprintf(a->pick_key, sizeof a->pick_key, "%s", a->need_key);
			a->need_go = 1;
			a->dlg_open = 0;
			SDL_ShowOpenFileDialog(picked, NULL, a->win, NULL, 0, NULL, false);
		}
		if (button(a, ID(I_CANCEL, 0), (Rect){x + bw + S(a, 10), by, bw, bh}, "Cancel", 0, a->dlg_open))
			a->dlg_open = 0, a->need_go = 0;
	} else if (a->dlg == DL_QUIT) {
		ft_draw(c, x, y, "Quit xspe?", -1, FT_LIGHT, S(a, 30), M_TEXT, 255);
		y += ft_line(FT_LIGHT, S(a, 30)) + S(a, 8);
		const char *w2 = a->b.pid && a->r.pid ? "A console is being made, and a game is running. Both will stop."
				 : a->b.pid	      ? "A console is being made. It will stop, and you can make it "
							"again later."
				 : a->r.pid	      ? "A game is running. It will stop."
							      : "Nothing is running now.";
		ft_draw_wrap(c, x, y, w, w2, FT_REG, S(a, 17), M_DIM, 255, 4);
		if (button(a, ID(I_QUIT, 0), (Rect){x, by, bw, bh}, "Quit", M_RED, a->dlg_open))
			a->quit = 1;
		if (button(a, ID(I_CANCEL, 0), (Rect){x + bw + S(a, 10), by, bw, bh}, "Keep going", 0, a->dlg_open))
			a->dlg_open = 0;
	} else {
		ft_draw_wrap(c, x, y, w, a->msg, FT_REG, S(a, 17), M_TEXT, 255, 6);
		if (button(a, ID(I_OK, 0), (Rect){p.x + p.w - pad - bw, by, bw, bh}, "OK", M_VIOLET, a->dlg_open))
			a->dlg_open = 0;
	}
	mt_layer = 255;
}

/* ---- a picture ---- */

static int parent(const App *a)
{
	switch (a->scr) {
	case SC_CONSOLE:
		return SC_CONSOLES;
	case SC_BUILD:
		return SC_CONSOLE;
	default:
		return SC_HOME;
	}
}

static void frame(App *a)
{
	double t = now(), dt = t - a->last_t;
	a->last_t = t;
	if (dt > 0.1)
		dt = 0.1;
	Canvas *c = &a->cv;
	cv_noclip(c);
	a->nhot = a->modal = 0;
	mt_layer = 255;
	mt_fill(c, (Rect){0, 0, c->w, c->h}, M_BG, 255);
	page_room(a);
	/* the wheel moves the log under the pointer, else the page */
	if (a->wheel && a->dlg == DL_NONE) {
		if (inside(a->logr, a->mx, a->my))
			a->logwheel = a->wheel;
		else
			a->scroll[a->scr] -= a->wheel * S(a, 60);
	}
	if (a->scroll[a->scr] < 0)
		a->scroll[a->scr] = 0;
	a->y0 = a->pg.y - a->scroll[a->scr];
	a->logr = (Rect){0, 0, 0, 0};
	a->content_h = 0;
	if (a->back && a->dlg != DL_NONE) {
		a->dlg_open = 0;
		a->back = 0;
	}
	switch (a->scr) {
	case SC_HOME:
		draw_home(a);
		break;
	case SC_CONSOLES:
		draw_consoles(a);
		break;
	case SC_CONSOLE:
		draw_console(a);
		break;
	case SC_BUILD:
		draw_build(a);
		break;
	case SC_GAMES:
		draw_games(a);
		break;
	case SC_LOG:
		draw_messages(a);
		break;
	}
	a->logwheel = 0;
	/* the page does not scroll past its end: the next picture shows the clamped place */
	int smax = a->content_h - a->pg.h > 0 ? a->content_h - a->pg.h : 0;
	if (a->scroll[a->scr] > smax)
		a->scroll[a->scr] = smax, a->redraw = 1;
	/* the dialog fades in while it is open, and out when it closes */
	if (a->dlg != DL_NONE) {
		double v = a->dlg_v + (a->dlg_open ? dt : -dt) / 0.18;
		a->dlg_v = v < 0 ? 0 : v > 1 ? 1 : v;
		/* a dialog that has faded out is gone before the picture, so that its controls are not recorded */
		if (!a->dlg_open && a->dlg_v <= 0)
			a->dlg = DL_NONE, a->redraw = 1;
		else
			draw_dialog(a);
	}
	/* a short message at the bottom, for 4 s, fading at both ends */
	double ta = t - a->toast_t;
	if (a->toast[0] && ta < 4) {
		int al = (int)(255 * (ta < 0.2 ? ta / 0.2 : ta > 3.6 ? (4 - ta) / 0.4 : 1));
		int px = S(a, 17), w = ft_width(a->toast, -1, FT_REG, px) + S(a, 40), h = S(a, 48);
		if (w > c->w - S(a, 40))
			w = c->w - S(a, 40);
		Rect r = {(c->w - w) / 2, c->h - h - S(a, 24), w, h};
		mt_fill(c, r, 0x000000, al * 220 / 255);
		mt_fill(c, (Rect){r.x, r.y, S(a, 4), r.h}, M_VIOLET, al);
		ft_draw_fit(c, r.x + S(a, 20), r.y + (h - ft_line(FT_REG, px)) / 2, w - S(a, 40), a->toast, FT_REG, px,
			    M_TEXT, al);
	} else {
		a->toast[0] = 0;
	}
	/* the screen before fades out over this one */
	if (a->trans_t >= 0) {
		double k = (t - a->trans_t) / 0.22;
		if (k >= 1)
			a->trans_t = -1;
		else
			mt_over(c, a->prev, (int)(255 * (1 - mt_ease(k))));
	}
	if (a->back) {
		a->back = 0;
		if (a->scr != SC_HOME)
			go(a, parent(a));
	}
	a->click_id = 0;
	a->wheel = 0;
	if (a->next != a->scr) {
		/* this picture is the one that fades out */
		memcpy(a->prev, c->px, (size_t)c->w * (size_t)c->h * sizeof *c->px);
		a->scr = a->next;
		a->trans_t = t;
		a->focus_id = 0;
		a->hover_id = 0;
		a->redraw = 1;
		if (a->scr == SC_CONSOLES || a->scr == SC_HOME)
			find_kits(a);
		return;
	}
	int h = hot_at(a, a->mx, a->my);
	if (h != a->hover_id)
		a->hover_id = h, a->redraw = 1;
	if (hov_step(a, dt))
		a->redraw = 1;
}

/* 1 while a picture changes by itself: a fade, a highlight, the build's bar, a message */
static int animating(const App *a)
{
	if (a->trans_t >= 0 || (a->dlg != DL_NONE && (a->dlg_open ? a->dlg_v < 1 : a->dlg_v > 0)))
		return 1;
	if (a->toast[0] || (a->press_id && now() - a->press_t < 0.3))
		return 1;
	if (a->phase == B_CONFIG && (a->scr == SC_BUILD || a->scr == SC_HOME))
		return 1;
	for (int i = 0; i < a->nhov; i++)
		if (a->hov[i].v > 0 && a->hov[i].v < 1)
			return 1;
	return 0;
}

/* the canvas onto the window: SDL's window surface when it is 32-bit XRGB (no copy), else a blit */
static void canvas_for(App *a, SDL_Surface **sp)
{
	SDL_Surface *s = SDL_GetWindowSurface(a->win);
	*sp = s;
	int w = s ? s->w : a->cv.w, h = s ? s->h : a->cv.h;
	int direct = s && s->format == SDL_PIXELFORMAT_XRGB8888 && s->pitch == w * 4 && !SDL_MUSTLOCK(s);
	if (w != a->cv.w || h != a->cv.h || !a->prev) {
		free(a->prev);
		a->prev = xmalloc((size_t)w * (size_t)h * 4);
		memset(a->prev, 0, (size_t)w * (size_t)h * 4);
		a->trans_t = -1;
		free(a->own);
		a->own = NULL;
	}
	if (direct) {
		a->cv.px = s->pixels;
	} else {
		if (!a->own)
			a->own = xmalloc((size_t)w * (size_t)h * 4);
		a->cv.px = a->own;
	}
	a->cv.w = w, a->cv.h = h;
}

static void present(App *a, SDL_Surface *s)
{
	if (!s)
		return;
	if (a->cv.px != s->pixels) {
		SDL_Surface *f = SDL_CreateSurfaceFrom(a->cv.w, a->cv.h, SDL_PIXELFORMAT_XRGB8888, a->cv.px, a->cv.w * 4);
		if (f) {
			SDL_BlitSurface(f, NULL, s, NULL);
			SDL_DestroySurface(f);
		}
	}
	SDL_UpdateWindowSurface(a->win);
}

/* ---- the input ---- */

static void focus_step(App *a, int d)
{
	int n = a->nhot - a->modal;
	if (n <= 0)
		return;
	int k = -1;
	for (int i = a->modal; i < a->nhot; i++)
		if (a->hot[i].id == a->focus_id)
			k = i - a->modal;
	k = k < 0 ? (d > 0 ? 0 : n - 1) : (k + d + n) % n;
	a->focus_id = a->hot[a->modal + k].id;
}

static void on_event(App *a, const SDL_Event *e)
{
	switch (e->type) {
	case SDL_EVENT_QUIT:
	case SDL_EVENT_WINDOW_CLOSE_REQUESTED:
		if (a->b.pid || a->r.pid)
			a->dlg = DL_QUIT, a->dlg_open = 1;
		else
			a->quit = 1;
		break;
	case SDL_EVENT_MOUSE_MOTION:
		a->mx = (int)e->motion.x, a->my = (int)e->motion.y;
		if (a->held && !a->dragging && abs(a->my - a->drag_y0) > S(a, 12) && a->dlg == DL_NONE) {
			/* a press that moves is a drag: it scrolls, and presses nothing */
			a->dragging = 1;
			a->down_id = 0;
		}
		if (a->dragging) {
			int dy = a->my - a->drag_y0;
			if (a->drag_log && a->loglh > 0) {
				a->logtop = a->drag_top0 - dy / a->loglh;
				a->follow = 0;
			} else {
				a->scroll[a->scr] = a->drag_s0 - dy;
			}
		}
		break;
	case SDL_EVENT_WINDOW_MOUSE_LEAVE:
		a->mx = a->my = -1;
		break;
	case SDL_EVENT_MOUSE_BUTTON_DOWN:
		if (e->button.button == SDL_BUTTON_LEFT) {
			a->mx = (int)e->button.x, a->my = (int)e->button.y;
			a->down_id = hot_at(a, a->mx, a->my);
			a->held = 1, a->dragging = 0, a->drag_y0 = a->my;
			a->drag_s0 = a->scroll[a->scr], a->drag_top0 = a->logtop;
			a->drag_log = inside(a->logr, a->mx, a->my);
		} else if (e->button.button == SDL_BUTTON_X1) {
			a->back = 1;
		}
		break;
	case SDL_EVENT_MOUSE_BUTTON_UP:
		if (e->button.button == SDL_BUTTON_LEFT) {
			a->mx = (int)e->button.x, a->my = (int)e->button.y;
			int h = hot_at(a, a->mx, a->my);
			if (h && h == a->down_id && !a->dragging) {
				a->click_id = h;
				a->press_id = h, a->press_t = now();
			}
			a->down_id = 0;
			a->held = a->dragging = 0;
			/* a finger leaves no pointer behind: nothing stays highlighted */
			if (e->button.which == SDL_TOUCH_MOUSEID)
				a->hover_id = 0, a->mx = a->my = -1;
		}
		break;
	case SDL_EVENT_MOUSE_WHEEL:
		a->wheel += e->wheel.y > 0 ? 1 : e->wheel.y < 0 ? -1 : 0;
		break;
	case SDL_EVENT_KEY_DOWN:
		switch (e->key.key) {
		case SDLK_ESCAPE:
		case SDLK_BACKSPACE:
		case SDLK_AC_BACK: /* Android's back button */
			a->back = 1;
			break;
		case SDLK_TAB:
			focus_step(a, e->key.mod & SDL_KMOD_SHIFT ? -1 : 1);
			break;
		case SDLK_RIGHT:
		case SDLK_DOWN:
			focus_step(a, 1);
			break;
		case SDLK_LEFT:
		case SDLK_UP:
			focus_step(a, -1);
			break;
		case SDLK_RETURN:
		case SDLK_KP_ENTER:
		case SDLK_SPACE:
			if (a->focus_id)
				a->click_id = a->focus_id, a->press_id = a->focus_id, a->press_t = now();
			break;
		case SDLK_PAGEUP:
			a->wheel += 5;
			break;
		case SDLK_PAGEDOWN:
			a->wheel -= 5;
			break;
		}
		break;
	default:
		if (e->type == pick_event)
			pick_take(a);
		break;
	}
	a->redraw = 1;
}

/* the children's output there is now */
static void read_children(App *a)
{
	Child *cs[3] = {&a->b, &a->r, &a->o};
	for (int k = 0; k < 3; k++) {
		Child *ch = cs[k];
		for (int i = 0; i < 64 && ch->fd >= 0; i++) {
			if (proc_poll(&ch->fd, 1, 0, NULL) <= 0)
				break;
			if (!child_read(a, ch, k)) {
				if (k == CH_BUILD)
					build_end(a);
				else if (k == CH_GAME)
					game_end(a);
				else {
					int st;
					child_wait(ch->pid, &st);
					ch->pid = 0;
					if (k == CH_OPTS && a->ostate == 1) {
						a->ostate = 3;
						snprintf(a->oerr, sizeof a->oerr, "the options ended before their end (exit %d)",
							 st);
					}
				}
				break;
			}
			a->redraw = 1;
		}
	}
}

static void push_click(int x, int y)
{
	SDL_Event e;
	SDL_zero(e);
	e.type = SDL_EVENT_MOUSE_MOTION;
	e.motion.x = (float)x, e.motion.y = (float)y;
	SDL_PushEvent(&e);
	SDL_zero(e);
	e.type = SDL_EVENT_MOUSE_BUTTON_DOWN;
	e.button.button = SDL_BUTTON_LEFT, e.button.down = true, e.button.x = (float)x, e.button.y = (float)y;
	SDL_PushEvent(&e);
	e.type = SDL_EVENT_MOUSE_BUTTON_UP;
	e.button.down = false;
	SDL_PushEvent(&e);
}

/* the window's loop; SHOT: run WAIT ms after the presses, then write the picture to SHOT (a PPM) and stop */
static int run(App *a, const char *shot, int wait_ms)
{
	int nc = 0, frames = 0;
	double end = -1;
	while (!a->quit) {
		SDL_Surface *s;
		SDL_Event e;
		while (SDL_PollEvent(&e))
			on_event(a, &e);
		read_children(a);
		if (a->redraw || animating(a)) {
			a->redraw = 0;
			canvas_for(a, &s);
			frame(a);
			if (a->redraw && a->trans_t >= 0) /* the new screen at once, under the old one's fade */
				frame(a);
			present(a, s);
			frames++;
		}
		if (shot) {
			/* the presses one at a time, each after a picture of the screen it reaches */
			int still = a->trans_t < 0 && (a->dlg == DL_NONE || (a->dlg_open && a->dlg_v >= 1));
			if (nc < a->nclick && frames > 0 && still) {
				push_click(a->click_xy[2 * nc], a->click_xy[2 * nc + 1]);
				nc++;
				continue;
			}
			if (nc == a->nclick && end < 0)
				end = now() + wait_ms / 1000.0;
			if (end >= 0 && now() >= end) {
				canvas_for(a, &s);
				frame(a);
				int rc = cv_write_ppm(&a->cv, shot) ? 1 : 0;
				if (rc)
					fprintf(stderr, "dumb: cannot write %s\n", shot);
				return rc;
			}
		}
		int ms = animating(a) || shot ? 16 : a->b.pid || a->r.pid ? 50 : -1;
		if (a->toast[0] && ms < 0)
			ms = 100;
		if (SDL_WaitEventTimeout(&e, ms))
			on_event(a, &e);
	}
	if (a->b.pid) {
		int st;
		child_kill(a->b.pid);
		child_wait(a->b.pid, &st);
	}
	if (a->r.pid) {
		int st;
		child_kill(a->r.pid);
		child_wait(a->r.pid, &st);
	}
	child_stop(&a->o);
	return 0;
}

/* ---- the program ---- */

static void usage(FILE *f)
{
	fprintf(f,
		"usage: dumb [--src DIR] [--games DIR] [--conf FILE] [--font FILE] [--scale F]   the window (SDL 3)\n"
		"       dumb --shot FILE.ppm [--screen home|consoles|console|build|games|log] [--machine M]\n"
		"           [--mode M] [--more] [--dialog play|quit] [--game N] [--log FILE] [--size WxH]\n"
		"           [--click X,Y]... [--wait MS]   the window drawn into a PPM file (SDL's offscreen driver\n"
		"           unless SDL_VIDEODRIVER says another): the presses in turn, then WAIT ms (400)\n"
		"       dumb --build MACHINE [MODE] [--src DIR] [--out DIR] [--jobs N] [--vk-limits spec|device]\n"
		"           [-D NAME=VALUE]...   the build without a window, as gui --build\n"
		"       dumb --machine-options MACHINE FEATURES   the console's own options, read from its description\n"
		"       dumb --options MACHINE [MODE] [--format lh|gui|panel]   the build's options, as gui --options\n"
		"       dumb -P SCRIPT | -E COMMAND...   the build's own `cmake -P` and `cmake -E`\n"
		"The source tree is --src, else the working folder or one above it that has src/sys, else the tree the\n"
		"program was built in. The games folder is --games, else the one chosen last time.\n"
		"The choices are kept in --conf FILE, else $XDG_CONFIG_HOME/xspe/dumb.cfg (~/.config/xspe/dumb.cfg).\n"
		"--shot reads them only from --conf, and never writes them.\n");
}

int main(int argc, char **argv)
{
	char self[PATH_MAX];
	self_path(argv[0], self, sizeof self);
	/* the build calls this program as cmake: -P SCRIPT, -E COMMAND, and -DNAME=VALUE... -P SCRIPT (as gui) */
	if (argc > 1 && argv[1][0] == '-' && argv[1][1] && strchr("DPE", argv[1][1]))
		return cmk_main(argc, argv, self);
	const char *src = NULL, *out = NULL, *machine = NULL, *mode = NULL, *vk = "spec", *shot = NULL, *games = NULL,
		   *font = NULL, *logp = NULL, *screen = NULL, *dialog = NULL, *optfmt = NULL,
		   *mopt_m = NULL, *mopt_f = NULL;
	int build = 0, jobs = 0, vkset = 0, ndefs = 0, w = 1280, h = 760, wait_ms = 400, more = 0, game = 0;
	double scale = 0;
	App *a = calloc(1, sizeof *a);
	const char **defs = calloc((size_t)argc + 1, sizeof *defs);
	for (int i = 1; i < argc; i++) {
		const char *s = argv[i];
		int more_args = i + 1 < argc;
		if (!strcmp(s, "--help") || !strcmp(s, "-h")) {
			usage(stdout);
			return 0;
		} else if (!strcmp(s, "--src") && more_args) {
			src = argv[++i];
		} else if (!strcmp(s, "--out") && more_args) {
			out = argv[++i];
		} else if (!strcmp(s, "--jobs") && more_args) {
			jobs = atoi(argv[++i]);
		} else if (!strcmp(s, "--vk-limits") && more_args) {
			vk = argv[++i], vkset = 1;
		} else if (!strncmp(s, "-D", 2) && (s[2] || more_args)) {
			const char *d = s[2] ? s + 2 : argv[++i];
			if (!strchr(d, '=')) {
				fprintf(stderr, "dumb: -D wants NAME=VALUE, not %s\n", d);
				return 2;
			}
			defs[ndefs++] = d;
		} else if (!strcmp(s, "--build") && more_args) {
			build = 1;
			machine = argv[++i];
			if (i + 1 < argc && argv[i + 1][0] != '-')
				mode = argv[++i];
		} else if (!strcmp(s, "--machine-options") && i + 2 < argc) {
			mopt_m = argv[++i];
			mopt_f = argv[++i];
		} else if (!strcmp(s, "--options") && more_args) {
			/* the build's options, as gui --options (the GPU back ends of More are read so) */
			build = 2;
			machine = argv[++i];
			if (i + 1 < argc && argv[i + 1][0] != '-')
				mode = argv[++i];
			optfmt = optfmt ? optfmt : "lh";
			vkset = vkset ? vkset : 2;
		} else if (!strcmp(s, "--format") && more_args) {
			optfmt = argv[++i];
		} else if (!strcmp(s, "--conf") && more_args) {
			conf_file = argv[++i];
		} else if (!strcmp(s, "--games") && more_args) {
			games = argv[++i];
		} else if (!strcmp(s, "--font") && more_args) {
			font = argv[++i];
		} else if (!strcmp(s, "--scale") && more_args) {
			scale = atof(argv[++i]);
		} else if (!strcmp(s, "--shot") && more_args) {
			shot = argv[++i];
		} else if (!strcmp(s, "--screen") && more_args) {
			screen = argv[++i];
		} else if (!strcmp(s, "--machine") && more_args) {
			machine = argv[++i];
		} else if (!strcmp(s, "--mode") && more_args) {
			mode = argv[++i];
		} else if (!strcmp(s, "--more")) {
			more = 1;
		} else if (!strcmp(s, "--dialog") && more_args) {
			dialog = argv[++i];
		} else if (!strcmp(s, "--game") && more_args) {
			game = atoi(argv[++i]);
		} else if (!strcmp(s, "--log") && more_args) {
			logp = argv[++i];
		} else if (!strcmp(s, "--wait") && more_args) {
			wait_ms = atoi(argv[++i]);
		} else if (!strcmp(s, "--click") && more_args) {
			if (a->nclick < MAXCLICK &&
			    sscanf(argv[++i], "%d,%d", &a->click_xy[2 * a->nclick], &a->click_xy[2 * a->nclick + 1]) == 2)
				a->nclick++;
		} else if (!strcmp(s, "--size") && more_args) {
			if (sscanf(argv[++i], "%dx%d", &w, &h) != 2 || w < 320 || h < 240) {
				fprintf(stderr, "dumb: --size wants WxH, at least 320x240\n");
				return 2;
			}
		} else {
			fprintf(stderr, "dumb: %s is not an option here\n", s);
			usage(stderr);
			return 2;
		}
	}
	char srcbuf[PATH_MAX];
	if (src) {
		if (!realpath(src, srcbuf)) {
			fprintf(stderr, "dumb: %s: %s\n", src, strerror(errno));
			return 1;
		}
	} else {
		default_src(srcbuf, sizeof srcbuf);
	}
	if (mopt_m)
		return front_machine_options(srcbuf, mopt_m, mopt_f);
	if (build) {
		if (!is_tree(srcbuf)) {
			fprintf(stderr, "dumb: %s is not an xspe source tree (no CMakeLists.txt and src/sys): give --src\n",
				srcbuf);
			return 1;
		}
		return front_build(self, srcbuf, machine, mode, out, jobs, vk, vkset, 0, defs, build == 2 ? optfmt : NULL);
	}

	char err[2048];
	if (ft_init(font, err, sizeof err)) {
		fprintf(stderr, "dumb: %s\n", err);
		return 1;
	}
	/* --shot draws without the user's display: SDL's offscreen driver, unless SDL_VIDEODRIVER names one */
	if (shot && !getenv("SDL_VIDEODRIVER"))
		SDL_SetHint(SDL_HINT_VIDEO_DRIVER, "offscreen");
	if (!SDL_Init(SDL_INIT_VIDEO)) {
		fprintf(stderr, "dumb: SDL could not open the screen: %s\n", SDL_GetError());
		return 1;
	}
	pick_lock = SDL_CreateMutex();
	pick_event = SDL_RegisterEvents(1);
	a->win = SDL_CreateWindow("xspe", w, h, SDL_WINDOW_RESIZABLE);
	if (!a->win) {
		fprintf(stderr, "dumb: SDL could not open a window: %s\n", SDL_GetError());
		SDL_Quit();
		return 1;
	}
	a->scale = scale > 0 ? scale : SDL_GetWindowDisplayScale(a->win);
	if (a->scale <= 0)
		a->scale = 1;
	snprintf(a->self, sizeof a->self, "%s", self);
	snprintf(a->src, sizeof a->src, "%s", srcbuf);
	a->b.fd = a->r.fd = a->o.fd = -1;
	a->cur = -1;
	a->jobs = ncpu();
	a->trans_t = -1;
	a->follow = 1;
	a->last_t = now();
	a->redraw = 1;
	a->nmach = mach_list(a->src, &a->machs);
	find_kits(a);
	a->saveconf = !shot;
	if (!shot || conf_file)
		conf_load(a);
	if (games && !realpath(games, a->games))
		snprintf(a->games, sizeof a->games, "%s", games);
	find_games(a);
	if (!a->nmach) {
		snprintf(a->msg, sizeof a->msg,
			 "xspe's source files were not found in %s. Start this program from the xspe folder, or with "
			 "--src FOLDER.",
			 a->src);
		a->dlg = DL_MSG, a->dlg_open = 1;
	}
	for (int i = 0; machine && i < a->nmach; i++)
		if (!strcmp(a->machs[i].name, machine)) {
			choose(a, i);
			for (int k = 0; mode && k < a->machs[i].nmodes; k++)
				if (!strcmp(a->machs[i].modes[k], mode))
					a->modei = k;
		}
	if (screen) {
		static const char *const names[NSCREENS] = {"home", "consoles", "console", "build", "games", "log"};
		for (int i = 0; i < NSCREENS; i++)
			if (!strcmp(screen, names[i]))
				a->scr = a->next = i;
		if (a->scr == SC_CONSOLE && a->cur < 0)
			for (int i = 0; i < a->nmach && a->cur < 0; i++)
				if (!a->machs[i].refused[0])
					choose(a, i);
	}
	a->more[a->scr] = more;
	if (logp) {
		/* a log to show, read as a build's output: its progress too */
		FILE *f = fopen(logp, "r");
		char l[4096];
		a->bmach = a->cur >= 0 ? a->cur : 0;
		a->phase = B_CONFIG;
		while (f && fgets(l, sizeof l, f)) {
			l[strcspn(l, "\r\n")] = 0;
			build_line(a, l);
			if (!strncmp(l, "== made", 7))
				a->phase = B_DONE;
			else if (!strncmp(l, "== the build failed", 19))
				a->phase = B_FAILED;
		}
		if (f)
			fclose(f);
		else
			fprintf(stderr, "dumb: %s: %s\n", logp, strerror(errno));
	}
	if (dialog) {
		a->dlg = !strcmp(dialog, "quit") ? DL_QUIT : DL_PLAY;
		a->dlg_open = 1;
		a->gsel = game;
	}
#ifdef SIGPIPE /* Windows has none: a pipe that closed is an error of the write */
	signal(SIGPIPE, SIG_IGN);
#endif
	int rc = run(a, shot, wait_ms);
	SDL_DestroyWindow(a->win);
	SDL_Quit();
	ft_done();
	return rc;
}
