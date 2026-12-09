/* asio.c - the win32 resolute's ASIO audio host: the audio state's ring is the driver's double buffers
 * (docs/audio.md, "Hosts").
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * ASIO 2 [ASIO-SDK] hosted in plain C, through COM with no SDK class: the drivers are the keys of
 * HKEY_LOCAL_MACHINE\SOFTWARE\ASIO, each naming its CLSID; one is created with CoCreateInstance, its CLSID given as
 * both the class and the interface (the ASIO convention: a driver answers its own CLSID as IASIO's IID), and called
 * through IASIO's vtable (asio.h). init, getChannels, the rate (canSampleRate and setSampleRate, or the driver's
 * own), getBufferSize, getChannelInfo for the format of the first two outputs, createBuffers on those two, then
 * outputReady once to learn whether the driver takes it, and getLatencies.
 *
 * The mixer writes each frame into the driver's buffer in the driver's format (asio_store, inline in the kit),
 * one buffer a channel: no ring of ours and no copy. The driver's thread only counts its buffer switches and wakes
 * the writer; everything else (the requests the driver sends by asioMessage, a reset among them) is taken on the
 * writer's thread at its next commit or wait. The writer is paced by the switches: it fills a period when the
 * driver has asked for its half, and waits otherwise.
 *
 * Built only with XSPE_AUDIO_HOST=asio (CTIL_AUDIO_ASIO), on Windows.
 */
#include "asio.h"

#include <objbase.h>
#include <stdio.h>
#include <string.h>

/* the one output the callbacks speak of (ASIO's callbacks carry no context: one driver a process) */
static struct asio_out *asio_cur;

static int asio_fail(struct asio_out *o, const char *what, asio_error e)
{
	char msg[124] = "";
	if (o->drv)
		o->drv->v->get_error_message(o->drv, msg);
	snprintf(o->why, sizeof o->why, "%s: %ld%s%s", what, (long)e, msg[0] ? ": " : "", msg);
	return -1;
}

const char *asio_type_name(asio_long type)
{
	static const char *const lsb[] = { "Int16LSB", "Int24LSB", "Int32LSB", "Float32LSB", "Float64LSB", NULL, NULL,
					   NULL, "Int32LSB16", "Int32LSB18", "Int32LSB20", "Int32LSB24" };
	static const char *const msb[] = { "Int16MSB", "Int24MSB", "Int32MSB", "Float32MSB", "Float64MSB", NULL, NULL,
					   NULL, "Int32MSB16", "Int32MSB18", "Int32MSB20", "Int32MSB24" };
	if (type >= 16 && type < 28 && lsb[type - 16])
		return lsb[type - 16];
	if (type >= 0 && type < 12 && msb[type])
		return msb[type];
	if (type == 32 || type == 33 || type == 40)
		return "DSD";
	return "unknown";
}

static int asio_type_taken(asio_long type)
{
	return (type >= ASIOST_INT16LSB && type <= ASIOST_FLOAT64LSB) ||
	       (type >= ASIOST_INT32LSB16 && type <= ASIOST_INT32LSB24);
}

int asio_list(struct asio_driver *list, int max)
{
	HKEY root;
	DWORD i;
	int n = 0;
	char key[128];
	if (RegOpenKeyExA(HKEY_LOCAL_MACHINE, "SOFTWARE\\ASIO", 0, KEY_READ, &root) != ERROR_SUCCESS)
		return 0;
	for (i = 0;; i++) {
		DWORD kn = sizeof key;
		HKEY sub;
		char clsid[64];
		WCHAR wide[64];
		DWORD cn = sizeof clsid, type = 0;
		CLSID id;
		if (RegEnumKeyExA(root, i, key, &kn, NULL, NULL, NULL, NULL) != ERROR_SUCCESS)
			break;
		if (RegOpenKeyExA(root, key, 0, KEY_READ, &sub) != ERROR_SUCCESS)
			continue;
		if (RegQueryValueExA(sub, "CLSID", NULL, &type, (BYTE *)clsid, &cn) == ERROR_SUCCESS && type == REG_SZ &&
		    cn < sizeof clsid) {
			clsid[cn] = 0;
			if (MultiByteToWideChar(CP_ACP, 0, clsid, -1, wide, 64) > 0 && CLSIDFromString(wide, &id) == NOERROR) {
				if (n < max) {
					snprintf(list[n].name, sizeof list[n].name, "%s", key);
					list[n].clsid = id;
				}
				n++;
			}
		}
		RegCloseKey(sub);
	}
	RegCloseKey(root);
	return n;
}

