/* SPDX-License-Identifier: GPL-3.0-or-later
   front.c: what the two front ends share (front.h): gui.c's window and dumb.c's. Moved here from gui.c, so that
   neither front end keeps its own copy. */
#include "port.h"
#include "front.h"
#include "mopts.h"
#include "build.h"
#include "cmk.h"
#include "mach.h"

#include <dirent.h>
#include <errno.h>
#include <fcntl.h>
#include <limits.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <sys/wait.h>
#include "spawn.h"
#include <unistd.h>
#if defined(__FreeBSD__) || defined(__DragonFly__)
#include <sys/sysctl.h>
#endif
#if defined(__APPLE__)
#include <mach-o/dyld.h>
#endif

#ifndef GUI_SRC
#define GUI_SRC ""
#endif

const char *const mode_name[3] = {"hle", "mle", "lle"};

/* ---- the program's own path, the build's CMAKE_COMMAND ---- */

void self_path(const char *argv0, char *out, size_t size)
{
	out[0] = 0;
#if defined(__FreeBSD__) || defined(__DragonFly__)
	int mib[4] = {CTL_KERN, KERN_PROC, KERN_PROC_PATHNAME, -1};
	size_t n = size;
	if (sysctl(mib, 4, out, &n, NULL, 0) == 0 && out[0])
		return;
#elif defined(__linux__)
	ssize_t n = readlink("/proc/self/exe", out, size - 1);
	if (n > 0) {
		out[n] = 0;
		return;
	}
#elif defined(__APPLE__)
	uint32_t n = (uint32_t)size;
	char tmp[PATH_MAX];
	if (_NSGetExecutablePath(tmp, &n) == 0 && realpath(tmp, out))
		return;
#endif
	if (strchr(argv0, '/')) {
		if (!realpath(argv0, out))
			snprintf(out, size, "%s", argv0);
		return;
	}
	const char *path = getenv("PATH");
	char *p = xstrdup(path ? path : "/usr/bin:/bin");
	for (char *d = strtok(p, ":"); d; d = strtok(NULL, ":")) {
		char t[PATH_MAX];
		snprintf(t, sizeof t, "%s/%s", d, argv0);
		if (!access(t, X_OK) && realpath(t, out)) {
			free(p);
			return;
		}
	}
	free(p);
	snprintf(out, size, "%s", argv0);
}

int is_tree(const char *dir)
{
	char p[PATH_MAX];
	snprintf(p, sizeof p, "%s/src/sys", dir);
	struct stat st;
	if (stat(p, &st) || !S_ISDIR(st.st_mode))
		return 0;
	snprintf(p, sizeof p, "%s/CMakeLists.txt", dir);
	return !access(p, R_OK);
}

/* the source tree when none is given: the working folder or one above it, else the tree the GUI was built in */
void default_src(char *out, size_t size)
{
	char d[PATH_MAX];
	if (getcwd(d, sizeof d))
		for (;;) {
			if (is_tree(d)) {
				snprintf(out, size, "%s", d);
				return;
			}
			char *s = strrchr(d, '/');
			if (!s || s == d)
				break;
			*s = 0;
		}
	if (GUI_SRC[0] && is_tree(GUI_SRC)) {
		snprintf(out, size, "%s", GUI_SRC);
		return;
	}
	if (!getcwd(out, size))
		snprintf(out, size, ".");
}

void default_out(const char *src, const char *machine, const char *mode, char *out, size_t size)
{
	snprintf(out, size, "%s/build-kit/%s.%s", src, machine, mode);
}

int ncpu(void)
{
#ifdef _SC_NPROCESSORS_ONLN
	long n = sysconf(_SC_NPROCESSORS_ONLN);
	return n > 0 ? (int)n : 1;
#else
	return 1; /* DOS */
#endif
}

