/* pool.c - ctil's own threads, for the independent loops of the engines (docs/ctil.md, "Engines" and
 * "Independent loops").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * An engine's lowered C runs a loop of the workers plan as CTIL_PAR_FOR (engine.h): here, the pool of
 * resolute/common/ctilpool.h, the one the unix resolute gives the kit. Only the engines' C runs on its
 * threads: it reads and writes the engine's store, never the evaluator's objects.
 *
 * Its size: the online CPUs over the processes that share them. ctil's own worker processes
 * (worker.c, ctil --workers) are such processes: in a worker, the pool has CPUs / ctil --workers threads
 * (with the worker itself), so that the workers' pools together are not more threads than CPUs; in
 * ctil, which waits while its workers run, all of them. At most CTIL_PAR_WORKERS_MAX (32), at least 1
 * (the caller alone: a loop of the workers plan runs as a C loop). A fork (a worker, the run cache's
 * copy of the streams) has none of the parent's threads: its pool is made again at its first loop.
 *
 * A trap of the lowered code in an iteration (engine.c's ctil_engine_trap) cannot be ctil's error on a
 * thread that is not ctil's: the iteration ends there, the iterations not started are not run, and the
 * loop's caller signals the first trap when every worker is back.
 *
 * Where there are no POSIX threads (MS-DOS, Windows, the xcc build: CTIL_NO_POOL), a loop is a C loop.
 */
#if !defined(__FreeBSD__)
#define _POSIX_C_SOURCE 200809L
#endif
#include "engine.h"

#include <stdint.h>

#if (defined(__unix__) || defined(__APPLE__)) && !defined(__DJGPP__) && !defined(__MSDOS__) && !defined(CTIL_NO_POOL)
#include <setjmp.h>
#include <unistd.h>

#include "ctilpool.h"

int ctil_worker_share(void); /* worker.c: the processes that share the CPUs with this one */

#define POOL_MAX 32 /* CTIL_PAR_WORKERS_MAX (ctilrt.h) */

struct pool_job {
	void (*fn)(void *, uint32_t);
	void *ctx;
};

static int pool_trapped; /* a trap in this loop: no iteration starts after it */
static const char *trap_engine, *trap_what, *trap_where;
static CTIL_POOL_OWN sigjmp_buf *pool_jb; /* the iteration that runs on this thread, while one does */

static uint32_t pool_size(void)
{
	static int forks;
	long cpus = 1;
	int share = ctil_worker_share();
	if (!forks) {
		pthread_atfork(NULL, NULL, ctil_pool_forget);
		forks = 1;
	}
#ifdef _SC_NPROCESSORS_ONLN
	cpus = sysconf(_SC_NPROCESSORS_ONLN);
#endif
	if (share < 1)
		share = 1;
	cpus /= share;
	if (cpus < 1)
		cpus = 1;
	if (cpus > POOL_MAX)
		cpus = POOL_MAX;
	return (uint32_t)cpus;
}

static void pool_item(void *p, uint32_t i)
{
	struct pool_job *j = p;
	sigjmp_buf jb, *outer = pool_jb;
	if (__atomic_load_n(&pool_trapped, __ATOMIC_ACQUIRE))
		return;
	if (sigsetjmp(jb, 0) == 0) {
		pool_jb = &jb;
		j->fn(j->ctx, i);
	}
	pool_jb = outer;
}

int ctil_engine_pool_trap(const char *engine, const char *what, const char *where)
{
	int no = 0;
	if (!pool_jb)
		return 0;
	if (__atomic_compare_exchange_n(&pool_trapped, &no, 2, 0, __ATOMIC_ACQ_REL, __ATOMIC_ACQUIRE)) {
		trap_engine = engine, trap_what = what, trap_where = where;
		__atomic_store_n(&pool_trapped, 1, __ATOMIC_RELEASE);
	}
	siglongjmp(*pool_jb, 1);
}

void ctil_engine_par_for(void (*fn)(void *, uint32_t), void *ctx, uint32_t n)
{
	struct pool_job j;
	int outer = pool_jb == NULL;
	j.fn = fn;
	j.ctx = ctx;
	if (outer)
		pool_trapped = 0;
	ctil_pool_for(pool_item, &j, n, n > 1 ? pool_size() : 1);
	if (outer && pool_trapped) {
		/* the thread that trapped wrote the strings before it set 1: wait for that */
		while (__atomic_load_n(&pool_trapped, __ATOMIC_ACQUIRE) != 1)
			;
		pool_trapped = 0;
		ctil_engine_trap(trap_engine, trap_what, trap_where);
	}
}

uint32_t ctil_engine_par_worker(void) { return ctil_pool_self(); }

#else

int ctil_engine_pool_trap(const char *engine, const char *what, const char *where)
{
	(void)engine, (void)what, (void)where;
	return 0;
}

void ctil_engine_par_for(void (*fn)(void *, uint32_t), void *ctx, uint32_t n)
{
	uint32_t i;
	for (i = 0; i < n; i++)
		fn(ctx, i);
}

uint32_t ctil_engine_par_worker(void) { return 0; }

#endif