/* ---- the callbacks: the driver's thread ---- */

static void asio_switch(asio_long index)
{
	struct asio_out *o = asio_cur;
	uint64_t s;
	if (!o)
		return;
	s = __atomic_load_n(&o->switches, __ATOMIC_RELAXED) + 1;
	if ((uint64_t)index != ((s - 1) & 1))
		InterlockedIncrement(&o->parity);
	/* release: the writer that sees the count sees the switch */
	__atomic_store_n(&o->switches, s, __ATOMIC_RELEASE);
	SetEvent(o->ev);
}

static void asio_cb_switch(asio_long index, asio_bool direct)
{
	(void)direct;
	asio_switch(index);
}

static asio_time *asio_cb_switch_time(asio_time *params, asio_long index, asio_bool direct)
{
	(void)params;
	(void)direct;
	if (asio_cur)
		InterlockedExchange(&asio_cur->timeinfo, 1);
	asio_switch(index);
	return NULL;    /* as the SDK's host sample: nothing given back */
}

static void asio_cb_rate(double rate)
{
	(void)rate;     /* asked again (getSampleRate) on the writer's thread */
	if (asio_cur)
		InterlockedOr(&asio_cur->flags, ASIO_F_RATE);
}

static asio_long asio_cb_message(asio_long selector, asio_long value, void *message, double *opt)
{
	struct asio_out *o = asio_cur;
	(void)message;
	(void)opt;
	switch (selector) {
	case kAsioSelectorSupported:
		return value == kAsioEngineVersion || value == kAsioResetRequest || value == kAsioResyncRequest ||
		       value == kAsioLatenciesChanged || value == kAsioSupportsTimeInfo || value == kAsioOverload ||
		       value == kAsioBufferSizeChange;
	case kAsioEngineVersion:
		return 2;
	case kAsioResetRequest:         /* closed and opened again, on the writer's thread */
		if (o)
			InterlockedOr(&o->flags, ASIO_F_RESET);
		return 1;
	case kAsioBufferSizeChange:     /* the ring's size is the mixer's for the run: 0 asks the driver for a reset */
		return 0;
	case kAsioResyncRequest:
		if (o)
			InterlockedOr(&o->flags, ASIO_F_RESYNC);
		return 1;
	case kAsioLatenciesChanged:
		if (o)
			InterlockedOr(&o->flags, ASIO_F_LATENCY);
		return 1;
	case kAsioSupportsTimeInfo:     /* bufferSwitchTimeInfo, which is bufferSwitch here */
		return 1;
	case kAsioOverload:
		if (o)
			InterlockedIncrement(&o->overloads);
		return 1;
	default:
		return 0;
	}
}

static asio_callbacks asio_cbs = { asio_cb_switch, asio_cb_rate, asio_cb_message, asio_cb_switch_time };

/* ---- the writer's thread ---- */

/* the buffer size: PERIOD within the driver's minimum and maximum, on its granularity (-1: powers of two) */
static asio_long asio_size(const struct asio_out *o, unsigned period)
{
	asio_long want = period ? (asio_long)period : o->preferred, s;
	if (want < o->min)
		want = o->min;
	if (want > o->max)
		want = o->max;
	if (o->granularity == -1) {
		for (s = o->min; s < want && s * 2 <= o->max; s *= 2)
			;
		return s;
	}
	if (o->granularity > 0)
		return o->min + (want - o->min) / o->granularity * o->granularity;
	return want;
}

static void asio_target(struct asio_out *o)
{
	uint64_t r = o->commits + o->skew;
	unsigned c;
	for (c = 0; c < o->chans; c++)
		o->ring->cur[c] = o->bi[c].buffers[(r + 1) & 1];
}

