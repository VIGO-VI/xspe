/* pcm.c - checks of the unix resolute's audio device host (tools/ctil/resolute/unix/pcmhost.h: alsa.c, pulse.c or
 * pipewire.c, chosen by the define CTIL_AUDIO_ALSA, _PULSE or _PIPEWIRE) with no kit.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 *   audio_<host> refuse DEV        DEV is no device of the host: the open is refused, with its reason
 *   audio_<host> probe DEV         what DEV grants (format, rate, period, buffer); no sound: never started
 *   audio_<host> play DEV MS PERIOD PERIODS
 *                                  MS milliseconds (at most 2000) of SILENCE through DEV, the ring read where it
 *                                  is, paced by the device as the kit is: the frames taken against the clock (the
 *                                  device paces: never faster than its rate), the latency measured (the ring's
 *                                  frames ahead of the host, and the host's own: its delay), then an underrun made
 *                                  on purpose (a pause past the ring and the device's buffer): it must be counted,
 *                                  and the host's place must stay behind the writer
 *
 * DEV "-" is the host's default. A device or server that is not there answers 77: ctest's SKIP_RETURN_CODE.
 * Nothing here plays a sound: every frame is zero.
 */
#define _XOPEN_SOURCE 700
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <time.h>

#include "pcmhost.h"

#ifndef PCM_HOST
#error "pcm.c: CTIL_AUDIO_ALSA, CTIL_AUDIO_PULSE or CTIL_AUDIO_PIPEWIRE"
#endif

static void sleep_us(unsigned long us)
{
	struct timespec ts = { (time_t)(us / 1000000u), (long)(us % 1000000u) * 1000 };
	nanosleep(&ts, NULL);
}

static double now_s(void)
{
	struct timespec ts;
	clock_gettime(CLOCK_MONOTONIC, &ts);
	return (double)ts.tv_sec + ts.tv_nsec / 1e9;
}

static const char *dev_of(const char *a)
{
	return strcmp(a, "-") ? a : NULL;
}

static int probe(const char *dev)
{
	pcm_out o;
	char line[320];
	if (PCM(open)(&o, dev_of(dev), 0, 0, 256, 8) != 0) {
		printf(PCM_HOST " %s: absent: %s: skipped\n", dev, o.why);
		return 77;
	}
	PCM(describe)(&o, line, sizeof line);
	printf(PCM_HOST " %s: granted %s\n", dev, line);
	PCM(close)(&o);
	return 0;
}

