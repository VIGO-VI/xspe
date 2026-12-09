/* pcmhost.h - the unix resolute's audio device host, chosen when the kit is built (XSPE_AUDIO_HOST,
 * cmake/switch.cmake; docs/audio.md, "Hosts"): one of oss.c, alsa.c, pulse.c, pipewire.c is compiled, and
 * PCM(name) is its function. No pointer to a function, no switch at run time: the build has one host.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Each host gives the same functions over its own structure, whose common fields are
 *
 *   rate, fmt (a PCM_FMT_), bpf (bytes a frame), frag (a period's bytes), frags (the ring's periods), bytes (the
 *   ring's), mapped (1: the host plays the ring where it is), started, stalled, underruns, why[]
 *
 * and the calls (oss.h says each one's contract; the others keep it):
 *
 *   open(o, dev, fmt, rate, period, periods)    the device, configured; the ring granted
 *   set_rate(o, rate)                           the ring at another rate (KIT_AUDIO_MIX=os) before the map
 *   map(o, at)                                  the ring at AT is played where it is (OSS, ALSA's hw: the device's
 *                                               buffer mapped over it; the servers: read in place)
 *   remap(o, at)                                after a state load mapped guest memory again
 *   start(o), taken(o, committed), wait(o, want, committed, timeout_ms)
 *   write(o, p, n)                              not mapped: N bytes given, blocking (the device paces)
 *   delay(o)                                    the bytes the device and its server still hold, -1
 *   driver_underruns(o), describe(o, s, n), close(o)
 *
 * The test programs (tests/audio) build a host's file alone with the same define.
 */
#ifndef XSPE_PCMHOST_H
#define XSPE_PCMHOST_H

#if defined(CTIL_AUDIO_OSS)
#include "oss.h"
#define PCM(f) oss_##f
#define PCM_HOST "oss"
#define PCM_WRITTEN_INTO "the kernel"
typedef struct oss_out pcm_out;
#elif defined(CTIL_AUDIO_ALSA)
#include "alsa.h"
#define PCM(f) alsa_##f
#define PCM_HOST "alsa"
#define PCM_WRITTEN_INTO "ALSA's buffer"
typedef struct alsa_out pcm_out;
#elif defined(CTIL_AUDIO_PULSE)
#include "pulse.h"
#define PCM(f) pulse_##f
#define PCM_HOST "pulse"
#define PCM_WRITTEN_INTO "the server's memory"
typedef struct pulse_out pcm_out;
#elif defined(CTIL_AUDIO_PIPEWIRE)
#include "pipewire.h"
#define PCM(f) pwo_##f
#define PCM_HOST "pipewire"
#define PCM_WRITTEN_INTO "the stream's buffer"
typedef struct pwo_out pcm_out;
#endif

#ifdef PCM_HOST
#define CTIL_AUDIO_DEVICE 1     /* a device host is in the build */
#endif

#endif
