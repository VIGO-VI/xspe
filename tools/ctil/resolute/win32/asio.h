/* asio.h - the win32 resolute's ASIO audio host (asio.c): a driver found in the registry, created by COM, its
 * double buffers the audio state's ring, the machine paced by its buffer switches.
 * SPDX-License-Identifier: GPL-3.0-or-later
 *
 * Plain C, no SDK file: the interface's facts are taken from the Steinberg ASIO SDK 2.3.4 (2025-10-15),
 * common/iasiodrv.h (IASIO's methods, in their order) and common/asio.h (the structures, the sample types, the
 * error codes, the callbacks and the asioMessage selectors), [ASIO-SDK] in docs/refs.md, and written here as our
 * own declarations. The SDK's files are not copied in: see docs/audio.md, "ASIO", for why.
 *
 * The calling conventions. IASIO's own methods are C++ virtual functions declared without STDMETHODCALLTYPE: on
 * 32-bit x86 a driver built by MSVC takes them as __thiscall (THIS in ECX, the arguments on the stack, the callee
 * pops), while IUnknown's three are __stdcall. On x86-64 Windows there is one convention, THIS the first argument.
 * clang and gcc spell thiscall as an attribute on a function pointer type (ASIO_THISCALL): no shim with them; MSVC's C
 * has no thiscall pointer, and would need a thunk of a few instructions a method. The callbacks the host gives
 * (ASIOCallbacks) are plain C functions (cdecl). Windows' long is 32 bits on both (LLP64): asio_long.
 *
 * No kit header here: tests/audio/asio.c builds asio.c alone (and tests/audio/asiostub.c is a driver of ours).
 */
#ifndef XSPE_ASIO_H
#define XSPE_ASIO_H

#define WIN32_LEAN_AND_MEAN
#include <windows.h>
#include <stdint.h>

#include "asioput.h"

#if defined(__i386__)
#define ASIO_THISCALL __attribute__((thiscall))
#define ASIO_STDCALL __attribute__((stdcall))
#else
#define ASIO_THISCALL
#define ASIO_STDCALL
#endif

typedef int32_t asio_long;      /* Windows' long */
typedef asio_long asio_bool;    /* ASIOBool: ASIOTrue 1, ASIOFalse 0 */
typedef asio_long asio_error;   /* ASIOError */

/* ASIOError (asio.h) */
#define ASE_OK 0
#define ASE_SUCCESS 0x3f4847a0  /* a future() selector's success */
#define ASE_NotPresent (-1000)
#define ASE_HWMalfunction (-999)
#define ASE_InvalidParameter (-998)
#define ASE_InvalidMode (-997)
#define ASE_SPNotAdvancing (-996)
#define ASE_NoClock (-995)
#define ASE_NoMemory (-994)

/* asioMessage's selectors (asio.h) */
enum {
	kAsioSelectorSupported = 1, kAsioEngineVersion, kAsioResetRequest, kAsioBufferSizeChange, kAsioResyncRequest,
	kAsioLatenciesChanged, kAsioSupportsTimeInfo, kAsioSupportsTimeCode, kAsioMMCCommand, kAsioSupportsInputMonitor,
	kAsioSupportsInputGain, kAsioSupportsInputMeter, kAsioSupportsOutputGain, kAsioSupportsOutputMeter, kAsioOverload
};

/* the SDK's structures are 4-byte packed with MSVC (asio.h: #pragma pack(push,4)); these keep that */
#pragma pack(push, 4)
typedef struct asio_channel_info {      /* ASIOChannelInfo */
	asio_long channel;              /* in: the channel's index */
	asio_bool is_input;             /* in */
	asio_bool is_active;            /* out */
	asio_long channel_group;        /* out */
	asio_long type;                 /* out: an ASIOST_ */
	char name[32];                  /* out */
} asio_channel_info;

typedef struct asio_buffer_info {       /* ASIOBufferInfo */
	asio_bool is_input;             /* in */
	asio_long channel_num;          /* in */
	void *buffers[2];               /* out: the double buffer's halves A (0) and B (1) */
} asio_buffer_info;

