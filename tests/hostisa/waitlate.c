/* waitlate.c - the lateness of a deadline wait by kevent, poll and select (the wait tables's :late, :p99).
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * waitlate [N]: N waits (default 1000) of 4.7 ms each with an idle pipe's fd watched, as the run loop's deadline
 * wait does; for each way the median and the 99th percentile of how late the wake is past the deadline, ns.
 * cc -O2 -o waitlate waitlate.c (kevent where <sys/event.h> is). */
#include <poll.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <sys/select.h>
#include <time.h>
#include <unistd.h>
#if defined(__FreeBSD__) || defined(__APPLE__) || defined(__NetBSD__) || defined(__OpenBSD__) || defined(__DragonFly__)
#include <sys/event.h>
#define HAVE_KEVENT 1
#endif

static uint64_t now(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (uint64_t)ts.tv_sec * 1000000000ull + (uint64_t)ts.tv_nsec;
}

static int cmp(const void *a, const void *b)
{
	uint64_t x = *(const uint64_t *)a, y = *(const uint64_t *)b;
	return x < y ? -1 : x > y;
}

int main(int argc, char **argv)
{
	int n = argc > 1 ? atoi(argv[1]) : 1000, fds[2], way, i;
	static const char *const names[3] = { "kevent", "poll", "select" };
	uint64_t *late = malloc(sizeof *late * (size_t)n);
	if (pipe(fds))
		return 1;
	for (way = 0; way < 3; way++) {
#ifndef HAVE_KEVENT
		if (way == 0)
			continue;
#else
		int kq = kqueue();
		struct kevent ch;
		EV_SET(&ch, fds[0], EVFILT_READ, EV_ADD, 0, 0, 0);
		kevent(kq, &ch, 1, NULL, 0, NULL);
#endif
		for (i = 0; i < n; i++) {
			uint64_t dl = now() + 4700000ull, t;
			for (;;) {
				uint64_t d;
				t = now();
				if (t >= dl)
					break;
				d = dl - t;
				/* the kernel's allowed deviation (FreeBSD 5 %): ask 1/16 less and wait the rest again */
				if (d > 200000ull)
					d -= d / 16;
				if (way == 0) {
#ifdef HAVE_KEVENT
					struct kevent ev;
					struct timespec ts = { (time_t)(d / 1000000000ull), (long)(d % 1000000000ull) };
					kevent(kq, NULL, 0, &ev, 1, &ts);
#endif
				} else if (way == 1) {
					struct pollfd p = { fds[0], POLLIN, 0 };
					if (d >= 1000000ull)
						poll(&p, 1, (int)(d / 1000000ull));
					else {
						struct timespec ts = { 0, (long)d };
						nanosleep(&ts, NULL);
					}
				} else {
					fd_set rd;
					struct timeval tv = { (time_t)(d / 1000000000ull), (suseconds_t)((d % 1000000000ull) / 1000u) };
					FD_ZERO(&rd);
					FD_SET(fds[0], &rd);
					select(fds[0] + 1, &rd, NULL, NULL, &tv);
				}
			}
			late[i] = t - dl;
		}
		qsort(late, (size_t)n, sizeof *late, cmp);
		printf("%s: late median %llu ns, p99 %llu ns (%d waits of 4.7 ms)\n", names[way],
		       (unsigned long long)late[n / 2], (unsigned long long)late[(n * 99) / 100], n);
	}
	return 0;
}