static int asio_create(struct asio_out *o, unsigned rate, unsigned period)
{
	asio_error e;
	unsigned c, half;
	double now = 0;
	void *p = NULL;
	HRESULT hr = CoCreateInstance(&o->driver.clsid, NULL, CLSCTX_INPROC_SERVER, &o->driver.clsid, &p);
	if (FAILED(hr) || !p) {
		snprintf(o->why, sizeof o->why, "%s: CoCreateInstance: 0x%08lx", o->driver.name, (unsigned long)hr);
		return -1;
	}
	o->drv = (asio_iface *)p;
	if (!o->drv->v->init(o->drv, GetDesktopWindow()))
		return asio_fail(o, "init", 0);
	o->drv->v->get_driver_name(o->drv, o->name);
	o->name[sizeof o->name - 1] = 0;
	o->version = o->drv->v->get_driver_version(o->drv);
	if ((e = o->drv->v->get_channels(o->drv, &o->inputs, &o->outputs)) != ASE_OK)
		return asio_fail(o, "getChannels", e);
	if (o->outputs < 1) {
		snprintf(o->why, sizeof o->why, "%s: no output channel", o->driver.name);
		return -1;
	}
	o->chans = o->outputs >= 2 ? 2 : 1;
	/* the rate: the one asked when the driver takes it, else the driver's own */
	if (rate && o->drv->v->can_sample_rate(o->drv, (double)rate) == ASE_OK &&
	    o->drv->v->set_sample_rate(o->drv, (double)rate) == ASE_OK)
		o->rate = rate;
	else if (o->drv->v->get_sample_rate(o->drv, &now) == ASE_OK && now >= 8000 && now <= 384000)
		o->rate = now;
	else if (o->drv->v->set_sample_rate(o->drv, 48000.0) == ASE_OK)
		o->rate = 48000;
	else if (o->drv->v->set_sample_rate(o->drv, 44100.0) == ASE_OK)
		o->rate = 44100;
	else {
		snprintf(o->why, sizeof o->why, "%s: no sample rate known or taken", o->driver.name);
		return -1;
	}
	if ((e = o->drv->v->get_buffer_size(o->drv, &o->min, &o->max, &o->preferred, &o->granularity)) != ASE_OK)
		return asio_fail(o, "getBufferSize", e);
	o->size = asio_size(o, period);
	if (o->size < 1 || o->size > 65536) {
		snprintf(o->why, sizeof o->why, "%s: a buffer size of %ld", o->driver.name, (long)o->size);
		return -1;
	}
	for (c = 0; c < o->chans; c++) {
		asio_channel_info ci;
		memset(&ci, 0, sizeof ci);
		ci.channel = (asio_long)c;
		ci.is_input = 0;
		if ((e = o->drv->v->get_channel_info(o->drv, &ci)) != ASE_OK)
			return asio_fail(o, "getChannelInfo", e);
		if (!asio_type_taken(ci.type)) {
			snprintf(o->why, sizeof o->why, "%s: output %u's samples are %s (%ld), which the host does not write",
				 o->driver.name, c, asio_type_name(ci.type), (long)ci.type);
			return -1;
		}
		o->type[c] = ci.type;
		o->bi[c].is_input = 0;
		o->bi[c].channel_num = (asio_long)c;
		o->bi[c].buffers[0] = o->bi[c].buffers[1] = NULL;
	}
	o->ring->chans = o->chans;
	o->ring->type[0] = o->type[0];
	o->ring->type[1] = o->type[o->chans - 1];
	asio_cur = o;
	if ((e = o->drv->v->create_buffers(o->drv, o->bi, (asio_long)o->chans, o->size, &asio_cbs)) != ASE_OK)
		return asio_fail(o, "createBuffers", e);
	for (c = 0; c < o->chans; c++) {
		static const unsigned char width[] = { 2, 3, 4, 4, 8, 0, 0, 0, 4, 4, 4, 4 };
		for (half = 0; half < 2; half++) {
			if (!o->bi[c].buffers[half]) {
				snprintf(o->why, sizeof o->why, "%s: createBuffers gave no buffer", o->driver.name);
				return -1;
			}
			memset(o->bi[c].buffers[half], 0, (size_t)o->size * width[o->type[c] - 16]);
		}
	}
	/* outputReady before start: ASE_OK when the driver takes it (the SDK's way to ask) */
	o->output_ready = o->drv->v->output_ready(o->drv) == ASE_OK;
	if (o->drv->v->get_latencies(o->drv, &o->in_latency, &o->out_latency) != ASE_OK)
		o->in_latency = o->out_latency = -1;
	asio_target(o);
	return 0;
}

