/* uring.h - one io_uring of the unix resolute, by its system calls or by liburing: the network's poll (netpoll.h)
 * and the image reads (filerd.h) each keep one.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 *   CTIL_URING_RAW  io_uring_setup and io_uring_enter (Linux 5.1), the three rings mapped here
 *   CTIL_URING_LIB  liburing
 *
 * uring_open(r, entries) -> 0 or a negative errno; uring_sqe(r) -> a zeroed entry, NULL when the queue is full;
 * uring_submit(r, wait) submits the entries queued, and waits for WAIT completions -> 0 or a negative errno;
 * URING_EACH_CQE(r, DATA, RES, BODY) reads each completion that is there, without a wait. The kernel's
 * interface (linux/io_uring.h) is stable, so the raw form needs no library. */
#ifndef CTIL_URING_H
#define CTIL_URING_H

#include <errno.h>
#include <stdint.h>
#include <string.h>
#include <unistd.h>

#if defined(CTIL_URING_RAW)
#include <linux/io_uring.h>
#include <sys/mman.h>
#include <sys/syscall.h>

struct uring {
	int fd;
	unsigned entries, queued;
	unsigned *sq_head, *sq_tail, *sq_mask, *sq_array, *cq_head, *cq_tail, *cq_mask;
	struct io_uring_sqe *sqes;
	struct io_uring_cqe *cqes;
};

static int uring_open(struct uring *r, unsigned entries)
{
	struct io_uring_params p;
	void *sq, *cq;
	memset(&p, 0, sizeof p);
	memset(r, 0, sizeof *r);
	r->fd = (int)syscall(__NR_io_uring_setup, entries, &p);
	if (r->fd < 0)
		return -errno;
	sq = mmap(NULL, p.sq_off.array + p.sq_entries * sizeof(unsigned), PROT_READ | PROT_WRITE,
	          MAP_SHARED | MAP_POPULATE, r->fd, IORING_OFF_SQ_RING);
	cq = mmap(NULL, p.cq_off.cqes + p.cq_entries * sizeof(struct io_uring_cqe), PROT_READ | PROT_WRITE,
	          MAP_SHARED | MAP_POPULATE, r->fd, IORING_OFF_CQ_RING);
	r->sqes = mmap(NULL, p.sq_entries * sizeof(struct io_uring_sqe), PROT_READ | PROT_WRITE,
	               MAP_SHARED | MAP_POPULATE, r->fd, IORING_OFF_SQES);
	if (sq == MAP_FAILED || cq == MAP_FAILED || r->sqes == MAP_FAILED) {
		close(r->fd);
		return -ENOMEM;
	}
	r->entries = p.sq_entries;
	r->sq_head = (unsigned *)((char *)sq + p.sq_off.head);
	r->sq_tail = (unsigned *)((char *)sq + p.sq_off.tail);
	r->sq_mask = (unsigned *)((char *)sq + p.sq_off.ring_mask);
	r->sq_array = (unsigned *)((char *)sq + p.sq_off.array);
	r->cq_head = (unsigned *)((char *)cq + p.cq_off.head);
	r->cq_tail = (unsigned *)((char *)cq + p.cq_off.tail);
	r->cq_mask = (unsigned *)((char *)cq + p.cq_off.ring_mask);
	r->cqes = (struct io_uring_cqe *)((char *)cq + p.cq_off.cqes);
	return 0;
}

static struct io_uring_sqe *uring_sqe(struct uring *r)
{
	unsigned tail = *r->sq_tail + r->queued, head = __atomic_load_n(r->sq_head, __ATOMIC_ACQUIRE), i;
	if (tail - head >= r->entries)
		return NULL;
	i = tail & *r->sq_mask;
	memset(&r->sqes[i], 0, sizeof r->sqes[i]);
	r->sq_array[i] = i;
	r->queued++;
	return &r->sqes[i];
}

static int uring_submit(struct uring *r, unsigned wait)
{
	unsigned n = r->queued;
	long k;
	if (n == 0 && wait == 0)
		return 0;
	__atomic_store_n(r->sq_tail, *r->sq_tail + n, __ATOMIC_RELEASE);
	r->queued = 0;
	/* EINTR: nothing was submitted, and the same N go again. A signal can also end the wait after a submit: the
	   caller counts its completions, and waits again for the rest (uring_submit(r, rest) with none queued) */
	do
		k = syscall(__NR_io_uring_enter, r->fd, n, wait, wait ? IORING_ENTER_GETEVENTS : 0u, NULL, (size_t)0);
	while (k < 0 && errno == EINTR);
	return k < 0 ? -errno : 0;
}

#define URING_EACH_CQE(R, DATA, RES, BODY)                                                                         \
	do {                                                                                                           \
		unsigned head_ = *(R)->cq_head, tail_ = __atomic_load_n((R)->cq_tail, __ATOMIC_ACQUIRE);                \
		for (; head_ != tail_; head_++) {                                                                      \
			struct io_uring_cqe *c_ = &(R)->cqes[head_ & *(R)->cq_mask];                                       \
			uint64_t DATA = c_->user_data;                                                                     \
			int32_t RES = c_->res;                                                                             \
			BODY                                                                                               \
		}                                                                                                      \
		__atomic_store_n((R)->cq_head, head_, __ATOMIC_RELEASE);                                              \
	} while (0)

#elif defined(CTIL_URING_LIB)
#include <liburing.h>

struct uring {
	struct io_uring ring;
};

static int uring_open(struct uring *r, unsigned entries) { return io_uring_queue_init(entries, &r->ring, 0); }

static struct io_uring_sqe *uring_sqe(struct uring *r) { return io_uring_get_sqe(&r->ring); }

static int uring_submit(struct uring *r, unsigned wait)
{
	int k = wait ? io_uring_submit_and_wait(&r->ring, wait) : io_uring_submit(&r->ring);
	return k < 0 ? k : 0;
}

#define URING_EACH_CQE(R, DATA, RES, BODY)                                                                         \
	do {                                                                                                           \
		struct io_uring_cqe *c_;                                                                               \
		unsigned head_, seen_ = 0;                                                                             \
		io_uring_for_each_cqe(&(R)->ring, head_, c_) {                                                         \
			uint64_t DATA = c_->user_data;                                                                     \
			int32_t RES = c_->res;                                                                             \
			BODY seen_++;                                                                                      \
		}                                                                                                      \
		io_uring_cq_advance(&(R)->ring, seen_);                                                                \
	} while (0)
#endif

#endif
