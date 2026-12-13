/* SPDX-License-Identifier: GPL-3.0-or-later */
/* state_unix.c - the XDG bases on Linux and the BSDs (tools/state, #1798; the XDG row is #1799)
 *
 * The maintainer's concern is the Unix path: XDG_DATA_HOME must win before
 * HOME, and a system with only XDG set must still work. Each case gives the
 * resolver a temporary HOME, TMPDIR and XDG base.
 */

#define _POSIX_C_SOURCE 200809L
#define _DARWIN_C_SOURCE /* mkdtemp on macOS, ignored elsewhere */

#include "xspe_state.h"

#include <dirent.h>
#include <errno.h>
#include <limits.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <sys/types.h>
#include <unistd.h>

#ifndef PATH_MAX
#define PATH_MAX 4096
#endif

static int fails;

#define CHECK(c)                                                                                                       \
	do {                                                                                                           \
		if (!(c)) {                                                                                            \
			fprintf(stderr, "FAIL %s:%d: %s\n", __FILE__, __LINE__, #c);                                    \
			fails++;                                                                                       \
		}                                                                                                      \
	} while (0)

static void join(char *out, size_t size, const char *a, const char *b)
{
	snprintf(out, size, "%s/%s", a, b);
}

static void expect_path(const char *got, const char *want, int line)
{
	if (strcmp(got, want) != 0) {
		fprintf(stderr, "FAIL %s:%d: got %s, want %s\n", __FILE__, line, got, want);
		fails++;
	}
}

#define CHECK_PATH(got, want) expect_path((got), (want), __LINE__)

static void write_file(const char *path, const char *text)
{
	FILE *f = fopen(path, "w");
	if (!f) {
		fprintf(stderr, "cannot write %s: %s\n", path, strerror(errno));
		exit(2);
	}
	fputs(text, f);
	fclose(f);
}

static void rm_rf(const char *path)
{
	struct stat st;
	if (lstat(path, &st) != 0)
		return;
	if (S_ISDIR(st.st_mode)) {
		chmod(path, 0755);
		DIR *d = opendir(path);
		if (d) {
			struct dirent *e;
			while ((e = readdir(d))) {
				if (!strcmp(e->d_name, ".") || !strcmp(e->d_name, ".."))
					continue;
				char p[PATH_MAX];
				snprintf(p, sizeof p, "%s/%s", path, e->d_name);
				rm_rf(p);
			}
			closedir(d);
		}
		rmdir(path);
	} else {
		unlink(path);
	}
}

static char root[PATH_MAX + 64];
static char home[PATH_MAX + 64];
static char xdg[PATH_MAX + 64];
static char tmp[PATH_MAX + 64];
static char real_tmp[PATH_MAX];
static char real_home[PATH_MAX];

static void unset_xdg(void)
{
	unsetenv("XDG_DATA_HOME");
	unsetenv("XDG_CONFIG_HOME");
	unsetenv("XDG_CACHE_HOME");
	unsetenv("XDG_STATE_HOME");
	unsetenv("XDG_RUNTIME_DIR");
}

static void case_begin(void)
{
	int n = snprintf(root, sizeof root, "%s/xspe-state-unix-XXXXXX", real_tmp);
	if (n < 0 || (size_t)n >= sizeof root) {
		fprintf(stderr, "the temporary path is too long\n");
		exit(2);
	}
	if (!mkdtemp(root)) {
		fprintf(stderr, "mkdtemp failed: %s\n", strerror(errno));
		exit(2);
	}
	join(home, sizeof home, root, "home");
	join(xdg, sizeof xdg, root, "xdg");
	join(tmp, sizeof tmp, root, "tmp");
	mkdir(home, 0755);
	mkdir(xdg, 0755);
	mkdir(tmp, 0755);
	setenv("HOME", home, 1);
	setenv("TMPDIR", tmp, 1);
	unset_xdg();
}

static void case_end(void)
{
	rm_rf(root);
	setenv("TMPDIR", real_tmp, 1);
	setenv("HOME", real_home, 1);
	unset_xdg();
}

static void test_data(void)
{
	case_begin();
	char p[PATH_MAX], want[PATH_MAX], file[PATH_MAX];

	setenv("XDG_DATA_HOME", xdg, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	CHECK(state_app(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, xdg, "xspe");
	CHECK_PATH(p, want);

	/* the XDG base wins without HOME: the maintainer's case */
	unsetenv("HOME");
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);

	/* a relative or empty HOME does not hide the XDG base */
	setenv("HOME", "relative", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	setenv("HOME", "", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);

	/* a relative XDG base is ignored */
	setenv("HOME", home, 1);
	setenv("XDG_DATA_HOME", "relative", 1);
	join(want, sizeof want, home, ".local/share");
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, want);

	/* an empty XDG base counts as unset */
	setenv("XDG_DATA_HOME", "", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	CHECK_PATH(p, want);

	/* an XDG base that names a file is refused */
	join(file, sizeof file, root, "file");
	write_file(file, "x\n");
	setenv("XDG_DATA_HOME", file, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	/* no XDG base and no HOME is refused */
	unsetenv("XDG_DATA_HOME");
	unsetenv("HOME");
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	/* an XDG base that names a file, without HOME, is refused */
	setenv("XDG_DATA_HOME", file, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);
	setenv("XDG_DATA_HOME", "relative", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);
	setenv("XDG_DATA_HOME", "", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	/* a relative, empty or file HOME is refused when there is no XDG base */
	unsetenv("XDG_DATA_HOME");
	setenv("HOME", "relative", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);
	setenv("HOME", "", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);
	setenv("HOME", file, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	/* the fallback under HOME */
	setenv("HOME", home, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, ".local/share");
	CHECK_PATH(p, want);

	/* a path cut short is refused */
	CHECK(state_base(ST_DATA, p, 4) == -1);

	/* the portable build root is beside the source */
	CHECK(state_build_root("the/src", p, sizeof p) == 0);
	CHECK_PATH(p, "the/src/build-kit");
	case_end();
}

static void test_config(void)
{
	case_begin();
	char p[PATH_MAX], want[PATH_MAX], file[PATH_MAX];

	setenv("XDG_CONFIG_HOME", xdg, 1);
	CHECK(state_base(ST_CONFIG, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	join(want, sizeof want, xdg, "xspe");
	CHECK_PATH(p, want);

	/* the XDG base wins without HOME */
	unsetenv("HOME");
	CHECK(state_base(ST_CONFIG, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	setenv("HOME", home, 1);

	/* a relative XDG base is ignored */
	setenv("XDG_CONFIG_HOME", "relative", 1);
	join(want, sizeof want, home, ".config");
	CHECK(state_base(ST_CONFIG, p, sizeof p) == 0);
	CHECK_PATH(p, want);

	/* an XDG base that names a file is refused */
	join(file, sizeof file, root, "file");
	write_file(file, "x\n");
	setenv("XDG_CONFIG_HOME", file, 1);
	CHECK(state_base(ST_CONFIG, p, sizeof p) == -1);
	case_end();
}

static void test_cache(void)
{
	case_begin();
	char p[PATH_MAX], want[PATH_MAX];

	setenv("XDG_CACHE_HOME", xdg, 1);
	CHECK(state_base(ST_CACHE, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	CHECK(state_app(ST_CACHE, p, sizeof p) == 0);
	join(want, sizeof want, xdg, "xspe");
	CHECK_PATH(p, want);

	setenv("XDG_CACHE_HOME", "relative", 1);
	join(want, sizeof want, home, ".cache");
	CHECK(state_base(ST_CACHE, p, sizeof p) == 0);
	CHECK_PATH(p, want);
	case_end();
}

static void test_state(void)
{
	case_begin();
	char p[PATH_MAX], want[PATH_MAX], app[PATH_MAX];

	setenv("XDG_STATE_HOME", xdg, 1);
	CHECK(state_base(ST_LOG, p, sizeof p) == 0);
	CHECK_PATH(p, xdg);
	CHECK(state_app(ST_LOG, p, sizeof p) == 0);
	join(app, sizeof app, xdg, "xspe/log");
	CHECK_PATH(p, app);

	setenv("XDG_STATE_HOME", "relative", 1);
	join(want, sizeof want, home, ".local/state");
	CHECK(state_base(ST_LOG, p, sizeof p) == 0);
	CHECK_PATH(p, want);
	CHECK(state_app(ST_LOG, p, sizeof p) == 0);
	join(app, sizeof app, want, "xspe/log");
	CHECK_PATH(p, app);
	case_end();
}

static void test_runtime(void)
{
	case_begin();
	char p[PATH_MAX], file[PATH_MAX];

	setenv("XDG_RUNTIME_DIR", xdg, 1);
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, tmp); /* the portable build keeps TMPDIR before /tmp */

	/* a relative or file XDG_RUNTIME_DIR falls to TMPDIR */
	setenv("XDG_RUNTIME_DIR", "relative", 1);
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, tmp);
	join(file, sizeof file, root, "file");
	write_file(file, "x\n");
	setenv("XDG_RUNTIME_DIR", file, 1);
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, tmp);

	/* TMPDIR, then the portable /tmp */
	unsetenv("XDG_RUNTIME_DIR");
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, tmp);
	setenv("TMPDIR", "relative", 1);
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, "/tmp");
	unsetenv("TMPDIR");
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, "/tmp");
	case_end();
}

static void make_tree(const char *dir)
{
	char p[PATH_MAX], sys[PATH_MAX];
	if (state_mkdir(dir) != 0) {
		fprintf(stderr, "cannot make %s\n", dir);
		exit(2);
	}
	join(p, sizeof p, dir, "src");
	mkdir(p, 0755);
	join(sys, sizeof sys, p, "sys");
	mkdir(sys, 0755);
	join(p, sizeof p, dir, "CMakeLists.txt");
	write_file(p, "# a tree\n");
}

static void test_src(void)
{
	case_begin();
	char exedir[PATH_MAX], exe[PATH_MAX], tree[PATH_MAX], p[PATH_MAX], want[PATH_MAX];

	join(exedir, sizeof exedir, root, "bin");
	mkdir(exedir, 0755);
	join(tree, sizeof tree, exedir, "src");
	make_tree(tree);
	join(exe, sizeof exe, exedir, "xspe");
	write_file(exe, "x\n");
	CHECK(state_src(exe, p, sizeof p) == 0);
	CHECK_PATH(p, tree);

	/* a read-only folder without <exe>/src falls to the platform data root.
	   Root ignores the mode, so this case has nothing to show there. */
	if (geteuid() != 0) {
		char app[PATH_MAX];
		rm_rf(tree);
		chmod(exedir, 0555);
		CHECK(state_src(exe, p, sizeof p) == 0);
		CHECK(state_app(ST_DATA, app, sizeof app) == 0);
		join(want, sizeof want, app, "src");
		CHECK_PATH(p, want);
		chmod(exedir, 0755);
	}
	case_end();
}

static void test_log(void)
{
	case_begin();
	char build[PATH_MAX], p[PATH_MAX], want[PATH_MAX];

	join(build, sizeof build, root, "build");
	CHECK(state_log(build, p, sizeof p) == 0);
	join(want, sizeof want, build, "gui/log.txt");
	CHECK_PATH(p, want);
	case_end();
}

/* The reference vectors of FNV-1a 64 [FNV], the same as the macOS test: this
   is the only run of the resolver on Linux and the BSDs. */
static void test_hash(void)
{
	case_begin();
	CHECK(state_hash_path("") == 0xcbf29ce484222325ULL);
	CHECK(state_hash_path("a") == 0xaf63dc4c8601ec8cULL);
	CHECK(state_hash_path("b") == 0xaf63df4c8601f1a5ULL);
	CHECK(state_hash_path("c") == 0xaf63de4c8601eff2ULL);
	CHECK(state_hash_path("foobar") == 0x85944171f73967e8ULL);
	case_end();
}

int main(void)
{
	const char *t = getenv("TMPDIR");
	const char *h = getenv("HOME");
	snprintf(real_tmp, sizeof real_tmp, "%s", t && t[0] == '/' ? t : "/tmp");
	snprintf(real_home, sizeof real_home, "%s", h && h[0] == '/' ? h : "/");
	test_data();
	test_config();
	test_cache();
	test_state();
	test_runtime();
	test_src();
	test_log();
	test_hash();
	if (fails) {
		fprintf(stderr, "%d state check(s) failed (unix)\n", fails);
		return 1;
	}
	printf("state_unix: ok\n");
	return 0;
}