static void asio_release(struct asio_out *o)
{
	if (!o->drv)
		return;
	if (o->started)
		o->drv->v->stop(o->drv);
	o->started = 0;
	o->drv->v->dispose_buffers(o->drv);
	o->drv->v->release(o->drv);
	o->drv = NULL;
}

int asio_open(struct asio_out *o, const char *name, unsigned rate, unsigned period)
{
	struct asio_driver list[32];
	int n, i, at = -1;
	HRESULT hr = CoInitialize(NULL);
	if (FAILED(hr) && hr != RPC_E_CHANGED_MODE) {
		snprintf(o->why, sizeof o->why, "CoInitialize: 0x%08lx", (unsigned long)hr);
		return -1;
	}
	n = asio_list(list, 32);
	if (n > 32)
		n = 32;
	if (n == 0) {
		snprintf(o->why, sizeof o->why, "no ASIO driver is registered (HKEY_LOCAL_MACHINE\\SOFTWARE\\ASIO)");
		return -1;
	}
	for (i = 0; i < n && at < 0; i++)
		if (!name || !*name || _stricmp(name, list[i].name) == 0)
			at = i;
	if (at < 0) {
		size_t k = (size_t)snprintf(o->why, sizeof o->why, "no ASIO driver named \"%s\"; there are:", name);
		for (i = 0; i < n && k < sizeof o->why; i++)
			k += (size_t)snprintf(o->why + k, sizeof o->why - k, "%s \"%s\"", i ? "," : "", list[i].name);
		return -1;
	}
	o->driver = list[at];
	if (!o->ring)
		o->ring = &o->own;
	o->ev = CreateEventA(NULL, FALSE, FALSE, NULL);
	if (asio_create(o, rate, period) != 0) {
		asio_release(o);
		return -1;
	}
	return 0;
}

uint64_t asio_given(struct asio_out *o)
{
	uint64_t s = __atomic_load_n(&o->switches, __ATOMIC_ACQUIRE), r = s - o->skew;
	if (o->stalled || !o->drv)
		return o->commits;
	return r < o->commits ? r : o->commits;
}

/* the driver asked for a reset: released and created again as before (the ring's size and rate are the mixer's for
 * the run: a driver that now gives others stops the audio) */
static void asio_reset(struct asio_out *o, char *s, size_t n)
{
	asio_long size = o->size, chans = (asio_long)o->chans;
	double rate = o->rate;
	asio_release(o);
	__atomic_store_n(&o->switches, 0, __ATOMIC_RELEASE);
	o->skew = (uint64_t)0 - o->commits;     /* the next period is request 0 again: the half filled before start */
	if (asio_create(o, (unsigned)rate, (unsigned)size) != 0 || o->size != size || o->rate != rate ||
	    (asio_long)o->chans != chans) {
		if (o->drv && o->size && o->rate > 0 && (o->size != size || o->rate != rate || (asio_long)o->chans != chans))
			snprintf(o->why, sizeof o->why, "%s: after its reset the driver gives %ld frames at %.0f Hz on %u "
				 "outputs", o->driver.name, (long)o->size, o->rate, o->chans);
		asio_release(o);
		o->stalled = 1;
		snprintf(s, n, "the driver asked for a reset; it did not come back as before (%s): the audio stops", o->why);
		return;
	}
	snprintf(s, n, "the driver asked for a reset: opened again");
}

