/* SPDX-License-Identifier: GPL-3.0-or-later */
/* state_test.c - where persistent state goes, in the portable build and in the spec build (#1798; macOS #1800)
 *
 * Each case gives the resolver a temporary HOME and TMPDIR, so the real ones are untouched. The test is compiled
 * twice: with XSPE_FILE_SPEC_COMPLIANT=0 and =1 (tests/state/tests.cmake).
 */

#define _POSIX_C_SOURCE 200809L
#if defined(__APPLE__)
#define _DARWIN_C_SOURCE /* mkdtemp under -std=c99 */
#endif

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

static int mode_of(const char *path)
{
	struct stat st;
	if (stat(path, &st) != 0)
		return -1;
	return (int)(st.st_mode & 0777);
}

static int is_dir(const char *path)
{
	struct stat st;
	return stat(path, &st) == 0 && S_ISDIR(st.st_mode);
}

static int is_file(const char *path)
{
	struct stat st;
	return stat(path, &st) == 0 && S_ISREG(st.st_mode);
}

/* the number of entries in DIR, without "." and "..", or -1 */
#if XSPE_FILE_SPEC_COMPLIANT
static int entries(const char *dir)
{
	DIR *d = opendir(dir);
	if (!d)
		return -1;
	int n = 0;
	struct dirent *e;
	while ((e = readdir(d)))
		if (strcmp(e->d_name, ".") && strcmp(e->d_name, ".."))
			n++;
	closedir(d);
	return n;
}
#endif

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