static int play(const char *dev, unsigned ms, unsigned period_frames, unsigned periods)
{
	pcm_out o;
	char line[320];
	uint64_t committed = 0, taken = 0, total, start_taken = 0;
	unsigned period, n = 0, lat_min = ~0u, lat_max = 0;
	double lat_sum = 0, dev_sum = 0, t0 = 0, t1;
	int dev_max = -1, dev_n = 0, fails = 0;
	if (ms > 2000)
		ms = 2000;
	if (PCM(open)(&o, dev_of(dev), 0, 0, period_frames, periods) != 0) {
		printf(PCM_HOST " %s: absent: %s: skipped\n", dev, o.why);
		return 77;
	}
	if (PCM(map)(&o, NULL) != 0) {
		printf("FAIL: the ring: %s\n", o.why);
		PCM(close)(&o);
		return 1;
	}
	PCM(describe)(&o, line, sizeof line);
	printf(PCM_HOST " %s: granted %s; the ring %u x %u frames\n", dev, line, o.frags, o.frag / o.bpf);
	period = o.frag;
	total = (uint64_t)ms * o.rate / 1000 * o.bpf;
	while (committed < total) {
		unsigned lat;
		int d;
		/* the mixer's wait: its next period is free when the host gave one ring back */
		if (committed + period > taken + o.bytes)
			taken = PCM(wait)(&o, committed + period - o.bytes, committed, 3000);
		memset((uint8_t *)(uintptr_t)o.ring + committed % o.bytes, 0, period);   /* the mixer's frames */
		committed += period;
		if (!o.started && committed >= o.bytes && PCM(start)(&o) != 0) {
			printf("FAIL: start: %s\n", o.why);
			PCM(close)(&o);
			return 1;
		}
		taken = PCM(taken)(&o, committed);
		if (taken > committed) {
			printf("FAIL: the host's place %llu passed the writer's %llu\n", (unsigned long long)taken,
			       (unsigned long long)committed);
			fails++;
		}
		if (o.stalled) {
			printf("FAIL: %s\n", o.why);
			fails++;
			break;
		}
		lat = (unsigned)((committed - taken) / o.bpf);
		d = PCM(delay)(&o);
		if (n == 8) {   /* past the start: the clock from here */
			t0 = now_s();
			start_taken = taken;
		}
		if (n >= 8) {
			lat_min = lat < lat_min ? lat : lat_min;
			lat_max = lat > lat_max ? lat : lat_max;
			lat_sum += lat;
			if (d >= 0) {
				dev_sum += d / (int)o.bpf;
				dev_max = d / (int)o.bpf > dev_max ? d / (int)o.bpf : dev_max;
				dev_n++;
			}
		}
		n++;
	}
	t1 = now_s();
	if (n > 9 && t1 > t0) {
		double fps = (double)(taken - start_taken) / o.bpf / (t1 - t0);
		printf("pace: %.0f frames a second taken for a rate of %u (%.3f)\n", fps, o.rate, fps / o.rate);
		/* the host paces: never much faster than the device (a null device with no clock aside) */
		if (fps > o.rate * 1.15) {
			printf("FAIL: the host took frames faster than its rate\n");
			fails++;
		}
		printf("latency: the ring's frames not yet the host's %u to %u, %.1f ms on average; the host's own "
		       "delay %.0f frames on average (%d at most): %.1f ms; in all %.1f ms\n", lat_min, lat_max,
		       1000.0 * lat_sum / (n - 8) / o.rate, dev_n ? dev_sum / dev_n : -1.0, dev_max,
		       dev_n ? 1000.0 * dev_sum / dev_n / o.rate : -1.0,
		       1000.0 * lat_sum / (n - 8) / o.rate + (dev_n ? 1000.0 * dev_sum / dev_n / o.rate : 0));
	}
	{
		/* an underrun on purpose: nothing given for twice the ring and the host's buffer */
		int before = PCM(driver_underruns)(&o), d = PCM(delay)(&o);
		double pause = 2.0 * ((double)(o.bytes / o.bpf) + (d > 0 ? d / (int)o.bpf : 0)) / o.rate + 0.1;
		sleep_us((unsigned long)(pause * 1e6));
		taken = PCM(taken)(&o, committed);
		printf("underrun on purpose: %d counted, the host's place %llu, the writer's %llu\n",
		       PCM(driver_underruns)(&o) - before, (unsigned long long)taken, (unsigned long long)committed);
		if (PCM(driver_underruns)(&o) == before || taken > committed) {
			printf("FAIL: the underrun was not counted, or the place passed the writer\n");
			fails++;
		}
	}
	printf("underruns: %d\n", PCM(driver_underruns)(&o));
	PCM(describe)(&o, line, sizeof line);
	printf("at the end: %s\n", line);
	PCM(close)(&o);
	return fails ? 1 : 0;
}

int main(int argc, char **argv)
{
	pcm_out o;
	if (argc >= 3 && !strcmp(argv[1], "refuse")) {
		if (PCM(open)(&o, argv[2], 0, 0, 256, 8) == 0) {
			printf("FAIL: %s was taken as a device of " PCM_HOST "\n", argv[2]);
			PCM(close)(&o);
			return 1;
		}
		printf("%s: refused: %s\n", argv[2], o.why);
		return 0;
	}
	if (argc >= 3 && !strcmp(argv[1], "probe"))
		return probe(argv[2]);
	if (argc >= 6 && !strcmp(argv[1], "play"))
		return play(argv[2], (unsigned)strtoul(argv[3], NULL, 10), (unsigned)strtoul(argv[4], NULL, 10),
			    (unsigned)strtoul(argv[5], NULL, 10));
	fprintf(stderr, "usage: audio_" PCM_HOST " refuse DEV | probe DEV | play DEV MS PERIOD PERIODS\n");
	return 2;
}