void asio_poll(struct asio_out *o, char *s, size_t n)
{
	LONG f = InterlockedExchange(&o->flags, 0);
	s[0] = 0;
	if (!f || !o->drv)
		return;
	if (f & ASIO_F_RESET) {
		asio_reset(o, s, n);
		return;
	}
	if (f & ASIO_F_RESYNC) {
		uint64_t sw = __atomic_load_n(&o->switches, __ATOMIC_ACQUIRE);
		if (sw - o->skew > o->commits) {
			o->skew = sw - o->commits;
			asio_target(o);
		}
		snprintf(s, n, "the driver asked for a resync: the next period goes to its latest buffer");
	}
	if (f & ASIO_F_LATENCY) {
		o->drv->v->get_latencies(o->drv, &o->in_latency, &o->out_latency);
		snprintf(s, n, "the driver's latencies changed: output %ld frames", (long)o->out_latency);
	}
	if (f & ASIO_F_RATE) {
		double now = 0;
		o->drv->v->get_sample_rate(o->drv, &now);
		if (now != o->rate)
			snprintf(s, n, "the driver's rate changed to %.0f Hz; the ring is still made at %.0f Hz", now, o->rate);
	}
}

uint64_t asio_commit(struct asio_out *o)
{
	uint64_t r = o->commits + o->skew, s;
	if (!o->drv || o->stalled) {
		o->commits++;
		return o->commits;
	}
	o->commits++;
	/* the writer's stores before what the driver reads */
	__atomic_thread_fence(__ATOMIC_RELEASE);
	s = __atomic_load_n(&o->switches, __ATOMIC_ACQUIRE);
	if (!o->started) {
		asio_error e = o->drv->v->start(o->drv);
		if (e != ASE_OK) {
			asio_fail(o, "start", e);
			o->stalled = 1;
			return o->commits;
		}
		o->started = 1;
	} else if (s > r) {
		/* the half's switch came before the period was complete: it sounded as it was. The next period goes to the
		   latest request, whose half sounds from the next switch */
		o->underruns++;
		o->skew = s - o->commits;
	} else if (o->output_ready) {
		o->drv->v->output_ready(o->drv);
	}
	asio_target(o);
	return asio_given(o);
}

uint64_t asio_wait(struct asio_out *o, uint64_t want, unsigned timeout_ms)
{
	DWORD idle = 0;
	uint64_t g, seen = __atomic_load_n(&o->switches, __ATOMIC_ACQUIRE);
	while ((g = asio_given(o)) < want && !o->stalled) {
		uint64_t now;
		if (WaitForSingleObject(o->ev, 20) == WAIT_TIMEOUT)
			idle += 20;
		now = __atomic_load_n(&o->switches, __ATOMIC_ACQUIRE);
		if (now != seen)
			seen = now, idle = 0;
		else if (idle >= timeout_ms) {
			snprintf(o->why, sizeof o->why, "%s: no buffer switch for %u ms", o->driver.name, timeout_ms);
			o->stalled = 1;
		}
	}
	return asio_given(o);
}

void asio_describe(const struct asio_out *o, char *s, size_t n)
{
	double ms = o->rate > 0 && o->out_latency >= 0 ? 1000.0 * o->out_latency / o->rate : -1;
	snprintf(s, n, "\"%s\" (%s, version %ld): %u of %ld outputs, %s, %.0f Hz, buffers of %ld frames (%ld to %ld, "
		 "preferred %ld, granularity %ld), output latency %ld frames (%.1f ms)%s",
		 o->driver.name, o->name, (long)o->version, o->chans, (long)o->outputs, asio_type_name(o->type[0]), o->rate,
		 (long)o->size, (long)o->min, (long)o->max, (long)o->preferred, (long)o->granularity, (long)o->out_latency,
		 ms, o->output_ready ? ", outputReady" : "");
}

void asio_close(struct asio_out *o)
{
	asio_release(o);
	if (asio_cur == o)
		asio_cur = NULL;
	if (o->ev)
		CloseHandle(o->ev);
	o->ev = NULL;
}