typedef struct asio_time {              /* ASIOTime: passed through, never read */
	asio_long reserved[4];
	double speed;                   /* AsioTimeInfo */
	uint32_t system_time[2];
	uint32_t sample_position[2];
	double sample_rate;
	uint32_t flags;
	char reserved2[12];
	double tc_speed;                /* ASIOTimeCode */
	uint32_t tc_samples[2];
	uint32_t tc_flags;
	char future[64];
} asio_time;

typedef struct asio_callbacks {         /* ASIOCallbacks, in its order */
	void (*buffer_switch)(asio_long index, asio_bool direct);
	void (*sample_rate_did_change)(double rate);
	asio_long (*asio_message)(asio_long selector, asio_long value, void *message, double *opt);
	asio_time *(*buffer_switch_time_info)(asio_time *params, asio_long index, asio_bool direct);
} asio_callbacks;
#pragma pack(pop)

/* IASIO (iasiodrv.h): IUnknown's three, then the driver's, in the vtable's order */
typedef struct asio_iface asio_iface;
typedef struct asio_vtbl {
	HRESULT (ASIO_STDCALL *query_interface)(asio_iface *self, const GUID *iid, void **out);
	ULONG (ASIO_STDCALL *add_ref)(asio_iface *self);
	ULONG (ASIO_STDCALL *release)(asio_iface *self);
	asio_bool (ASIO_THISCALL *init)(asio_iface *self, void *sys_handle);
	void (ASIO_THISCALL *get_driver_name)(asio_iface *self, char *name);            /* 32 bytes */
	asio_long (ASIO_THISCALL *get_driver_version)(asio_iface *self);
	void (ASIO_THISCALL *get_error_message)(asio_iface *self, char *s);             /* 124 bytes */
	asio_error (ASIO_THISCALL *start)(asio_iface *self);
	asio_error (ASIO_THISCALL *stop)(asio_iface *self);
	asio_error (ASIO_THISCALL *get_channels)(asio_iface *self, asio_long *inputs, asio_long *outputs);
	asio_error (ASIO_THISCALL *get_latencies)(asio_iface *self, asio_long *input, asio_long *output);
	asio_error (ASIO_THISCALL *get_buffer_size)(asio_iface *self, asio_long *min, asio_long *max, asio_long *preferred,
						    asio_long *granularity);
	asio_error (ASIO_THISCALL *can_sample_rate)(asio_iface *self, double rate);
	asio_error (ASIO_THISCALL *get_sample_rate)(asio_iface *self, double *rate);
	asio_error (ASIO_THISCALL *set_sample_rate)(asio_iface *self, double rate);
	asio_error (ASIO_THISCALL *get_clock_sources)(asio_iface *self, void *clocks, asio_long *n);
	asio_error (ASIO_THISCALL *set_clock_source)(asio_iface *self, asio_long reference);
	asio_error (ASIO_THISCALL *get_sample_position)(asio_iface *self, void *pos, void *stamp);
	asio_error (ASIO_THISCALL *get_channel_info)(asio_iface *self, asio_channel_info *info);
	asio_error (ASIO_THISCALL *create_buffers)(asio_iface *self, asio_buffer_info *infos, asio_long n,
						   asio_long size, asio_callbacks *callbacks);
	asio_error (ASIO_THISCALL *dispose_buffers)(asio_iface *self);
	asio_error (ASIO_THISCALL *control_panel)(asio_iface *self);
	asio_error (ASIO_THISCALL *future)(asio_iface *self, asio_long selector, void *opt);
	asio_error (ASIO_THISCALL *output_ready)(asio_iface *self);
} asio_vtbl;
struct asio_iface {
	const asio_vtbl *v;
};

/* a driver in HKEY_LOCAL_MACHINE\SOFTWARE\ASIO: its key's name, and the CLSID it names */
struct asio_driver {
	char name[128];
	CLSID clsid;
};

