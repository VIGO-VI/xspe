/* audstore.h - tests/lower/audstore.lisp's host that keeps the audio state's ring itself (audio-store, as
 * the win32 resolute's ASIO host: win32.h): its HOST-AUDIO-BEGIN and HOST-AUDIO-STORE, inline, in place of unix.h's, and the test's own
 * host functions that read what it was given. Force-included before the generated C, so it includes nothing. */
/* SPDX-License-Identifier: GPL-3.0-or-later */
#define CTIL_AUDIO_STORE 1
#define AUDSTORE_CAT_(a, b) a##_##b
#define AUDSTORE_CAT(a, b) AUDSTORE_CAT_(a, b)
static unsigned int audstore_hash = 2166136261u, audstore_n, audstore_order, audstore_next, audstore_begins;
static inline void AUDSTORE_CAT(CTIL_PREFIX, host_audio_begin)(unsigned int at, unsigned int frames)
{
	(void)at;
	(void)frames;
	audstore_next = 0;
	audstore_begins++;
}
static inline void AUDSTORE_CAT(CTIL_PREFIX, host_audio_store)(unsigned int i, int l, int r)
{
	unsigned int b[4], k;
	if (i != audstore_next)
		audstore_order++;
	audstore_next = i + 1;
	b[0] = (unsigned int)l & 0xFF;
	b[1] = ((unsigned int)l >> 8) & 0xFF;
	b[2] = (unsigned int)r & 0xFF;
	b[3] = ((unsigned int)r >> 8) & 0xFF;
	for (k = 0; k < 4; k++)
		audstore_hash = (audstore_hash ^ b[k]) * 16777619u;
	audstore_n++;
}
static inline unsigned int AUDSTORE_CAT(CTIL_PREFIX, host_test_store_hash)(void) { return audstore_hash; }
static inline unsigned int AUDSTORE_CAT(CTIL_PREFIX, host_test_store_count)(void) { return audstore_n; }
static inline unsigned int AUDSTORE_CAT(CTIL_PREFIX, host_test_store_order)(void) { return audstore_order; }
static inline unsigned int AUDSTORE_CAT(CTIL_PREFIX, host_test_store_begins)(void) { return audstore_begins; }