int is_kit(const char *dir, const char *name, char *path, size_t size)
{
	if (strcmp(name, "kit") && strncmp(name, "kit.", 4))
		return 0;
	size_t n = strlen(name);
	if (n > 2 && name[n - 2] == '.' && (name[n - 1] == 'c' || name[n - 1] == 'h'))
		return 0;
	snprintf(path, size, "%s/%s", dir, name);
	struct stat st;
	return !stat(path, &st) && S_ISREG(st.st_mode) && (st.st_mode & 0111);
}

void kit_machine(const char *path, char *out, size_t size)
{
	const char *b = strrchr(path, '/');
	b = b ? b + 1 : path;
	char m[32] = "", md[8] = "";
	if (sscanf(b, "kit.%31[^.].%*[^.].%7s", m, md) == 2) {
		snprintf(out, size, "%s %s", m, md);
		return;
	}
	char cache[PATH_MAX];
	snprintf(cache, sizeof cache, "%.*s/CMakeCache.txt", (int)(b - path - 1 > 0 ? b - path - 1 : 0), path);
	FILE *f = fopen(cache, "r");
	char line[1024];
	while (f && fgets(line, sizeof line, f)) {
		if (!strncmp(line, "XSPE_MACHINE:", 13))
			sscanf(strchr(line, '=') + 1, "%31s", m);
		else if (!strncmp(line, "XSPE_MODE:", 10))
			sscanf(strchr(line, '=') + 1, "%7s", md);
	}
	if (f)
		fclose(f);
	snprintf(out, size, "%s %s", m[0] ? m : "?", md[0] ? md : "hle");
}

static void kits_in(const char *dir, char ***paths, int *n)
{
	DIR *d = opendir(dir);
	struct dirent *e;
	while (d && (e = readdir(d)) != NULL) {
		char p[PATH_MAX];
		if (!is_kit(dir, e->d_name, p, sizeof p))
			continue;
		*paths = xrealloc(*paths, (size_t)(*n + 1) * sizeof **paths);
		(*paths)[(*n)++] = xstrdup(p);
	}
	if (d)
		closedir(d);
}

static int cmp_path(const void *x, const void *y) { return strcmp(*(char *const *)x, *(char *const *)y); }

int kit_list(const char *src, char ***paths)
{
	int n = 0;
	*paths = NULL;
	DIR *d = opendir(src);
	struct dirent *e;
	while (d && (e = readdir(d)) != NULL) {
		if (strncmp(e->d_name, "build", 5))
			continue;
		char p[PATH_MAX];
		snprintf(p, sizeof p, "%s/%s", src, e->d_name);
		kits_in(p, paths, &n);
		if (!strcmp(e->d_name, "build-kit")) {
			DIR *k = opendir(p);
			struct dirent *f;
			while (k && (f = readdir(k)) != NULL) {
				if (f->d_name[0] == '.')
					continue;
				char q[PATH_MAX + 256];
				snprintf(q, sizeof q, "%s/%s", p, f->d_name);
				kits_in(q, paths, &n);
			}
			if (k)
				closedir(k);
		}
	}
	if (d)
		closedir(d);
	if (n > 1)
		qsort(*paths, (size_t)n, sizeof **paths, cmp_path);
	return n;
}

/* a child in its own process group, its stdout and stderr into the pipe it returns (-1: none started) */
#ifdef __DJGPP__
/* DOS: the child's status, as spawn_piped ran it to its end (spawn.h) */
static int dos_status;
#endif

/* the status of the child PID that spawn_piped started, once its output has ended */
void child_wait(pid_t pid, int *st)
{
#ifdef __DJGPP__
	(void)pid;
	*st = dos_status;
#else
	waitpid(pid, st, 0);
#endif
}

/* the child's process group ended (Stop, Quit) */
void child_kill(pid_t pid)
{
#ifdef __DJGPP__
	(void)pid; /* nothing runs beside the GUI on DOS */
#else
	kill(-pid, SIGTERM);
#endif
}