/* The output. The ring the mixer sees is one period (the buffer size, B frames): the period it fills, which the
 * host puts into the half the driver asked for. Period k goes to request k + skew: request 0 is the half B (1) that
 * the host fills before start(), as the SDK's scheme has it, and request r >= 1 is the r-th buffer switch, whose
 * half is (r - 1) & 1 (the first is 0, then they alternate). A request's half sounds from the next switch, so a
 * period committed after that is late (an underrun): the next period then goes to the latest request. */
struct asio_out {
	asio_iface *drv;                /* NULL: closed */
	struct asio_driver driver;
	char name[32];                  /* getDriverName */
	asio_long version;              /* getDriverVersion */
	asio_long inputs, outputs;      /* getChannels */
	asio_long size;                 /* the buffer size granted: B */
	asio_long min, max, preferred, granularity;
	double rate;
	asio_long in_latency, out_latency;      /* getLatencies, frames */
	unsigned chans;                 /* output channels used: 2, or 1 (a mono device: (L + R) / 2, floored) */
	asio_long type[2];              /* each channel's ASIOST_ */
	asio_buffer_info bi[2];
	struct asio_ring *ring;         /* where the writer stores: the caller's (set before asio_open), else own */
	struct asio_ring own;
	int output_ready;               /* outputReady() said ASE_OK before start: called at each period's end */
	int started, stalled;
	uint64_t commits;               /* periods committed */
	uint64_t skew;                  /* the request of period k is k + skew */
	volatile uint64_t switches;     /* buffer switches since start (the driver's thread writes) */
	volatile LONG flags;            /* ASIO_F_: the driver's messages, taken on the mixer's thread */
	volatile LONG overloads, parity;        /* kAsioOverload; switches whose index was not the one due */
	volatile LONG timeinfo;         /* the driver switches by bufferSwitchTimeInfo */
	uint64_t underruns;
	HANDLE ev;                      /* set at each switch */
	char why[192];                  /* the reason the last call failed */
};
#define ASIO_F_RESET 1          /* kAsioResetRequest */
#define ASIO_F_RESYNC 2         /* kAsioResyncRequest */
#define ASIO_F_LATENCY 4        /* kAsioLatenciesChanged */
#define ASIO_F_RATE 8           /* sampleRateDidChange */

/* the drivers registered, into LIST (at most MAX) -> how many there are (also past MAX) */
int asio_list(struct asio_driver *list, int max);

/* open the driver NAME (NULL or empty: the first registered) at RATE (0: the driver's own) with buffers of PERIOD
 * frames (0: its preferred; else the nearest it takes) on its first output channels, silence in both halves, not
 * started -> 0, or -1 with O->why */
int asio_open(struct asio_out *o, const char *name, unsigned rate, unsigned period);

/* the frames given back to the writer, in the host's count: periods whose request came (the writer may fill the
 * next one when this is its count) */
uint64_t asio_given(struct asio_out *o);

/* the period being filled is complete: the driver started with the first; then outputReady when on time, or the
 * underrun counted and the next period moved to the latest request -> asio_given */
uint64_t asio_commit(struct asio_out *o);

/* wait until asio_given reaches WANT (or the driver stops switching for TIMEOUT_MS: O->stalled) -> asio_given */
uint64_t asio_wait(struct asio_out *o, uint64_t want, unsigned timeout_ms);

/* the driver's messages since the last look, acted on (on the writer's thread) and said into S (empty: none) */
void asio_poll(struct asio_out *o, char *s, size_t n);

/* the stereo frame L R (s16) as the period's frame I, in the driver's format, in its buffers */
static inline void asio_store(struct asio_out *o, uint32_t i, int32_t l, int32_t r)
{
	asio_ring_store(o->ring, i, l, r);
}

/* a line that says what was granted, into S */
void asio_describe(const struct asio_out *o, char *s, size_t n);

/* stopped, buffers disposed, released */
void asio_close(struct asio_out *o);

/* the name of an ASIOST_ (the MSB ones and DSD named too) */
const char *asio_type_name(asio_long type);

#endif
