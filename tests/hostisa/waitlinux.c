/* waitlinux.c - the deadline wait on Linux: io_uring (raw syscalls, the rings mmapped), epoll (epoll_pwait2), poll.
 * SPDX-License-Identifier: GPL-3.0-or-later
 * waitlinux [N]: for each way, N deadline waits of 4.7 ms with an idle pipe watched (lateness past the deadline),
 * then N wakes by a write to the pipe from another thread (latency from the write to the wait's return). */
#define _GNU_SOURCE
#include <linux/io_uring.h>
#include <poll.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/epoll.h>
#include <sys/mman.h>
#include <sys/syscall.h>
#include <time.h>
#include <unistd.h>

static uint64_t now(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

/* ---- io_uring by hand ---- */
static struct {
	int fd;
	unsigned *sq_head, *sq_tail, *sq_mask, *sq_array, *cq_head, *cq_tail, *cq_mask;
	struct io_uring_sqe *sqes;
	struct io_uring_cqe *cqes;
} U;

static int ur_setup(void)
{
	struct io_uring_params p;
	void *sq, *cq;
	memset(&p, 0, sizeof p);
	U.fd = (int)syscall(__NR_io_uring_setup, 8, &p);
	if (U.fd < 0)
		return -1;
	sq = mmap(0, p.sq_off.array + p.sq_entries * sizeof(unsigned), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE,
		  U.fd, IORING_OFF_SQ_RING);
	cq = (p.features & IORING_FEAT_SINGLE_MMAP) ? sq :
		mmap(0, p.cq_off.cqes + p.cq_entries * sizeof(struct io_uring_cqe), PROT_READ | PROT_WRITE,
		     MAP_SHARED | MAP_POPULATE, U.fd, IORING_OFF_CQ_RING);
	if (p.features & IORING_FEAT_SINGLE_MMAP) {
		size_t a = p.sq_off.array + p.sq_entries * sizeof(unsigned), b = p.cq_off.cqes + p.cq_entries * sizeof(struct io_uring_cqe);
		munmap(sq, a);
		sq = cq = mmap(0, a > b ? a : b, PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE, U.fd, IORING_OFF_SQ_RING);
	}
	U.sqes = mmap(0, p.sq_entries * sizeof(struct io_uring_sqe), PROT_READ | PROT_WRITE, MAP_SHARED | MAP_POPULATE,
		      U.fd, IORING_OFF_SQES);
	U.sq_head = (unsigned *)((char *)sq + p.sq_off.head);
	U.sq_tail = (unsigned *)((char *)sq + p.sq_off.tail);
	U.sq_mask = (unsigned *)((char *)sq + p.sq_off.ring_mask);
	U.sq_array = (unsigned *)((char *)sq + p.sq_off.array);
	U.cq_head = (unsigned *)((char *)cq + p.cq_off.head);
	U.cq_tail = (unsigned *)((char *)cq + p.cq_off.tail);
	U.cq_mask = (unsigned *)((char *)cq + p.cq_off.ring_mask);
	U.cqes = (struct io_uring_cqe *)((char *)cq + p.cq_off.cqes);
	return 0;
}

static struct io_uring_sqe *ur_sqe(void)
{
	unsigned t = *U.sq_tail, i = t & *U.sq_mask;
	struct io_uring_sqe *e = &U.sqes[i];
	memset(e, 0, sizeof *e);
	U.sq_array[i] = i;
	__atomic_store_n(U.sq_tail, t + 1, __ATOMIC_RELEASE);
	return e;
}

/* the fd's POLL_ADD (armed once, kept: its completion re-arms it) and a TIMEOUT to the deadline, one enter */
static int ur_poll_armed;
static int ur_wait(int fd, uint64_t deadline)
{
	struct __kernel_timespec ts;
	struct io_uring_sqe *e;
	int n = 0, got = 0;
	if (!ur_poll_armed) {
		e = ur_sqe();
		e->opcode = IORING_OP_POLL_ADD;
		e->fd = fd;
		e->poll32_events = POLLIN;
		e->user_data = 1;
		n++;
		ur_poll_armed = 1;
	}
	e = ur_sqe();
	e->opcode = IORING_OP_TIMEOUT;
	ts.tv_sec = (long long)(deadline / 1000000000ull);
	ts.tv_nsec = (long long)(deadline % 1000000000ull);
	e->addr = (uint64_t)(uintptr_t)&ts;
	e->len = 1;
	e->timeout_flags = IORING_TIMEOUT_ABS;   /* CLOCK_MONOTONIC */
	e->user_data = 2;
	n++;
	syscall(__NR_io_uring_enter, U.fd, n, 1, IORING_ENTER_GETEVENTS, NULL, 0);
	/* the completions, read from the ring with no syscall */
	for (;;) {
		unsigned h = *U.cq_head, t = __atomic_load_n(U.cq_tail, __ATOMIC_ACQUIRE);
		if (h == t)
			break;
		{
			struct io_uring_cqe *c = &U.cqes[h & *U.cq_mask];
			if (c->user_data == 1) {
				ur_poll_armed = 0;
				got = 1;
			}
		}
		__atomic_store_n(U.cq_head, h + 1, __ATOMIC_RELEASE);
	}
	if (got) {
		/* the timeout still pending: removed, so it does not fire later */
		e = ur_sqe();
		e->opcode = IORING_OP_TIMEOUT_REMOVE;
		e->addr = 2;
		e->user_data = 3;
		syscall(__NR_io_uring_enter, U.fd, 1, 2, IORING_ENTER_GETEVENTS, NULL, 0);
		for (;;) {
			unsigned h = *U.cq_head, t = __atomic_load_n(U.cq_tail, __ATOMIC_ACQUIRE);
			if (h == t)
				break;
			__atomic_store_n(U.cq_head, h + 1, __ATOMIC_RELEASE);
		}
	}
	return got;
}

static int ep;
static int fds[2];

static int wait_until(int way, uint64_t dl)
{
	uint64_t t = now(), d;
	if (t >= dl)
		return 0;
	d = dl - t;
	if (way == 0)
		return ur_wait(fds[0], dl);
	if (way == 1) {
		struct epoll_event ev;
		struct timespec ts = { (time_t)(d / 1000000000ull), (long)(d % 1000000000ull) };
		return epoll_pwait2(ep, &ev, 1, &ts, NULL) > 0;
	}
	{
		struct pollfd p = { fds[0], POLLIN, 0 };
		if (d >= 1000000ull)
			return poll(&p, 1, (int)(d / 1000000ull)) > 0;
		struct timespec ts = { 0, (long)d };
		nanosleep(&ts, NULL);
		return 0;
	}
}

static volatile uint64_t wrote_at;
static void *writer(void *a)
{
	(void)a;
	struct timespec ts = { 0, 2000000 };
	nanosleep(&ts, NULL);
	wrote_at = now();
	if (write(fds[1], "x", 1) != 1)
		abort();
	return NULL;
}

static int cmp(const void *a, const void *b)
{
	uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
	return x < y ? -1 : x > y;
}

int main(int argc, char **argv)
{
	int n = argc > 1 ? atoi(argv[1]) : 1000, way, i;
	static const char *const names[3] = { "io_uring", "epoll", "poll" };
	uint64_t *v = malloc(sizeof *v * (size_t)n);
	struct epoll_event ev = { .events = EPOLLIN };
	if (pipe(fds) || ur_setup())
		return 1;
	ep = epoll_create1(0);
	ev.data.fd = fds[0];
	epoll_ctl(ep, EPOLL_CTL_ADD, fds[0], &ev);
	for (way = 0; way < 3; way++) {
		for (i = 0; i < n; i++) {
			uint64_t dl = now() + 4700000ull, t;
			while ((t = now()) < dl)
				wait_until(way, dl);
			v[i] = t - dl;
		}
		qsort(v, (size_t)n, sizeof *v, cmp);
		printf("%s: deadline late median %llu ns, p99 %llu ns", names[way], (unsigned long long)v[n / 2],
		       (unsigned long long)v[(n * 99) / 100]);
		for (i = 0; i < n; i++) {
			pthread_t th;
			char c;
			uint64_t dl = now() + 20000000ull, t;
			pthread_create(&th, NULL, writer, NULL);
			while (!wait_until(way, dl) && now() < dl)
				;
			t = now();
			pthread_join(th, NULL);
			v[i] = t - wrote_at;
			if (read(fds[0], &c, 1) != 1)
				return 1;
		}
		qsort(v, (size_t)n, sizeof *v, cmp);
		printf("; wake by an fd median %llu ns, p99 %llu ns (%d each)\n", (unsigned long long)v[n / 2],
		       (unsigned long long)v[(n * 99) / 100], n);
	}
	return 0;
}