int spawn_piped(char *const argv[], pid_t *pidp, char *err, size_t errsize)
{
#ifdef __DJGPP__
	/* DOS: no fork(): the command runs to its end now, its output into a file the caller reads as a pipe */
	char path[PATH_MAX];
	snprintf(path, sizeof path, "%s/gui-run.txt", getenv("TMPDIR") ? getenv("TMPDIR") : ".");
	dos_status = dos_run(argv, NULL, path);
	int fd = open(path, O_RDONLY);
	if (fd < 0) {
		snprintf(err, errsize, "%s: %s", path, strerror(errno));
		return -1;
	}
	*pidp = 1;
	return fd;
#endif
	int p[2];
	if (pipe(p)) {
		snprintf(err, errsize, "pipe: %s", strerror(errno));
		return -1;
	}
	pid_t pid = fork();
	if (pid < 0) {
		snprintf(err, errsize, "fork: %s", strerror(errno));
		close(p[0]), close(p[1]);
		return -1;
	}
	if (pid == 0) {
		setpgid(0, 0);
		close(p[0]);
		dup2(p[1], 1);
		dup2(p[1], 2);
		if (p[1] > 2)
			close(p[1]);
		int nul = open("/dev/null", O_RDONLY);
		if (nul >= 0)
			dup2(nul, 0);
		execv(argv[0], argv);
		fprintf(stderr, "%s: %s\n", argv[0], strerror(errno));
		_exit(127);
	}
	setpgid(pid, pid);
	close(p[1]);
	*pidp = pid;
	return p[0];
}

/* ---- without a window ---- */

int front_build(const char *self, const char *src, const char *machine, const char *mode, const char *out,
		int jobs, const char *vk, int vkset, int cfg, const char **defs, const char *optfmt)
{
	char outbuf[PATH_MAX];
	if (!mode) {
		MachInfo *ms;
		int n = mach_list(src, &ms);
		static char first[4] = "hle";
		for (int i = 0; i < n; i++)
			if (!strcmp(ms[i].name, machine))
				snprintf(first, sizeof first, "%s", ms[i].modes[0]);
		free(ms);
		mode = first;
	}
	if (!out) {
		default_out(src, machine, mode, outbuf, sizeof outbuf);
	} else {
		snprintf(outbuf, sizeof outbuf, "%s", out);
		if (out[0] != '/') {
			char cwd[PATH_MAX];
			if (getcwd(cwd, sizeof cwd))
				snprintf(outbuf, sizeof outbuf, "%s/%s", cwd, out);
		}
	}
	setvbuf(stdout, NULL, _IOLBF, 0);
	BuildOpts o = {src, outbuf, machine, mode, optfmt && vkset != 1 ? NULL : vk, self, jobs > 0 ? jobs : ncpu(),
		       cfg, defs};
	return optfmt ? kit_options(&o, optfmt) : kit_build(&o);
}

int front_machine_options(const char *src, const char *machine, const char *features)
{
	char *fs = xstrdup(features), **feat = xmalloc((strlen(fs) / 2 + 2) * sizeof *feat);
	int nf = 0;
	for (char *t = strtok(fs, " ,"); t; t = strtok(NULL, " ,"))
		feat[nf++] = t[0] == ':' ? t + 1 : t;
	feat[nf] = NULL;
	MOpts mo;
	char err[512];
	int r = mopts_read(src, machine, feat, &mo, err, sizeof err);
	if (r < 0)
		fprintf(stderr, "%s\n", err);
	for (int i = 0; r == 0 && i < mo.n; i++)
		printf("%s\t%s\t%s\t%s%s\n", mo.v[i].name,
		       mo.v[i].kind == MO_PATH ? "path" : mo.v[i].kind == MO_FLAG ? "flag" : "other", mo.v[i].meta,
		       mo.v[i].needs & MO_NEEDS_MLE ? "mle " : "", mo.v[i].needs & MO_NEEDS_LLE ? "lle" : "");
	mopts_free(&mo);
	free(fs), free(feat);
	return r < 0;
}