static int same_file(const char *path, const char *text)
{
	char buf[256];
	FILE *f = fopen(path, "r");
	if (!f)
		return 0;
	size_t n = fread(buf, 1, sizeof buf - 1, f);
	fclose(f);
	buf[n] = 0;
	return strcmp(buf, text) == 0;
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

static char root[PATH_MAX + 128];
static char home[PATH_MAX + 128];
static char tmp[PATH_MAX + 128];
static char real_tmp[PATH_MAX];
static char real_home[PATH_MAX];

/* a fresh fake HOME and TMPDIR for one case */
static void case_begin(const char *name)
{
	int n = snprintf(root, sizeof root, "%s/xspe-state-%s-XXXXXX", real_tmp, name);
	if (n < 0 || (size_t)n >= sizeof root) {
		fprintf(stderr, "the temporary path is too long\n");
		exit(2);
	}
	if (!mkdtemp(root)) {
		fprintf(stderr, "mkdtemp failed: %s\n", strerror(errno));
		exit(2);
	}
	join(home, sizeof home, root, "home");
	join(tmp, sizeof tmp, root, "tmp");
	mkdir(home, 0700);
	mkdir(tmp, 0700);
	setenv("HOME", home, 1);
	setenv("TMPDIR", tmp, 1);
	unsetenv("XDG_CONFIG_HOME");
	unsetenv("XDG_DATA_HOME");
	unsetenv("XDG_CACHE_HOME");
	unsetenv("XDG_STATE_HOME");
	unsetenv("XDG_RUNTIME_DIR");
}

static void case_end(void)
{
	rm_rf(root);
	setenv("TMPDIR", real_tmp, 1);
	setenv("HOME", real_home, 1);
	unsetenv("XDG_CONFIG_HOME");
	unsetenv("XDG_DATA_HOME");
	unsetenv("XDG_CACHE_HOME");
	unsetenv("XDG_STATE_HOME");
	unsetenv("XDG_RUNTIME_DIR");
}

static void expect_path(const char *got, const char *want, int line)
{
	if (strcmp(got, want) != 0) {
		fprintf(stderr, "FAIL %s:%d: got %s, want %s\n", __FILE__, line, got, want);
		fails++;
	}
}

#define CHECK_PATH(got, want) expect_path((got), (want), __LINE__)

/* a directory with src/sys and CMakeLists.txt: a clone of xspe */
static void make_tree(const char *dir)
{
	char p[PATH_MAX], sys[PATH_MAX];
	if (state_mkdir(dir) != 0) {
		fprintf(stderr, "cannot make %s\n", dir);
		exit(2);
	}
	join(p, sizeof p, dir, "src");
	mkdir(p, 0700);
	join(sys, sizeof sys, p, "sys");
	mkdir(sys, 0700);
	join(p, sizeof p, dir, "CMakeLists.txt");
	write_file(p, "# a tree\n");
}

static void test_roots(void)
{
	case_begin("roots");
	char p[PATH_MAX], want[PATH_MAX];

#if XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support");
	CHECK_PATH(p, want);
	CHECK(state_app(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support/dev.xspe.gui");
	CHECK_PATH(p, want);
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	CHECK_PATH(p, want);
	CHECK(state_base(ST_CACHE, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Caches");
	CHECK_PATH(p, want);
	CHECK(state_app(ST_LOG, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Logs/dev.xspe.gui");
	CHECK_PATH(p, want);
#else
	/* the config is the one per-user exception in portable mode */
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	join(want, sizeof want, home, ".config/xspe");
	CHECK_PATH(p, want);
	/* data, cache and log are the platform roots, the fallback beside the executable */
	CHECK(state_app(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support/dev.xspe.gui");
	CHECK_PATH(p, want);
	CHECK(state_app(ST_LOG, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Logs/dev.xspe.gui");
	CHECK_PATH(p, want);
#endif
	case_end();
}

static void test_xdg(void)
{
	case_begin("xdg");
	char p[PATH_MAX], want[PATH_MAX], xdg[PATH_MAX], file[PATH_MAX];

	join(xdg, sizeof xdg, root, "xdg");
	mkdir(xdg, 0700);
	setenv("XDG_DATA_HOME", xdg, 1);
	setenv("XDG_CONFIG_HOME", xdg, 1);

#if XSPE_FILE_SPEC_COMPLIANT
	/* spec mode on macOS ignores XDG_DATA_HOME */
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support");
	CHECK_PATH(p, want);
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support/dev.xspe.gui");
	CHECK_PATH(p, want);
#else
	/* the portable config reads XDG_CONFIG_HOME */
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	join(want, sizeof want, xdg, "xspe");
	CHECK_PATH(p, want);
	/* data on macOS is the platform root, not XDG */
	CHECK(state_base(ST_DATA, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Application Support");
	CHECK_PATH(p, want);
#endif

	/* a relative XDG_CONFIG_HOME is ignored */
	setenv("XDG_CONFIG_HOME", "relative", 1);
#if !XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	join(want, sizeof want, home, ".config/xspe");
	CHECK_PATH(p, want);
#endif

	/* an empty one counts as unset */
	setenv("XDG_CONFIG_HOME", "", 1);
#if !XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_app(ST_CONFIG, p, sizeof p) == 0);
	CHECK_PATH(p, want);
#endif

	/* one that names a file is refused */
	join(file, sizeof file, root, "a-file");
	write_file(file, "x\n");
	setenv("XDG_CONFIG_HOME", file, 1);
#if !XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_base(ST_CONFIG, p, sizeof p) == -1);
#endif

	/* the data, cache, log and runtime roots are the platform's */
	CHECK(state_base(ST_CACHE, p, sizeof p) == 0);
	join(want, sizeof want, home, "Library/Caches");
	CHECK_PATH(p, want);
	case_end();
}

static void test_runtime(void)
{
	case_begin("runtime");
	char p[PATH_MAX], want[PATH_MAX], rel[PATH_MAX];

	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, tmp);

	/* the spec build uses $TMPDIR and never /tmp; the portable build keeps /tmp as its last resort */
	unsetenv("TMPDIR");
#if XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == -1);
#else
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, "/tmp");
#endif

	join(rel, sizeof rel, root, "relative");
	setenv("TMPDIR", "relative", 1);
#if XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == -1);
#else
	CHECK(state_base(ST_RUNTIME, p, sizeof p) == 0);
	CHECK_PATH(p, "/tmp");
#endif
	(void)want;
	case_end();
}

static void test_home(void)
{
	case_begin("home");
	char p[PATH_MAX], file[PATH_MAX];

	unsetenv("HOME");
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	setenv("HOME", "", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	setenv("HOME", "relative", 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	join(file, sizeof file, root, "home-file");
	write_file(file, "x\n");
	setenv("HOME", file, 1);
	CHECK(state_base(ST_DATA, p, sizeof p) == -1);

	/* a path cut short is refused, not used */
	setenv("HOME", home, 1);
	CHECK(state_base(ST_DATA, p, 4) == -1);
	case_end();
}

static void test_bundle(void)
{
	case_begin("bundle");
	char app[PATH_MAX], contents[PATH_MAX], macos[PATH_MAX], exe[PATH_MAX], link[PATH_MAX], plist[PATH_MAX];
	char plain[PATH_MAX], nested[PATH_MAX];

	join(app, sizeof app, root, "X.app");
	join(contents, sizeof contents, app, "Contents");
	join(macos, sizeof macos, contents, "MacOS");
	mkdir(app, 0700);
	mkdir(contents, 0700);
	mkdir(macos, 0700);
	join(plist, sizeof plist, contents, "Info.plist");
	write_file(plist, "<plist/>\n");
	join(exe, sizeof exe, macos, "xspe");
	write_file(exe, "x\n");

	CHECK(state_in_bundle(macos) == 1);
	CHECK(state_in_bundle(exe) == 1);
	CHECK(state_in_bundle(contents) == 1);
	CHECK(state_in_bundle(app) == 0); /* its parent holds no Info.plist */

	/* a link to the bundle is caught */
	join(link, sizeof link, root, "link");
	CHECK(symlink(macos, link) == 0);
	CHECK(state_in_bundle(link) == 1);

	/* a path whose parent holds Info.plist */
	join(plain, sizeof plain, app, "loose");
	mkdir(plain, 0700);
	join(plist, sizeof plist, app, "Info.plist");
	write_file(plist, "<plist/>\n");
	CHECK(state_in_bundle(plain) == 1);

	/* and a directory that is not a bundle */
	join(nested, sizeof nested, root, "plain");
	mkdir(nested, 0700);
	CHECK(state_in_bundle(nested) == 0);

	/* state_mkdir refuses a bundle */
	join(nested, sizeof nested, macos, "new");
	CHECK(state_mkdir(nested) == -1);
	CHECK(!is_dir(nested));

	/* and a deep path below folders that do not exist yet, which nothing can
	   resolve: the literal path still holds Contents/ */
	join(nested, sizeof nested, macos, "a/b/c");
	CHECK(state_in_bundle(nested) == 1);
	CHECK(state_mkdir(nested) == -1);
	CHECK(!is_dir(nested));
	case_end();
}

static void test_modes(void)
{
	case_begin("modes");
	char base[PATH_MAX], app[PATH_MAX], p[PATH_MAX];

#if XSPE_FILE_SPEC_COMPLIANT
	char deep[PATH_MAX];
	CHECK(state_mkapp(ST_DATA) == 0);
	CHECK(state_base(ST_DATA, base, sizeof base) == 0);
	CHECK(mode_of(base) == 0755);
	CHECK(state_app(ST_DATA, app, sizeof app) == 0);
	CHECK(mode_of(app) == 0755);

	/* an existing directory keeps its mode */
	chmod(app, 0700);
	CHECK(state_mkapp(ST_DATA) == 0);
	CHECK(mode_of(app) == 0700);

	/* a nested directory is 0755 */
	join(deep, sizeof deep, app, "a/b/c");
	CHECK(state_mkdir(deep) == 0);
	CHECK(mode_of(deep) == 0755);
	(void)p;
#else
	CHECK(state_mkapp(ST_CONFIG) == 0);
	CHECK(state_base(ST_CONFIG, base, sizeof base) == 0);
	join(p, sizeof p, home, ".config");
	CHECK_PATH(base, p);
	CHECK(mode_of(base) == 0755);
	CHECK(state_app(ST_CONFIG, app, sizeof app) == 0);
	CHECK(mode_of(app) == 0755);

	chmod(app, 0700);
	CHECK(state_mkapp(ST_CONFIG) == 0);
	CHECK(mode_of(app) == 0700);
#endif
	(void)p;
	case_end();
}

static void test_src(void)
{
	case_begin("src");
	char exedir[PATH_MAX], exe[PATH_MAX], newsrc[PATH_MAX], oldroot[PATH_MAX], oldsrc[PATH_MAX], p[PATH_MAX];
	char want[PATH_MAX], app[PATH_MAX], plist[PATH_MAX];
	char apps[PATH_MAX], appdir[PATH_MAX], contents[PATH_MAX];

	/* an old clone from a local build before the bundle identifier */
	join(oldroot, sizeof oldroot, home, "Library/Application Support/xspe");
	join(oldsrc, sizeof oldsrc, oldroot, "src");
	make_tree(oldsrc);

	/* the spec root is absent */
	CHECK(state_app(ST_DATA, app, sizeof app) == 0);
	join(newsrc, sizeof newsrc, app, "src");
	CHECK(!is_dir(newsrc));

	/* the old clone is used in place, and nothing is copied */
	CHECK(state_src(NULL, p, sizeof p) == 0);
	CHECK_PATH(p, oldsrc);
	CHECK(is_dir(oldsrc));
	CHECK(!is_dir(newsrc));

	/* a read-only bundle beside /Applications falls back to the platform root */
	join(apps, sizeof apps, root, "Applications");
	mkdir(apps, 0700);
	join(appdir, sizeof appdir, apps, "xspe.app");
	mkdir(appdir, 0700);
	join(contents, sizeof contents, appdir, "Contents");
	mkdir(contents, 0700);
	join(exedir, sizeof exedir, contents, "MacOS");
	mkdir(exedir, 0700);
	join(plist, sizeof plist, contents, "Info.plist");
	write_file(plist, "<plist/>\n");
	join(exe, sizeof exe, exedir, "xspe");
	write_file(exe, "x\n");
	chmod(exedir, 0555);

	/* remove the old clone, so the fallback is the new root */
	rm_rf(oldroot);
	CHECK(state_src(exe, p, sizeof p) == 0);
	join(want, sizeof want, app, "src");
	CHECK_PATH(p, want);
	chmod(exedir, 0755);

	/* a writable <exe>/src is used in portable mode */
#if !XSPE_FILE_SPEC_COMPLIANT
	char bin[PATH_MAX], binsrc[PATH_MAX];
	join(bin, sizeof bin, root, "bin");
	mkdir(bin, 0700);
	join(binsrc, sizeof binsrc, bin, "src");
	make_tree(binsrc);
	join(exe, sizeof exe, bin, "xspe");
	write_file(exe, "x\n");
	CHECK(state_src(exe, p, sizeof p) == 0);
	join(want, sizeof want, root, "bin/src");
	CHECK_PATH(p, want);
#endif

	/* spec mode writes nothing under the executable and nothing under ~/.local/share */
#if XSPE_FILE_SPEC_COMPLIANT
	char cache[PATH_MAX], brow[PATH_MAX];
	join(app, sizeof app, home, "Library/Application Support/dev.xspe.gui");
	join(want, sizeof want, app, "src");
	CHECK(state_src(exe, p, sizeof p) == 0);
	CHECK_PATH(p, want);
	CHECK(state_app(ST_CACHE, cache, sizeof cache) == 0);
	CHECK(state_build_root(p, brow, sizeof brow) == 0);
	snprintf(want, sizeof want, "%s/build/", cache);
	CHECK(!strncmp(brow, want, strlen(want)));
	CHECK(state_out(p, "ps3", "hle", p, sizeof p) == 0);
	join(want, sizeof want, brow, "ps3.hle");
	CHECK_PATH(p, want);
	CHECK(state_conf("dumb", 1, p, sizeof p) == 0);
	CHECK(entries(exedir) == 1); /* only the executable */
	join(p, sizeof p, home, ".local/share");
	CHECK(!is_dir(p));
#endif
	case_end();
}

static void test_conf(void)
{
	case_begin("conf");
	char old[PATH_MAX], oldcfg[PATH_MAX], newp[PATH_MAX], p[PATH_MAX], app[PATH_MAX];

	join(old, sizeof old, home, ".config/xspe");
	mkdir(home, 0700);
	join(oldcfg, sizeof oldcfg, old, "dumb.cfg");
	{
		if (state_mkdir(old) != 0) {
			fprintf(stderr, "cannot make %s\n", old);
			exit(2);
		}
		write_file(oldcfg, "games=/old\n");
	}

	CHECK(state_app(ST_CONFIG, app, sizeof app) == 0);
	join(newp, sizeof newp, app, "dumb.cfg");

	/* a read copies the portable file once */
	CHECK(state_conf("dumb", 0, p, sizeof p) == 0);
	CHECK_PATH(p, newp);
	CHECK(is_file(newp));
	CHECK(same_file(newp, "games=/old\n"));
	CHECK(is_file(oldcfg));
	CHECK(same_file(oldcfg, "games=/old\n"));

	/* the second call does not copy again */
	write_file(newp, "games=/new\n");
	CHECK(state_conf("dumb", 1, p, sizeof p) == 0);
	CHECK(same_file(newp, "games=/new\n"));
#if XSPE_FILE_SPEC_COMPLIANT
	/* the old file stays */
	CHECK(same_file(oldcfg, "games=/old\n"));
#endif

#if !XSPE_FILE_SPEC_COMPLIANT
	/* the portable file is the file */
	CHECK_PATH(p, oldcfg);
#endif
	case_end();
}

/* The reference vectors of FNV-1a 64 [FNV]: the empty string is the offset
   basis, and "a", "b", "c" and "foobar" are the published values. A wrong
   basis or a wrong prime fails here, on every platform. */
static void test_hash(void)
{
	case_begin("hash");
	CHECK(state_hash_path("") == 0xcbf29ce484222325ULL);
	CHECK(state_hash_path("a") == 0xaf63dc4c8601ec8cULL);
	CHECK(state_hash_path("b") == 0xaf63df4c8601f1a5ULL);
	CHECK(state_hash_path("c") == 0xaf63de4c8601eff2ULL);
	CHECK(state_hash_path("foobar") == 0x85944171f73967e8ULL);
	CHECK(state_hash_path("the/src") == 0x711bac0cca749a95ULL);
	case_end();
}

static void test_out(void)
{
	case_begin("out");
	char p[PATH_MAX], want[PATH_MAX], app[PATH_MAX], root[PATH_MAX];

	CHECK(state_build_root("", root, sizeof root) == -1);
	CHECK(state_build_root("the/src", root, sizeof root) == 0);
	CHECK(state_out("the/src", "ps3", "hle", p, sizeof p) == 0);
	/* a trailing slash names the same tree */
	{
		char again[PATH_MAX];
		CHECK(state_build_root("the/src/", again, sizeof again) == 0);
		CHECK_PATH(again, root);
	}
#if XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_app(ST_CACHE, app, sizeof app) == 0);
	char wantroot[PATH_MAX];
	snprintf(wantroot, sizeof wantroot, "%s/build/", app);
	CHECK(!strncmp(root, wantroot, strlen(wantroot)));
	/* the folder is FNV-1a 64 of "the/src", 16 lowercase hex, from the
	   reference vectors of [FNV]: 711bac0cca749a95 */
	{
		const char *slash = strrchr(root, '/');
		CHECK(slash && !strcmp(slash + 1, "711bac0cca749a95"));
	}
	join(want, sizeof want, root, "ps3.hle");
	CHECK_PATH(p, want);
#else
	CHECK_PATH(root, "the/src/build-kit");
	CHECK_PATH(p, "the/src/build-kit/ps3.hle");
#endif
	(void)app;
	(void)want;
	case_end();
}

static void test_log(void)
{
	case_begin("log");
	char build[PATH_MAX], p[PATH_MAX], want[PATH_MAX], app[PATH_MAX], dir[PATH_MAX];

	join(build, sizeof build, root, "build");
	CHECK(state_log(build, p, sizeof p) == 0);
#if XSPE_FILE_SPEC_COMPLIANT
	CHECK(state_app(ST_LOG, app, sizeof app) == 0);
	join(want, sizeof want, app, "log.txt");
	CHECK_PATH(p, want);
	CHECK(is_dir(app));
#else
	join(dir, sizeof dir, build, "gui");
	join(want, sizeof want, dir, "log.txt");
	CHECK_PATH(p, want);
	CHECK(is_dir(dir));
#endif
	(void)app;
	(void)dir;
	case_end();
}

int main(void)
{
	const char *t = getenv("TMPDIR");
	const char *h = getenv("HOME");
	snprintf(real_tmp, sizeof real_tmp, "%s", t && t[0] == '/' ? t : "/tmp");
	snprintf(real_home, sizeof real_home, "%s", h && h[0] == '/' ? h : "/");
	test_roots();
	test_xdg();
	test_runtime();
	test_home();
	test_bundle();
	test_modes();
	test_src();
	test_conf();
	test_hash();
	test_out();
	test_log();
	if (fails) {
		fprintf(stderr, "%d state check(s) failed (%s)\n", fails,
			XSPE_FILE_SPEC_COMPLIANT ? "spec" : "portable");
		return 1;
	}
	printf("state: %s ok\n", XSPE_FILE_SPEC_COMPLIANT ? "spec" : "portable");
	return 0;
}
