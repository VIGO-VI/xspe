# Open work and open decisions

Items that are known and not done yet, each with what to do and why. When an item is done, remove it, and say so
in the commit that does it.

## Index

* [ctil](#ctil)
* [The bus](#the-bus)
* [Hexagon](#hexagon)
* [Xtensa](#xtensa)
* [Command ISAs and the frame](#command-isas-and-the-frame)
* [Input paths](#input-paths)
* [Windows and present](#windows-and-present)
* [PS5](#ps5)
* [grv on i915](#grv-on-i915)
* [Horizon IPC and hooks after the one-declaration change](#horizon-ipc-and-hooks-after-the-one-declaration-change)
* [Horizon IPC: hand declarations against the dumps](#horizon-ipc-hand-declarations-against-the-dumps)
* [Switch lle](#switch-lle)
* [CDC](#cdc)
* [Q35](#q35)
* [Media](#media)
* [Android](#android)
* [The CPU shader path (grvx64)](#the-cpu-shader-path-grvx64)
* [Dynamic builds](#dynamic-builds)
* [a32 host](#a32-host)
* [Older open questions](#older-open-questions)
* [Frames and the guest stack](#frames-and-the-guest-stack)
* [Recompiler strategies](#recompiler-strategies)
* [xcc](#xcc)

## The bus

The bus layer is in [docs/bus.md](bus.md). These items come from the work that put every ISA on `defbus` and the
map's window inline in every access.

1. **The whole device decode inline, for maps with more than one device.** Today only the window compare is
   inline (`*bus-inline-decode-max*` is 1 in `src/core/mem.lisp`). The window alone already gives the time of a
   build with no bus on the cDSP interpreter, and a full decode adds each device's compare at every access site.
   Proposal: do not inline the decode with a fixed limit. Let the solver price the window alone against the full
   decode for each map, with the host's cost model, and choose.
2. **The hand-written buses that are plain maps, on `defbusmap`.** The buses of the PS1, PS2, PSP, N64, GBA, DS,
   GameCube and Mega Drive are hand-written, so their accesses are always calls and get no inline window. Port the
   ones that are a plain map. The PS1's mirrors, bus errors and lanes do not fit `defbusmap` today: describe what
   they need first.
3. **The MIPS recompiler and the window.** The recompiler's symbolic execution (`src/isel/guest-mips.lisp`,
   `src/rec/mips.lisp`) takes `(mips-bus-readN va)` as an effect it cannot see into. Teach it to read the
   window's `if` before a MIPS machine (the PS1, PS2, PSP, N64) gets a `defbusmap`; without it, a MIPS map
   breaks that pair.
4. **The 2% that stays on the cDSP interpreter.** With the window inline, the bench gave the no-bus time on the
   tree it was measured on (2.80 s), but 2.88 s against 2.81 s on a later main. The bench's addresses are above
   the window, so the cause is not the VTCM's compare. Profile the memory write handler of a kit with the bus
   against one without it (`kit-ram` and `kit-nobus2` in the bench folder of that work) before more maps use
   the window.

## Hexagon

[src/isa/hexagon/README.md](../src/isa/hexagon/README.md). Open decisions after V79's extended qfloat and FP8.

1. **A standing v79 test build.** `cdsp_qfx` exists only in a build whose model is v79, and it needs llvm-mc 23.
   Such a build was made with `-DXSPE_HEXAGON_MODELS=v79 -DXSPE_ENABLE_TESTING=ON -DXSPE_MEDIA_HOST=none`.
   In it, `cdsp_hvx`, `cdsp_qf`, `cdsp_sg` and `cdsp_fplib` are left out. Proposal: keep it as the standing v79
   test build.
2. **V81: described, not tested.** vconv_bf_qf32, vconv_qf16_f8, vconv_f8_qf16 and the DAZ read of subnormals
   come from QEMU. Proposal: add a v81 build and run qfxgen with `-cpu v81`; otherwise make them refuse at v81
   until they are tested.
3. **vilog2 on qf16.** QEMU passes the element sign-extended, so a negative NaN or infinity pattern gives an
   exponent and not the code. xspe follows QEMU and marks it as QEMU's rule. Proposal: keep it until the PRM or
   hardware says otherwise.
4. **The extension bits are 0 at reset.** QEMU's reset value cannot be seen, because a write always sets the bits
   before a read. Proposal: keep it.

## Xtensa

[src/isa/xtensa/README.md](../src/isa/xtensa/README.md). The guest ISA is described and tested (the MVP). This is
the work that is not done, and the decisions that the maintainer must make.

Open decisions (the current choice is the first option):

1. **The default configuration.** (a) `de233` (QEMU's de233_fpu, LX7, every option described here) (b) `kc705be`
   (c) `lx106` (the ESP8266) (d) the configuration of the first machine that uses Xtensa.
2. **The default byte order.** (a) little-endian (b) big-endian. `kc705be` is the big-endian test.
3. **The form of the register window.** (a) a view of 16 registers and a copy at each rotation, as IA-64 and QEMU
   do (b) a physical file indexed through WindowBase in each access (c) a core form `defregs :window` that the
   matcher knows.
4. **The encodings.** (a) written by hand in the manual's formats, checked by llvm-mc (b) a generator
   `tools/xtgen` from a configuration's `xtensa-modules.c.inc` (MIT, in QEMU) or binutils' `xtensa-modules.c`,
   with a `_regen` test.
5. **The loop-back's `taken` flag.** (a) a scratch register of the state (b) a field of core's `defcontrol`.
6. **ENTRY and RETW in the undefined cases.** (a) an illegal instruction exception, as QEMU does (b)
   `undefined`.

Work not done:

- **The QEMU run as a test.** The program's registers were compared with qemu-xtensa and qemu-xtensaeb by hand. Add
  a `qemuref.py` and a committed reference, as Hexagon has.
- **Not checked by an assembler:** SSA8B, L32AI and S32RI (llvm-mc-22 has none of them), and every big-endian
  encoding (llvm-mc-22 has no big-endian Xtensa; the program agrees with qemu-xtensaeb).
- **Options configured and refused:** FP and DFP, Debug, the MMU (TLB, rings without translation), caches, the
  timer, PRID, THREADPTR, RER and WER, Extended L32R (LITBASE), coprocessors.
- **Not described:** SIMCALL, FLIX, ATOMCTL, the MPU, the region protection.
- **Not tested:** the interrupts (levels, NMI, WAITI), RFI, RFWO and RFWU in a window handler, MAC16's semantics,
  the Boolean Option's semantics, double exceptions.
- **SBCL and ECL** are not on the machine where the description was written: the ECL oracle has not run.

## Command ISAs and the frame

[docs/hostisa.md](hostisa.md). The frame table drives the run loop on sw + x11_xcb and on Vulkan (lavapipe):
frame end to show 16.6 to 1.7 ms (sw) and 15.0 to 3.0 ms (vk).

1. **The real CRTC's latch** stays declared and unverified. Proposal: measure it on a display that may be
   driven before trusting its row.
2. **Who reports the CRTC's kind:** proposal: winx11 calls `frame_crtc` from RandR, which also gives the sw path
   vblank stamps (with item 2 of "Windows and present").
3. **A device without present_wait** (lavapipe) blocks inside vkQueuePresentKHR. Proposal: no vblank anchor for
   it; price the present from the build's vklimits extensions.
4. **io_uring in the kit:** 2.6 times less late than epoll on launchpad (Linux 6.12). framewait.h stops the
   build on Linux today. Proposal: port tests/hostisa/waitlinux.c into framewait.h with a Linux kit test.
   Also missing: event ports, /dev/poll, pollset; frame waits on win32 and dos (table off there).
5. **The NES samples its pad at the frame's end, before the wait.** Proposal: wire HOSTISA_INPUT_PLACE /
   HOSTISA_INPUT_WAY into hid.c (with the input paths' solver), or move the sample to the frame's start.
6. **The resolute conversion proof** needs a ctil form that emits a call sequence from a table. Proposal:
   that form first, then DOS port I/O (VBE, the retrace, the 8042, the gameport).
7. **Declared, not measured:** i915 raw, Adreno, Mali, Metal, DOS VBE, Android, the sdl3 and none windows,
   every input back end (estimates except SDL's 6 us).

## Input paths

[docs/hid.md](hid.md), section "Paths".

1. **The per-key clock stamp on dos** (hid_clock_ns: 64-bit divisions and an INT 80h) is about 65% of today's
   keyboard event cost on the i486. Proposal: stamp in PIT ticks, convert only when a stamp is read.
2. **The :ops prices are measured on a FreeBSD/i386 build** of the path code (tools/hidgen/i486ops), not inside
   the DOS loader; 86Box confirms the ranking. Proposal: keep it, and rerun i486ops after a path changes.
3. **Direct paths for pads from raw HID or evdev reports.** No back end delivers a raw pad stream today.
   Proposal: wait until one delivers raw reports as a :stream row.
4. **Q35's XSPE_I386_MODELS also sets the host's -march,** so a q35 DOS build makes an i486 guest. Proposal:
   split the host's -march from the guest's CPU models.
5. **The NES keys from the keyboard** (L=A, K=B, Backspace=Select, Enter=Start, arrows) come from the
   keyboard-as-pad solver. Proposal: keep it; change keys in hidkeys if wanted.
6. **Guests still on the shim:** listed in docs/hid.md; port each as it is touched.

## Windows and present

[docs/window.md](window.md). From the multiplexer, DOS VBE and win_raw work.

1. **The direct present (no copy under MAILBOX and IMMEDIATE) is no faster on either driver.** Lavapipe on Xvfb:
   21-46 ms frame end to present return, against 6-23 ms copied. ANV through a headless surface (no DRI3 on
   Xvfb): MAILBOX direct 0.5-1.0 ms average and 36 skipped frames in 600 (the acquire with timeout 0 finds no
   free image), FIFO copied 0.2-0.8 ms with none skipped; the headless surface offers no IMMEDIATE, so that run
   fell back to FIFO. A real display with a compositor and scanout is not measured. Options: (a) the copy for
   every mode, the direct path removed or behind a build constant off by default (the agent's choice);
   (b) keep the direct path with an acquire that waits up to one refresh (not measured); (c) make copy against
   direct a priced choice of the present command ISA per device, the measurements its first prices (proposed).
2. **The display size on X11.** X11 reports it as unknown, so X11 runs pick the native layout, and winx11.c puts
   the second window right of the first. Proposal: set the display size from RandR and call `win_place`, as
   winsdl.c and winwin.c do.
3. **DOS VBE.** (a) The 4F07h flip at vertical retrace against tearing (needs a second page): when a game shows
   tearing. (b) Read the mode's 15/16-bpp field positions instead of assuming them: small, do it now.
4. **Banked VBE 1.2** (for example the GD5430). Proposal: leave it out; a run on such a card says once that the
   picture is not shown.
5. **Gamepads on Windows.** Proposal: XInput, not raw HID reports.
6. **`KIT_VK_GPU`.** The user asked for it; the agent kept the documented `KIT_VK_DEVICE` (docs/run.md)
   instead. Ask the user: (a) add `KIT_VK_GPU` as an alias of `KIT_VK_DEVICE`, (b) rename to `KIT_VK_GPU`,
   (c) keep `KIT_VK_DEVICE` only.

## PS5

The Unity game (CRYMELIGHT, /tank/ps5/PPSA37954-app) loads, runs 1500 frames and shows nothing (all black); it
prints "Error initializing UnityScriptLoader : System.NullReferenceException". Every function the game and its
plugins (Media/Plugins/*.prx) import has an HLE since the stub work of 2026-12-10 (two rounds: 320 imports of the
eboot and sce_module, 311 of the plugins); the run after it has not been made yet.

1. **The rest of every game-facing library.** User's decision of 2026-12-10, round 2 (supersedes the narrowing
   below): independent of the game, every function KytyPS5 implements gets real behaviour first, then every
   function AnyPS5 implements; the stubs are replaced as that work lands (five areas: kernel, net, media, svc,
   agc; lists in ~/.cache/hleport/lists on fbsd-srv). Testing after full libraries; a ctil pass for each
   batch. **Media is de-prioritized** (user, 2026-12-10): its agent stopped after ranks 0-1 and Voice
   (branch hle-media: Acm jobs, AvPlayer, Jpeg/Png, TextToSpeech 1/2, Videodec2, Vdecsw, Voice); the rest
   of the media list (Camera, VoiceChat, VorbisDec, VoiceQoS, GameLiveStreaming, Move, Opus, ScreenShot,
   FaceTracker, MoveTracker, Audiodec.native, DtsEnc, Videodec, Ac3Enc; then AnyPS5's rank 3) waits until
   the other areas are done. Earlier, narrowed the same day: only the
   functions the game references (its and its plugins' imports, ~/.cache/ps5-stubs/game.nids) get real behaviour;
   every other remaining function is a `defhle-todo` stub, and the real behaviour already written stays. The
   original scope, for whoever widens it again: Every function of the PS5's
   game-facing libraries (a list of 170: kernel, Agc, VideoOut, audio, pad, user and system services, save data,
   network, HTTP, PSN, dialogs, fonts, camera, VR, ...) gets an HLE: real behaviour for each function KytyPS5 or
   AnyPS5 implements (about 7,800), `defhle-todo` (logged, returns 0) for those with no known behaviour (AnyPS5
   only says NotImplemented, or the name is unknown: about 2,700). The NIDs are src/sys/orbis/gen/nids.lisp.
   Tools (outside the repository, on fbsd-srv): ~/.cache/ps5-stubs/BATCH.md (the brief), gamelibs.txt (the
   list), gfclass.txt (each missing function's class), remain.py BUILD LIB... (what is left of a library in a
   build's kit.c), batches.txt (the order). Done 2026-12-10: every function of every library on the list has an HLE (real or
   defhle-todo; the stubs written once by a script into src/sys/ps5/hle/stubs.lisp).
   The HLE table holds up to 32768 functions (hle.lisp, +hle-max+).
   - Area svc (branch hle-svc), stopped 2026-12-10. Done: ranks 0 and 1 of the list (KytyPS5 functions):
     libSceFont (handles, metrics, strings, writing; no glyph images), libSceFontFt, libSceUsbd (all),
     libSceBluetoothHid, libSceMbus device service, sceConvertKeycodeGetImeKeyboardType, libSceKeyboard,
     libSceShare (rest), libSceSharePlay (all), sceGameUpdateAbortRequest, the login, sign-in, error and
     text input dialog functions, libScePlayGo, libSceSystemGesture, libSceHmd2 and libSceVrTracker2.
     Left of ranks 0/1: sceHmd2ReprojectionQueryBufferSizeAlign and ...QueryDisplayBufferSizeAlign (a struct
     returned in RAX:RDX, no typed form for it). Left, in order: rank 2 (AnyPS5 functions) by library: Font
     (86), VrTracker2 (75), Hmd (45), ShareUtility (18), ContentSearch (16), UsbStorage (13), Mouse (12),
     Keyboard (the port and device calls), the remaining dialogs, Zlib (5), others in
     ~/.cache/hleport/lists/svc.txt; then rank 3 for the libraries that have a file. Open questions: should
     a registered VR tracker device report tracking at the origin (KytyPS5) or not connected (chosen)?
     Should PlayGo read sce_sys/playgo-chunk.dat (today 0 chunks, Open NOT_STARTED)?
   - Kernel area (branch hle-kernel, stopped 2026-12-10 by the user). Done: ranks 0-2 (libSceUlt, strtoul/atoi,
     AddressSanitizer, sysmodule internals, libSceFios2, libc's _s functions with a guest-called constraint
     handler, localeconv, mbstowcs, _Sinh, __udivti3, _new_setup, fpclassify/significand/_Fltrounds); the
     ps5/hle k*.lisp functions moved off AnyPS5's "_nid_postfix" NIDs (nothing imports them) to their plain
     names (about 200 bodies; 208 fake aliases and kposix.lisp dropped), which also covers most of libkernel's
     rank 3. Left, in order: rank 2's libc C++ internals (numpunct, ctype, codecvt: skipped as no game-visible
     behaviour), libSceFios2's and libSceJobManager's remaining stubs; rank 3: libkernel (_recvmsg, __inet_pton,
     _getpeername), libkernel_sys (about 160: kit/CEX queries, eport, LWFS, kld*, *at file calls, aio_*,
     kmq_*), libkernel_web, libScePosixForWebKit (48), libSceLibcInternal (443), libc (1829); mark the
     compiler-expanded ones (strnlen, stpcpy, wcslen, wmemcpy, bzero, abs, fmin ...) `:install :inline`.
     Open: snet5.lisp (net area) still has 6 "_nid_postfix" NIDs (4 duplicate plain names already defined);
     the ps5 audio test's golden for the localeconv address and __fpclassifyd (now 32-bit) needs a rerun.
   - Area net (branch hle-net), stopped 2026-12-10. Done libSceNpCommon (npcom.lisp, npcomx.lisp; left as
     stubs: the callouts, sceNpJsonParse*/ServerErrorJson*, JsonNull::Clear) and libSceNpManager
     (npmgr.lisp; left: the 14 _sceNpManager*/_sceNpIpc* memory functions, no prototype known). Left, in
     order: NpTus, NpUtility, NpWebApi, NpScoreRanking, the smaller Np libraries and the Np dialogs; then
     rank 3: Http, NetCtl, libSceCesCs's double-byte forms (to refuse with a named reason), the rest of
     the net list (~/.cache/hleport/lists/net.txt). Open questions: guest-call is used for a game's own
     allocator, a non-memory stream's Read/Write, a StreamCtx's Notify, a RefObject's own deleting
     destructor and the toolkit state callback; is that acceptable, or should those wait for a general
     guest-callback mechanism? The callouts need an HLE-run guest thread: wanted?
2. **Rerun the game** once 1 is done, and find what the loader waits for (the NullReferenceException).
3. **Simplifications made by the stub work** (each conservative; revisit when a game needs more):
   - Audio is paced but mute everywhere (AudioOut, AudioOut2 `ao2-host-grain`, AudioIn gives silence); Ajm,
     Audiodec and Acm decode or compute nothing (silence of the right size; AAC too, which KytyPS5 decodes).
     The ATRAC9 configuration bits and sample-rate table are from memory, *unverified*.
   - AudioOut/AudioOut2: the loudness of silence is -70 (KytyPS5; AnyPS5 0); the speakers are a stereo TV at
     +-30 degrees; VBAP gains are 1 on the first two speakers (AnyPS5); the ambisonics coefficients are my own
     SN3D real spherical harmonics (axes, FuMa order and weights from AnyPS5), *unverified*; mastering keeps
     state only (meters 0, parameters not applied); the speaker array's memory size is KytyPS5's (larger
     than AnyPS5's); the low-latency context's GetAttributes leaves the values as they are.
   - AudioIn: no device; mute, mic level and Vmic only check; a handle's status info is not written.
   - Ajm: the driver queries (InstanceAvailable/GetSize/Extend/Switch, GetFailedInstance, TelemetryGetLog,
     BatchGetLog) check their arguments and answer 0, writing nothing; the Wwise Vorbis setup packet only
     checks (0 bytes); Mp3ParseFrame reads the Xing/Info and LAME tags at the standard offset only (no
     VBRI); encode jobs zero the output and report everything consumed (as KytyPS5); console batches run at
     their start; the ATRAC9 channel table is from memory, *unverified*.
   - Ngs2: renders write silence; a sampler voice only moves through its blocks (rate x pitch) so it ends or
     starves on time; effects (filters, envelopes, reverb, compressor, mastering, user FX) are taken and
     not applied; system/rack commands are checked only; streams have handles but play nothing; the job
     scheduler's host jobs keep nothing (the render runs them); a WithAllocator buffer is the kernel's (the
     guest allocator is not called); custom racks have no modules. My own models: stereo panning (equal
     power between neighbouring speakers; distance and LFE level not applied; matrix speaker-major,
     *unverified*), GeomApply (inverse-distance roll-off, no cone/radius/rolloff model, front L/R only,
     Doppler pitch), the complex FFT (AnyPS5 copies the work) and the FFT's internal order taken as the
     natural one, *unverified*; ParseWaveformFile reads the file's first MiB; GetWaveformFrameInfo answers
     VAG with its 16-byte frames, *unverified*.
   - Audio3d: one port (id 0) as AnyPS5; nothing is mixed (objects' attributes and beds are checked, not
     applied); a push paces its grains on the guest clock like an AudioOut port; AudioOut ports through the
     library have their grains dropped at the next push; report handlers are kept, never called; objects
     beyond 512 are refused; PortCreate (a PS4 open) is refused as AnyPS5 does on a PS5.
   - libSceAudioSystem (the system audio server's library): all 38 functions defhle-todo, neither source has one.
   - AudioPropagation: no sound propagates (no rays, paths stay invalid until the game sets them, a render
     writes silence); attributes are checked and a source's first four kept, nothing applied; a failed
     check AnyPS5 throws on answers INVALID_ARGUMENT, *unverified*; GPU memory (options flag 0) refused;
     locks are depths (one guest thread at a time); report handlers kept, never called.
   - AvPlayer's movie ends at once (stream sizes 1920x1080 30 fps, stereo 48 kHz chosen, *unverified*);
     Videodec2 gives no picture.
   - Network and PSN: offline, signed out. No DNS (names give RESOLVER_ENOHOST), Http2 sends give TIMEOUT,
     NetCtl link down, NpWebApi2 NOT_SIGNED_IN, entitlements: the full game and no add-ons, the commerce
     dialog cancelled, UDS events dropped but `_UnlockTrophy`. No IPv6 socket (EAFNOSUPPORT). Epoll ADD of a
     held entry gives EEXIST (AnyPS5: EADDRINUSE).
   - Trophies unlock for the run only (not saved); the .ucp package is read without decryption.
   - libSceJson2 always allocates from the libc heap; the game's MemAllocator / Initializer allocator is
     recorded but never called (the HLE cannot call guest code yet). referArray/referObject on another type
     log instead of throwing.
   - Content export never calls the guest's data callback (nothing exported); content search finds nothing.
   - Save data: only user 1; a transferring mount is not read-only; mtime is the guest clock; no icon kept;
     deleting a missing directory gives NOT_FOUND (KytyPS5: 0).
   - Dialogs finish at once (message: button 1; text input, sign-in, VR setup, player invitation: cancelled;
     web browser: closed). AnyPS5 answers the player invitation with OK.
   - VideoOut reports a 1080p SDR 59.94 Hz output and refuses the headset modes (KytyPS5: 4K); no OutputMode
     event is queued.
   - Ampr: only the counters' set operation; WaitOnCounter never waits; the FromCounterPair layout is
     *unverified*; more than 64 command buffers with gather state reuse slot 0.
   - Ampr AMM: the 512 GiB AMM range is a 256 MiB window of the kernel's memory (no multimap range); a map
     is a range record, the memory always there; unmap forgets the range, the bytes stay; remap copies;
     multimap is no alias; the record sizes are AnyPS5's (KytyPS5's map #x20 / direct #x30 differ,
     *unverified*), the opcodes ours; a submission runs at once. Its libc exports: ctime_s is UTC, before
     1970 refused; wcstombs_s only below #x80 (else EILSEQ); localeconv's BSD layout *unverified*;
     Fltrounds always 1; the constraint handler kept, never called; __udivti3 by 0 gives 0.
   - LibcInternal (the game's 18 NIDs left): local time is UTC (no zone on an offline console); setenv's pairs
     are kept but no getenv of ours reads them; fflush returns 0 (nothing buffered); sin/cos are the host's
     (not the console's last bit); catchReturnFromMain only logs (KytyPS5 does the same). The iostream
     category (V23qt24VPVs) stays a stub: it returns a C++ std::error_category, whose vtable would need guest code.
   - libSceAgcDriver's RegisterResource/RegisterOwner refuse (0x8A6C9018) as a retail console does;
     AcbWaitUntilSafeForRendering is a NOP; GDS and register-space DMA are refused by the command processor;
     the presenter ignores instance counts and a non-indexed draw's first vertex. SET_BASE keeps one base for
     draws and dispatches (two bases by shader type, *unverified*, not modelled).
   - libSceAgc and libSceAgcDriver answer SCE_KERNEL_ERROR_EINVAL where AnyPS5 raises a guest exception (null
     pointers, counts past a table, an invalid instance, an unrepresentable oversubscription target).
   - sceAgcCbMemsetExclusive is approximate: a WRITE_DATA then doubling DMA_DATA copies (AnyPS5's exact
     packets not followed).
   - sceAgcDcbDrawIndexMultiInstanced takes KytyPS5's argument order (AnyPS5's differs), *unverified*.
   - The command processor refuses ATOMIC_MEM, ATOMIC_GDS, INDEX_ATTRIBUTES_INDIRECT (#x91) and every
     predication but clear (counted in lvp-refused), rather than guess their effects.
   - The fused-shader functions answer INVALID_SHADER_HALVES when a half lacks one of the registers they patch,
     *unverified* (KytyPS5 does not check).
   - The workload packets (Dcb/Acb SetWorkloads*) are NOPs the command processor passes over; no workload
     tracking. sceAgcDriverWaitUntilSafeForRendering's NOP is passed over too (no wait for the flip).
   - The submit-many functions with no buffers answer AGC_DRIVER_ERROR_EMPTY_SUBMIT (KytyPS5; AnyPS5: 0);
     sceAgcDriverRegisterDefaultOwner answers RESOURCE_REGISTRATION_UNAVAILABLE (KytyPS5; AnyPS5: 0).
   - The tessellation-factor ring and HS off-chip parameters are kept and read back only; nothing uses them.
   - libSceSdma runs an engine's work at the kick, on the CPU; at most 64 operations wait per engine (past that
     the oldest run early, and a cancelled queue keeps them). A 32-bit fill pattern with mode 0 or an unaligned
     range, and a window past the packet's fields, answer INVALID_ARGUMENT (*unverified*: AnyPS5 stops there).
     The tiled copies have no known behaviour.
   - libSceVideoOut's PS5 additions (vout2.lisp): pre-vblank, set-mode and VRR events use AnyPS5's idents 2, 8, 16
     (*unverified* beside the Orbis flip/vblank idents 6, 7) and only set-mode ever fires; SubmitEopFlip flips at
     once; SubmitChangeBufferAttribute (PS4 form) checks only; cursors, global alpha and colour conversion are
     accepted and do nothing; InitializeOutputOptions zeroes (KytyPS5; AnyPS5 sets a first word).
   - libScePsml answers NOT_TRINITY_MODE (a base PS5): the upscaler never runs.
   - Kernel: chmod/utimes keep no mode or times; sceKernelMlock does nothing; StopUnloadModule does not run the
     module's stop function; QueryMemoryProtection reads module info, not page protection; time zones: UTC.
   - SystemServiceLoadExec stops the run instead of starting the other program.
   - UserService: user 1 only (AnyPS5 numbers users from #x10000000); a second Initialize is accepted
     (AnyPS5: ALREADY_INITIALIZED; KytyPS5: OK); no user group exists and none can be made (the
     /system_data user-group files are absent: ENOENT); event callbacks are kept but never called (no
     login or logout after the start); the sandbox word of the secure home is AnyPS5's "gkbHtXc3Wq";
     the keyboard type follows the fixed system language (English (US): 20).
   - SystemService: one application (app id 1, category 0, a game, user 1); another title's app id is -1
     and it is not launched (AnyPS5 stops at NotImplemented); KillApp of the running one ends the run,
     of another gives LNC INVALID_ARGUMENT (AnyPS5 throws); LncUtilLaunchApp checks its title then does
     nothing (0); LaunchWebBrowser gives EOPNOTSUPP (no browser); free space 1 GiB of 64 GiB
     (*unverified*, AnyPS5 answers the host's); codecs activated at once; no application message ever
     comes (ReceiveMsg waits for ever); USB storage through the system service sees no device and its
     IsExist with a null output gives INVALID_ARGUMENT (AnyPS5 throws). The application-message wait
     kind is 20 (thread-block).
   - libkernel signals: a signal sent (kill, raise) is dropped and said once; sigsuspend, sigwait and pause wait
     for ever; interval timers are kept but never fire.
   - libkernel Aio: a submission runs at once as pread/pwrite, so a wait or cancel finds it done.
   - libkernel events: timer, HRTimer, read, write, file and AMPR events are registered but never triggered.
   - Memory pools: the reserved range is always backed, commit/decommit do nothing, block statistics 0;
     BatchMap's protect operations do nothing, a flexible map (op 3) is EINVAL (*unverified*).
   - No tool memory and no JIT shared memory (ENOMEM / EAGAIN); no stream writes.
   - The kernel's GPU command writers (sceKernelWrite*Command, CallIndirectBuffer*) write nothing: libSceAgc
     makes the packets.
   - Coredump: one handler kept, never called; the SDK 6.50 user-file flag check is not made.
   - Fixed readings: CPU and SoC temperature 45 C (sensor 64: -49), page tables 2048 each, current CPU = the
     thread's index mod 7.
   - One process of uid 0: set*id to another id EPERM, wait ECHILD, exec ENOEXEC; setrlimit of a limit other
     than stack, core, nproc and nofile EPERM.
   - sysarch: only AMD64 GET_FSBASE and SET_FSBASE.
   - libSceNet: one interface, lo0 (eth0 has no address, not listed); DNS servers only those the program sets,
     never asked; the Ethernet address NetCtl's 02:00:00:00:00:01 (AnyPS5: 02:50:53:35:00:01).
   - libSceNet: the daemons (DHCP, PPPoE, IPv6 address configuration, duplicate IP) are not started; network
     emulation EOPNOTSUPP; a packet dump EOPNOTSUPP after its checks (*unverified*); ShowIfconfig/ShowNetstat
     only log at --log 1.
   - libSceNet sync objects keep signal bits only (their mutex and condition are not made).
   - libSceNet, where AnyPS5 stops: resolver abort flags past the two preservation bits, flags on
     StartAton6/StartNtoa6/StartNtoaMultipleRecords, InetNtopWithScopeId scopes other than lo0's, all EINVAL;
     sceNetIoctl on a descriptor that is not a socket ENOTTY (*unverified* each).
   - NetCtl: callbacks are called once, with DISCONNECTED, at the next check; GetResult of an event past 3 is
     answered as DISCONNECTED's, GetEtherLinkMode/GetWifiType write 0, a second NetCtlAp Init gives 0
     (*unverified* each).
   - libSceHttp: no request reaches a server (send, read, status, headers: NETWORK); 256 templates,
     connections and requests, 16 epolls; a wait ends only by its time, an abort or the epoll's end, and an
     ended epoll's re-made wait is told apart only by the thread's last wait (*unverified*).
   - libSceHttp cookie jar: 32 cookies a context, the oldest going first; the export format is ours
     ("XSPECK"), so a blob from another build or the console's is refused (*unverified*); the guest clock
     (from 1970 at boot) decides expiry.
   - libSceHttp: GetMemoryPoolStats with NULL INVALID_VALUE, Aps5HttpClient_* (AnyPS5's own calls) answered as
     a client that never opens (*unverified* each).
   - libSceHttp2: 8 cookie boxes (32 cookies each) with libSceHttp's jar rules but no total size; request
     headers are not kept, so RemoveRequestHeader is NOT_FOUND; a setting on a context INVALID_ID where AnyPS5
     stops; async results come at once (Kyty's model), the user event raised by id (*unverified* each).
   - libSceSsl: no handshake; connect/read/write SOCKET_CLOSED on a socket, the network's EBADF otherwise;
     certificates are not parsed or kept (CA list NOT_FOUND, a named certificate INVALID_CERT, FreeCaList of a
     non-empty list INVALID_CERT); 32 connections (*unverified* each).
   - Pad: one DualSense on Bluetooth, handle 1 for any open (port type, user and a second open not
     checked; AnyPS5 gives ALREADY_OPENED and numbers special/remote/VR handles); no special, remote or
     VR controller is ever open; motion sensor position, Bluetooth address and motion timer unit answer
     DEVICE_NOT_CONNECTED as AnyPS5; vibration, light bar, volume and trigger effects have no host
     effect; the update, active-time, device-id, port-type info, OpenExt2 and ReadStateExt calls check
     their arguments then return 0 (AnyPS5 stops at NotImplemented). NIDs of AnyPS5's "_nid_postfix"
     export names (scePadInit/Open/Close/Read/GetInfo) answer as the plain functions.
   - SaveData (rest): no backup is kept (Check/RestoreBackupData give NOT_FOUND; GetProgress 0.0 until a
     Backup, then 1.0); GetAllSize counts the files' bytes in KiB, not blocks; GetRequiredBlocksForCdlg 0;
     Convert follows KytyPS5 (blocks raised, then renamed; AnyPS5 only checks and queues the event);
     SaveIconByPath keeps no icon; the debugging calls do nothing; .native's first memory interface is
     slot 0 with its parameters kept (*unverified*: AnyPS5 sets it up with option 0); "DeliverEvents" is
     AnyPS5's own export name, a todo.
   - AppContent: no add-on content or entitlement (by label: NOT_FOUND or DRM_NO_ENTITLEMENT; store country
     GET_STORE_COUNTRY); labels must have zero padding (the game's SDK taken as past AnyPS5's thresholds,
     *unverified*); download data's block size 32 KiB (*unverified*, AnyPS5 answers the host's), its free
     space the Download1/2Expand quota (/download0: 0), its format clears nothing.
   - Ime: nobody types: after the open event (and the USB keyboard's, 256) no event comes; the text changes
     only by SetText; no USB keyboard connects. FilterText keeps digits/,.-/LF (type 4), ASCII (1, 3,
     #x102) or characters below #x17F (the others), *unverified*: AnyPS5's code-page tables and mask
     check are not modelled. libSceCommonDialog: only Initialize/IsUsed; its CommonDialogUtil::Client
     methods are todos.
   - libSceRtc: local time is UTC (sceRtcSetConf keeps no time zone, the LocalTime calls use offset 0); a clock
     set with sceRtcSetCurrent*Tick runs on with the guest clock, and sceRtcGetCurrentTick (kernel.lisp) does not
     read the one set; the SDK 3.00 range checks (sceRtcSetTime_t, sceRtcGetDayOfWeek, the RFC 3339 forms) are
     always made. sceRtcParseDateTime's military zone letters follow AnyPS5 (A..M: 0..12 hours east), not
     RFC 2822's; its RFC 3339 path is sceRtcParseRFC3339's (a leap second is the next minute's 0).
   - libSceRudp: offline, no peer ever comes (Initiate CONN_REFUSED, reads and writes NOT_ACCEPTABLE, a blocking
     accept waits for its context's or the library's end); at most 64 contexts, 32 sockets, 16 polls (MEMORY past
     them, *unverified*); PollCancel and PollDestroy do not wait for the woken waiters to leave; GetLocalInfo
     writes zeros for an address buffer under 16 bytes.
   - libSceFiber: a fiber's entry returns to address 0 (AnyPS5 stops with an error); only the callee-saved
     registers, RSP, RIP and MXCSR are switched (not the x87 control word); flags other than #x1, #x10 and #x100
     give INVALID (AnyPS5 stops); SceFiber's layout is this HLE's own; the old NIDs hVYD7Ou2pCQ / a0LLrZWac0M are
     taken as sceFiberInitialize / sceFiberRun (KytyPS5's mapping, *unverified*).
   - libSceFont: no font file is read and nothing is drawn (KytyPS5 reads TrueType with stb_truetype, a
     rasterizer we do not have): the metrics are KytyPS5's for a font it cannot read (a cell of the pixel height
     clamped to 8..128, half as wide, ascent 3/4), kerning 0; glyph images are refused (0 by 0, the surface not
     written) and outlines are empty, each said once. A text parser (guest code) is not called: the text is
     read as UTF-8. Errors are AnyPS5's codes where KytyPS5 answers -1. At most 255 objects, 8192 characters
     in strings, 64 orders a writing line (ALLOCATION_FAILED / FUNCTIONAL_LIMIT past them, *unverified*); a
     SceFontWriting's state is used again when it is initialized again (KytyPS5 makes a new one).
   - libSceUsbd: no USB device is attached (an empty list); a call on a device or handle answers INVALID_ARG when
     null and NO_DEVICE otherwise (AnyPS5 stops, *unverified*); events never come: a timed wait sleeps for its
     time on the guest clock and answers 0 (WaitForEvent 1), one without a timeout blocks for ever; the event
     lock has one holder and never blocks.
   - libSceBluetoothHid: no device ever connects; a registered callback is never called and a thread
     parameter of the game's own is taken (AnyPS5 stops at it). libSceMbus (the device service): no device of
     any class, no event (KytyPS5 and AnyPS5 agree). sceConvertKeycodeGetImeKeyboardType: type 0 for every
     user (KytyPS5; AnyPS5 asks the user service).
   - libSceShare upload callbacks are kept (at most 8) and never called. libSceSharePlay: no session; the calls
     of a session answer NOT_INITIALIZED even after Initialize (AnyPS5's answers).
   - libSceFontFt: the library and renderer selections are KytyPS5's {value, kind} blocks for every value
     (AnyPS5 gives null for a value not 0); the glyph selection (AnyPS5 only) is a block of kind 2,
     *unverified*; every format is supported on a valid library; an alias of a font id keeps the id, not the
     font's name (AnyPS5 asks sceFontControl for it).
   - sceGameUpdateAbortRequest checks the request and answers 0: a check ends before it returns.
   - libSceLoginDialog picks at once the user logged in (or the dialog's initial focus) and finishes at its
     first update (KytyPS5). The text input dialog's panel size and position are KytyPS5's numbers; the
     panel's fields are kept from sceImeDialogInit (the dialog is still canceled at once).
   - libSceKeyboard: a port opens (handle 1, KytyPS5) but no keyboard is connected: states all 0, no records.
     DebugGetDeviceId, GetDeviceInfo, the port and device calls and SetProcessFocus/Privilege stay stubs
     (AnyPS5 does not implement them either).
   - libScePlayGo: sce_sys/playgo-chunk.dat is not read, so the game has 0 chunks and Open answers
     NOT_STARTED (KytyPS5 without its file); a reader of the chunk table would set *pgo-chunks*.
   - libSceSystemGesture: no gesture is ever recognized (KytyPS5): recognizers are taken and zeroed, events
     are 0 of them; a touch area is taken and not kept.
   - libSceHmd2 / libSceVrTracker2: no PS VR2 (KytyPS5 with VR off): NOT_DETECTED, VR mode refused with
     NO_DEVICE, gaze DISABLE; a tracker result is not connected (KytyPS5 reports a registered device
     tracking at the origin). A see-through reprojection buffer and a timing outside 2000..7000 are refused
     (KytyPS5 stops). The Query*SizeAlign calls return a 16-byte struct in RAX:RDX, which the typed form
     cannot express yet: they stay stubs.
   - libSceRazorCpu (razor.lisp): no capture is ever running, so markers, tags, signals and bookmarks only
     answer 0; the marker callbacks a game sets are kept nowhere; a non-null callback in
     sceRazorCpuInitializeInternal's context (#x48) is said once and not called (AnyPS5 stops there).
   - libScePsml: the MFSR dispatches (both versions, and MFSR 2's) write a NOP of the space with R 0 and a
     zero body, not KytyPS5's R_PSSR request; the textures' descriptor checks (2D colour formats, the
     output's size and R11G11B10 format) are not made, as no T# decoder is at hand. KytyPS5 binds
     scePsmlMfsrRequestCapture, IsCaptureInProgress and SelectConfig to ValidateContext: kept (*unverified*
     by the names). scePsmlMfsr2ReleaseContext and GetDispatchPackets refuse a handle that is not a
     context (INVALID_CONTEXT; KytyPS5 does not check). On the base PS5 every Init fails, so none of this
     runs.
   - libSceGnmDriver (PS4, src/sys/ps4/hle/gnm.lisp): sceGnmMapComputeQueueWithPriority checks its arguments
     and then answers #x80D170FF (no queue), as AnyPS5's NeoMode library does (its plain library maps one);
     sceGnmMapComputeQueue and DingDong stay TODO, so no compute ring runs. The indirect draws take the NeoMode
     library's initiator (flags & #xE0000000) whatever the console's mode.
   - libSceGnmDriver's rank-3 answers are AnyPS5's: #x8EEE00FF (AnyPS5's own failure code, *unverified*) for
     the resource registry, SDMA and SQ counters; DRAW_INDIRECT_COUNT_MULTI and DRAW_INDEX_INDIRECT_COUNT_MULTI
     (#x9C, #x9D) are written but the command processor (src/isa/pm4) does not run them yet;
     sceGnmUpdateHsShader's packet ends at 29 dwords (AnyPS5 writes 30 into a copy of 29).
   - libSceAgc sceAgcCbNop: AnyPS5's form (the one-dword NOP for 1, a zero body) over KytyPS5's (a header
     alone); sceAgcFuseShaderHalves (nApJjpKNBl4) stays KytyPS5's older fuse, not AnyPS5's _0200 form.
   - libSceAcm (round 2): FFT, IFFT, Panner, the job notification and priority and the Audio3d chain jobs write
     AnyPS5's command words and descriptors into the batch, and nothing runs them; sceAcm_ConvReverb_SharedIr moves
     the batch 1024 bytes on and checks nothing (KytyPS5's size; AnyPS5 has no body), *unverified*;
     sceAcmBatchJobNotification takes AnyPS5's three arguments (KytyPS5 one).
   - libSceAvPlayer (round 2): sceAvPlayerInit gives null when an allocator is missing (as InitEx refuses); StartEx's
     start time changes nothing (the movie has ended); SetTrickSpeed takes only 100 (KytyPS5 refuses every other
     speed too); CurrentTime is 0; GetStreamInfo gives InfoEx's two streams. libSceAudiodec ClearContext keeps no
     state to reset.
   - JpegDec/JpegEnc/PngDec/PngEnc (imgcod.lisp): the work memory sizes are KytyPS5's contexts (8 or 16 bytes; the
     console's are larger, *unverified*); a JPEG is decoded by the media host (none in a build without one:
     DECODE_ERROR); a PNG is written with deflate.lisp's fixed codes and filter 0 unless one filter is forced, so its
     bytes are not the console's; a JPEG encode is refused with DATA_OVERFLOW (no JPEG encoder in the kit).
   - libSceTextToSpeech2: KytyPS5's 0 for Initialize, Open, Cancel, GetSpeechStatus (status 0 written, *unverified*);
     Close and Terminate 0 with them (*unverified*; AnyPS5 EOPNOTSUPP); Speak and GetSystemStatus EOPNOTSUPP
     (AnyPS5), nothing spoken. libSceTextToSpeech: AnyPS5's answers of a console with no speech server (INVALID_ID /
     NOT_INITIALIZED); GetStatusImpl stays a todo (AnyPS5 has no body past its checks).
   - libSceVdecsw (vdecsw.lisp): no decoding; an access unit gives an input result of 0 frames, TrySyncDecodeOutput
     DECODE_PENDING, SyncDecodeOutput the same (AnyPS5 waits: here the wait would never end); at most 16 input
     results wait (INPUT_QUEUE_FULL past, said once); a decoder's CPU memory is 256 bytes of this file's layout
     (KytyPS5's is its own State's size); where AnyPS5 throws on a bad pointer ARGUMENT_POINTER is answered.
   - libSceVoice (voice.lisp): no microphone or headset; ReadFromOPort gives 0 bytes, WriteToIPort drops; the VAD
     tuning values are not kept; ResetPort resets no device; SetBitRate/UpdatePort answer ARGUMENT_INVALID where
     AnyPS5 stops on a non-voice port, an unknown bitrate or a changed type, GetResourceInfo for an unknown
     application type (*unverified*); EnableChat/DisableChat stay todo (no chat behaviour in either source).
   - libSceUlt (ult.lisp): AnyPS5's answers (work-area sizes, the 128-byte mutex option block with its attribute
     at 16) where KytyPS5 differs, but a negative initial semaphore count is RANGE (KytyPS5); every option-block
     initializer writes the header and build version (AnyPS5 only for the mutex's and runtime's), *unverified*;
     an ulthread is a scheduler thread on its own default stack (the context given is not used) and a runtime has
     no worker threads; at most 1024 objects (AGAIN past them); a queue's data live in its pool's work area (the
     kernel heap when none is given); a condition wait with a recursively held mutex, or any wait inside a
     guest-call, is refused; info records list waiting pthreads only, an ulthread owner by its address (type 2).
   - libSceFios2 (fios2.lisp): an op runs to its end when it is given (suspending holds none back, IsIdle is always 1, cancelling finds it done); an op's callback is not called; a directory is listed as it is read, not when opened; a FIOS create mode is not kept; archives (PSARC), overlays, I/O filters, the RAM cache's lookups, sceFiosResolve, debug dumps, printf and time stamps are stubs.
   - libc _Fltrounds (math.lisp): always 1 (round to nearest); the guest's x87 rounding control is not read.
   - libSceDbgAddressSanitizer (asan.lisp): no shadow memory (KytyPS5 maps it at #x10000000000, above the kit's
     4 GiB guest memory); __asan_init says so once. libSceSysmodule's Internal calls: every module is loaded
     (the HLE's) and unloads with success; LoadModuleByNameInternal finds no system module (ENOENT);
     IsCalledFromSysModule is 1 only in the game's own copies of sysmodule modules (whole image, not only code);
     GetModuleHandleInternal, MapLibcForLibkernel, PreloadModuleForLibkernel stay todos (no handle of an HLE
     module). libSceJobManager stays todos: its jobs are guest code (callbacks), and games ship the module.
   - libc's _s functions (libcs.lisp): the default runtime-constraint handler is 0 (AnyPS5 returns its default's
     address); a guest handler gets the message from one 64-byte buffer of the HLE's. _Sinh from |x| 18.738 on
     is y * e^|x| / 2 in doubles (an infinity past |x| 709 where the console scales, *unverified*); __udivti3 by
     zero says so and returns 0 (the console faults). ctime_s's local time is UTC. libSceAmpr's libc exports are
     libc's functions (one NID, one function). _new_setup keeps the game's primary and sized operators; its
     aligned ones are not used (said). sceLibcInternalBacktraceForGame says the heap's name, no backtrace.
   - libSceJson2 (net round 2): the four global handlers (null access, type mismatch, special float, element
     access failure) are kept and never called; Value::toString follows AnyPS5 ("array"/"object", appended;
     KytyPS5 replaces the text and serializes); an Array iterator is KytyPS5's pointer into the items; a
     String::substr past the end gives an empty String (the library throws); InitParameterRtti's allocator is
     the library's own object, the game's AllocParamRtti never called.
   - libSceNpManager (net round 2): every request operation completes at once SIGNED_OUT (KytyPS5's
     model: async requests return 0 and keep it for Poll/WaitAsync); request ids stay #x20000001+slot;
     sceNpSetNpTitleId keeps the id and secret, nothing reads them yet; sceNpCheckNpAvailability writes 4
     zero bytes (KytyPS5; AnyPS5 one) and answers SIGNED_OUT (AnyPS5 USER_NOT_FOUND).
   - libSceNpPartner001 (EA Access) answers 0 on misuse as KytyPS5 (AnyPS5 stops the program); no
     subscription. libSceGameLiveStreaming's Initialize/Terminate/GetCurrentStatus2/feedback count are
     KytyPS5's (no heap-size or state checks; AnyPS5 wants a heap of #x4000).
   - libSceNpEntitlementAccess eDXKe9FndlE (no name known) writes 2, KytyPS5's own guess, *unverified*.
   - libSceNpTrophy2 GetGroupInfoArray lists the groups in slot order (the base group first, then the
     set's order), KytyPS5 by id: the same when the set lists them ascending.
   - libSceCesCs: Shift_JIS's double-byte characters are refused (UNASSIGNED_CODE, said once): no JIS X
     0208 table is described yet; Windows-1252's five unassigned bytes are UNASSIGNED_CODE (WHATWG).
   - libSceNpCommon (net round 2): the heaps map no memory (their blocks come from the C library's heap, the
     size kept), _sceNpMalloc works before sceNpArchInit (AnyPS5 gives NULL); NpTitleId::Parse keeps the
     id's own two digits (AnyPS5 writes "_00"); a named Semaphore or EventFlag is never found (ENOENT);
     what the library throws on (use before Init, a secret not 128 bytes) is said once and left; the class
     vtables are this HLE's own (thunks); a game's allocator, a non-memory stream's Read/Write, a
     StreamCtx's Notify and a RefObject's own deleting destructor are guest-called; sceNpCreateThread keeps
     no priority, stack size or affinity; Time's Add* past the RTC range is said once and left; the
     callouts (they need an HLE thread), sceNpJsonParse*/ServerErrorJson* (callbacks of more than six
     arguments) and JsonNull::Clear stay stubs.
   - libSceNpManager, the rest (net round 2, [ANYPS5]'s model): the Int getters SIGNED_OUT; the internal
     and IdMapper requests are 64 live at most (AnyPS5 has no bound for IdMapper); in-game message
     contexts 16 and handles 64 here, a Prepare's callback not kept (never called in AnyPS5 either);
     ASM connections and requests not kept; game presence callbacks (8) never called; User::IsLoggedIn
     true for user.lisp's user though its account id is 0 (*unverified*: AnyPS5 asks only for the call);
     NpTicket::GetTicketData with no data gives 0 (AnyPS5 throws); the _sceNpManager*/_sceNpIpc* memory
     functions stay stubs (no prototype known: AnyPS5 has none).
4. **Storage images in compute** are refused; one dispatch the game makes needs them.
5. **GDS** (ds_* with the GDS bit) is not modelled; one dispatch writes it. Proposal: a small buffer per queue,
   as Mesa does.
6. **One direct memory mapped at two addresses** is not modelled (logged at --log 1; not seen). Proposal: wait
   for a game that needs it.
7. **PCMPESTRI/M with VEX.W1 read RAX and RDX like REX.W:** unverified on hardware. Proposal: keep until a
   hardware check.
8. **Failing tests not caused by this work:** ps4_draw ("fmt 110592", its pixels match), x86_enc and
   x86_semall fail on main too. sys.orbis has no kernel tests.
9. **The AnyPS5 commit pinned in docs/refs.md** (18913472...) is not in the local checkout (4c882c3a, which
   the new lines cite): update the pin.

## grv on i915

Every exact float kind passes on the UHD 630; BC1-7 and E5B9G9R9 decoders match. Open:

1. **Register spilling, then ASTC.** The three ASTC decoders run out of registers. Proposed design: spill
   everywhere (store after the definition, reload at each use), victims with the furthest last use, retry on each
   refusal; θ/γ values that share registers excluded. **Target: open question for the user.** The user chose
   linear scratch first, hardware scratch once measured; the linear frame lacks a per-thread index on 2-D
   dispatch and needs new data-port messages, while Mesa's hardware scratch (MEDIA_VFE_STATE per-thread scratch,
   scratch block messages) is simpler to emit. Proposal: ask whether to go straight to hardware scratch.
2. **grv to SPIR-V and the reference test.** A full grv → SPIR-V back end (all kinds, γ/θ as structured
   control flow, memory, images, atomics, barriers, codec-call frames), texdec.lisp moved into tests/ as the
   reference, and the metrics test (exact diffs, max abs diff, PSNR, SSIM or ΔE) on lavapipe and i915. About
   1.5-2.5k lines.
3. **Transcendentals in exact builds** are refused, since core's fex2/flg2/fsin/fcos come from the host libm and
   are not correctly rounded. Proposal: make core's versions correctly rounded (src/core/fwide.lisp is close),
   then derive exact sequences.
4. **fsqrt/frsq in exact builds** are refused. Proposal: an integer square-root expansion like fdiv's (about
   100 instructions).
5. **NaN canonicalization** costs 2 instructions per float op, also in unsafe builds. Proposal: let
   XSPE_FLOAT_MODEL=unsafe drop it (any NaN payload), keep it in exact builds. The unsafe model is not yet
   built or measured on the device.
6. **`*grv-kind-expand*` is global per kit,** so i915's expansions also apply to other back ends' graphs in
   the same kit (correct, maybe slower). Proposal: a per-back-end table later.
7. **The plan for transcoding** (ASTC ↔ BC as a solver problem) is in docs/transcode.md, not started.

## CDC

The 6600 deadstarts KRONOS 2.1 to ENTER DATE / ENTER TIME; the Cyber 175 reaches "NOW LOADING THE NOS SOFTWARE
SYSTEM"; the Cyber 18 runs core images with its teletypewriter.

1. **The 885-42 and 844 disks** (DtCyber's dd8xx.c as the cross-check), so KRONOS and NOS load past their
   prompts; then the Cyber 175's ESM.
2. **MSOS on the Cyber 18** needs a disk controller first.
3. **Cyber 18 host tiles:** the enhanced instructions name their register by Rb, so none is a tile yet;
   tiles under an assumed Rb.
4. **The Cyber 18's 65K mode and paging,** and SIO, SPS, DMI and EMS (refused today).
5. **Unverified, marked in the source:** pp6000's EXN/MXN/MAN (CEJ/MEJ option, not checked against the 6000
   hardware reference); the Cyber 18's Reject for an absent device, DVI's remainder sign, the LRG/SRG table order
   and overflow bit, ECC's status, and its basic-set times (the 1700's are used).
6. **The KRONOS and NOS tests** (`cdc6600_kronos`, `cy175_nos`) need a tape path and have not run under ctest.

## Q35

[src/sys/q35/README.md](../src/sys/q35/README.md). SeaBIOS posts, OVMF (QEMU 11.1.2's edk2-x86_64-code.fd)
boots to the UEFI shell, q35_long64 and q35_pm86 pass.

1. **wattOS stops at Linux's `timer_irq_works`** (about 35G instructions, 50 minutes): a #GP with error 0182h,
   because IDT gates 2Ch, 30h-32h, 34h and 36h-3Fh are zero on the IDT's physical page (08901000h) while all the
   others are set. Likely an emulation bug in a 64-bit string op or bitop, or a write to the wrong page. Next:
   watch writes to physical 08901300h.
2. **Visopsys 0.92** stops at "Error -24 reading 1 sectors at 17, disk cd0": its READ(12) PIO packet puts the
   byte count limit in the FIS's LBA-mid expansion byte, so the limit is 0 and the ATAPI device aborts it, as
   QEMU's validate_bcl does (QEMU 11.1.2 itself does not boot this ISO). Proposal: keep the device as it is.
3. **Not done:** compatibility-mode SYSCALL, 1G pages, LA57, VME/PVI, IA-32e mode's 16-byte call gates (refused);
   SMM keeps the IA-32 state map; the OVMF vars flash is not written back to its file and pflash has no E8
   command; LOOP/INS/OUTS in 64-bit mode ignore address-size and segment-override prefixes; RAM top 128 GiB.
4. **Unverified:** the 16-bit TSS switch keeps the upper halves of EFLAGS and the general registers; the [SDM3]
   sections used for call gates, VM86 and the I/O bit map.

## Media

[docs/media.md](media.md).

1. **ATRAC3 and ATRAC3plus through the media state.** libavcodec needs the stream's channel count and sample
   rate, and `host-media-open-config` does not pass them, so these two codecs cannot open yet. Add them with their
   first HLE user (the PS3's cellAdec).
2. **JPEG on i915 MFX.** H.264 is done (`XSPE_MEDIA_HOST=i915`, docs/media.md "The i915 MFX back end"); JPEG
   is the same back end's next codec: `MFX_JPEG_PIC_STATE`, a `MFX_QM_STATE` a DQT table,
   `MFX_JPEG_HUFF_TABLE_STATE` (the DHT description then keeps its counts and values), a `MFD_JPEG_BSD_OBJECT` a
   scan, the planar output of the JPEG's sampling. With the GPU rules (render node only, a timeout on each run,
   the kernel log checked after each run).
3. **H.264's decoding process is hand-written C** in medmfx.c (picture order counts, reference lists, reference
   marking, output order, the scaling-list fallback rules). Only the syntax and the command fields are derived.
   This goes against "codecs are never hand-written". Proposal: describe the process as data beside the syntax
   (H.264 clause 8.2) and derive it; keep medmfx.c's version as the oracle until then.
4. **The tiled output:** the engine writes Y-tiled NV12 and the CPU detiles it (about 200 us a 720p picture).
   Proposal: the presenter imports the tiled surface (same GPU), the detile kept for read-back only.
5. **A drain call:** the media state has none, so held pictures are given at end of stream only in the tests
   (`medmfx_flush`). Proposal: `host-media-flush` in src/lib/media.lisp for both back ends.
6. **The submit lists every buffer of the stream** (about 186 us at 720p, split not measured). Proposal: list only
   the picture's references and its own buffers, and measure.
7. **Long or short slice format:** long is used (the driver gives the header's fields); anv uses short on gen 12.
   Proposal: keep long.
8. **Where MFX's prices live:** src/hostisa/media/i915.lisp as the back end's steps; the ioctl layouts stay in
   kmd.lisp. Proposal: accept, or move the submit/wait blocking data into src/isa/i915.
9. **Untested:** long-term references and MMCO operations (x264 does not make them).

## Android

[docs/android.md](android.md).

1. **Runs on a device.** The kit is compiled only. First the rooted kit through `adb push` and `adb shell`
   (headless), then an APK: tests/isa/adreno/bringup/presentapk.sh packs the raw present's (the manifest, aapt2,
   apksigner), which ran on two phones; the kit's own is the same steps over its library.
2. **XSPE_ANDROID_CPU.** Set `-mcpu` when the target phone is known.

## a32 host

Branch `a32host` (worktree ~/lisp-ps3-a32host, scratch ~/.cache/a32host, build ~/.cache/a32host/build:
subleq, `XSPE_ENABLE_TESTING=ON`). The aim: `XSPE_HOST=a32`, so that armeabi-v7a and armeabi build and run kits.
The work stopped at the coordinator's order. Where it stopped:

Done (WIP commit):
- `src/isa/a32/model/v7a.lisp` (armeabi-v7a floor: ARMv7-A, Thumb-2, VFPv3-D16), `v7aneon.lisp` (with NEON,
  D32), `v5te.lisp` (armeabi: ARMv5TE User, soft float, `:fetch-bytes 4`). Not in any build list yet.
- `src/isel/guest-a32.lisp`: the host-neutral reading of the A32 semantics (the condition AL, the IT state,
  the slots, `a32-canon`, `a32-writes`), moved out of `a32x86.lisp`. `isel_a32` and `isel_prove_a32` pass.
- `src/isel/a32.lisp`: the host layer. The tiles of a host model, one table for each set (`:arm` A32,
  `:thumb` T32+T16), the forms of an encoding (flag fields, LSL #0) as tiles `NAME/k` (`*a32-forms*`), flag
  writes as `:clobbers (:cpsr)`, T16 `:low-regs`, the traps on Rd 13/15 removed (the map never gives them),
  static values as register leaves (`a32-leaf-p`, `a32-leaf-cost`), `a32-pick-set` (A32 or Thumb by price).
  On v7a: 178 A32 tiles, 240 Thumb tiles. Its last edit (trap pruning, leaf cost) is not run yet.
- `src/isa/a32/cost.lisp`: the price of a form = max(its semantics under generic-cpu, its fetch, bytes /
  `:fetch-bytes`); `a32-const-units`. Not in `files.cmake` yet.

Next steps, in order:
1. Run `a32.lisp` again (`sh ~/.cache/a32host/ev.sh v7a <guest-a32.lisp + a32.lisp> x2.lisp`; ev.sh loads
   core, a32 with the given models, isel core) and fix what fails.
2. `src/isa/a32/files.cmake`: the host role. When `XSPE_HOST=a32`, add `XSPE_A32_HOST_MODEL` to the model list
   (after the guest models), load `cost.lisp`. Add `a32` to the `XSPE_HOST` strings in `src/files.cmake`.
3. `src/isel/a32a32.lisp` (as `m68km68k.lisp`): guest model -> host model, for each set, `verify-insn-pair` and
   `prove-insn-pair`; test `isel_a32host` in `tests/isel/tests.cmake`. Then a second guest, `sha32.lisp`
   (SH-2/SH-4 -> a32, 32-bit registers, the cheapest pair; needs the static leaves for SH's immediates).
4. Encoders in `src/isa/a32/enc.lisp` from `gen/enc.lisp` (as `src/isa/sh/enc.lisp`: insn-match | fields), T32
   as two halfwords (the first the high one). A host test harness: emit a plan as words, run them in the a32
   guest interpreter (the oracle), compare with the source guest's interpreter.
5. `cmake/androidapi.cmake`: `xspe_android_host` gives a32 for armeabi-v7a and armeabi; a model from the ABI
   and `XSPE_ANDROID_CPU` (armeabi v5te; armeabi-v7a v7a; a NEON core v7aneon and `-mfpu=neon`; an ARMv8 core
   a57); `cmake/android.cmake` drops its refusal. Kits (machine subleq, interpreted, as arm64-v8a's) with
   `~/.cache/xspe-kitgate.sh`: armeabi-v7a r30 and r23c, armeabi r14b and r10e, app and rooted rows.
6. The recompiler for a32 (regmap with AAPCS r4-r11 callee-saved, emit, gen) does not exist: `src/rec` is
   x86-only (docs/isa.md, "3. The recompiler"). The code region is host-neutral; the unix resolute calls
   `__builtin___clear_cache` after a commit (check it on r10e's clang 3.6, which calls libgcc's
   `__clear_cache`, and the `cacheflush` syscall as a fallback).
7. A second oracle: `/usr/local/bin/qemu-arm` is bsd-user (FreeBSD/armv7 binaries only), so it cannot run an
   Android (Linux) kit. It can run a freestanding FreeBSD/armv7 test binary with raw syscalls.
8. Docs: docs/android.md's ABI table, docs/isa.md's hosts, docs/refs.md ([NDK-ABIS]: the NDK's ABI page with
   its version; [ARMARM7], [ARMARM5] and [AAPCS32] are already there).

Decisions for the user: (a) the A32/Thumb choice per block by price (the solver's choice) or per kit;
(b) armeabi-v7a's default model v7a (no NEON) when `XSPE_ANDROID_CPU` is empty.

## The CPU shader path (grvx64)

1. **Mask fusions** (`grv-host-fusions` on `:x86-lanes`).
2. **Polynomial transcendentals under the unsafe float model.** They are call-outs today.
3. **AVX-512.** x86-64-v4 uses the AVX2 class with v4 prices. EVEX forms, 16 lanes and k masks need a 16-lane
   frame, and the frame contract is 8 lanes. Proposal: keep 8 lanes, and add EVEX 256-bit tiles (for example
   VPLZCNTD for clz) only when a v4 host can run the tests.
4. **Legacy BLENDVPS** (SSE4.1, fixed XMM0) is not used; v2 uses the 3-operand xor blend. Proposal: keep it (one
   back end, no fixed-register handling) unless a benchmark shows a gain.
5. **The roundEven rewrite is proved by derivation and a sampled check,** because the bit-blaster has no
   FCVT-TO-INT. Proposal: add FCVT-TO-INT to the bit-blaster, so SAT proves it.
6. **A dynamic CPU build uses the v1 class** (4 lanes) with no run-time dispatch. Proposal: keep it until a
   measurement shows a gain.
7. **VP loops through grvx64 (θ).** Branch grvx64, test `tests/isel/rsxgrvx64.lisp` (`isel_rsxgrv_vp`, off
   unless `-DXSPE_TEST_RSXGRV_VP=ON`). The VP graphs are right on grvrun (`isel_rsxgrv`: 0 differences, loops
   included), but compiled by grvx64 a loop gives wrong outputs: test programs 63-65 (the counting loop with
   BRB) leave o[0] at its reset value (0 0 0 1) in some lanes, and program 70 (entry inside a loop) never ends.
   The fault is in `gx-theta` (`src/isel/grvx64.lisp`) or in how the VP graph's θ carries on/pend/steps (bools
   and u32s). Until it is fixed the test skips graphs with a θ, and the presenter (`psv-theta-p`,
   `src/sys/ps3/presentswgrv.lisp`) runs such programs on VP-RUN. Next: a small θ graph in grvx64.lisp's own
   test (a bool and a counter carried, lanes leaving at different trips) against grvrun.
8. **Random flow program 72 traps in RSXGRV-VP-GRAPH** (index out of bounds, reported at ctil
   prelude.lisp:182, a SETF expansion) with `rsxgrvx64.lisp`'s generator; `isel_rsxgrv`'s generator never hit it.
   This could crash the presenter. Reproduce: `cmake -DXSPE_TEST_RSXGRV_VP=ON build-sw`,
   `~/.cache/xspe-kitgate.sh ctest -R '^isel_rsxgrv_vp$'` in build-sw, then run
   `build-sw/tests/lower/isel_rsxgrv_vp` under lldb (`lldb --batch -o run -o bt`) for the C function; that run
   was stopped before it finished. Likely an `*RV-...*` table indexed by a target past slot 543 or a level at
   the limit (`rv-loop`, `rv-range`, `rv-mark-range`).
9. **Then** finish `isel_rsxgrv_vp`: an empty golden `tests/golden/isel_rsxgrv_vp.out` written from the run
   (operations and random programs already match VP-RUN at native after the cbank fix), and run it with
   `present_swgpu_grv` and `isel_grvx64` in build-v1 and build-v3 (`~/.cache/xspe-kitgate.sh ninja -C <dir>`
   first). Not yet done at v1 or v3 for any of the VP work. present_swgpu_grv(_reset) were not rerun after the
   cbank fix and the loop guard; the reset golden's "compiled 2" may change if the scene's VP has a loop.
10. **VP decisions, each with a proposal:** branches are predication; add γs that skip untaken regions only when
    a profile shows it matters. Dynamic cbank (a0-relative c[]) is a call-out; a VPGATHERDD plan on AVX2. BRA
    stays refused (Cg does not emit it). The cache key hashes all 2176 program words plus start and limit; keep
    it unless the per-draw hash shows in a profile. BRB/CLB bits are run-time values, not in the key; keep (one
    compile serves every pattern). The presenter zeroes sh-const 1872..2047 (FP-RUN's constants) so c[468..511]
    read 0 as in VP-RUN: confirm. The step-limit check inside loops matches VP-RUN exactly; drop it only where
    the trip bound proves the limit unreachable.

## Dynamic builds

Build models (`docs/build-models.md`). Branch `dynbuild`, worktree `~/lisp-ps3-dyn`.

1. **Finish the native-format pick in spec and profile builds** (commit "vk: WIP the native-format pick in spec
   and profile builds too"). Why: the user's rule is to always prefer the device's native formats, and the user
   chose a run-time pick for the baseline builds too. A device build stays check-free.
   - Done: both plans are compiled in every build whose format table is the spec's, `KIT_VK_FORMAT_PICK` is in
     `vklimits.h` for spec, profile and dynamic, and `present.c` enables BC and ASTC LDR as the device has them.
   - Where it stopped: the scoped test run was stopped before it ended, so no results are known and the goldens
     are not updated.
   - Next: run the tests below on lavapipe and look at each diff. On lavapipe (which has BC), the spec builds'
     present tests now sample DXT natively. Expect `present_texgpu`, `present_textrace` and
     `present_notexformat` to lose their "decoded on the GPU" lines; check that the pixels do not change, then
     accept the goldens.
   - `present_texbc` exists to test the GPU decode of random DXT blocks. Keep it on the decode path: pass
     `-DKIT_ENV=KIT_VK_OFF=VK_FORMAT_BC1_RGBA_UNORM_BLOCK,VK_FORMAT_BC2_UNORM_BLOCK,VK_FORMAT_BC3_UNORM_BLOCK` (see
     `present_texgpu_dynoff` in `tests/present/tests.cmake`). Then add a second test that samples natively.
   - The reference device (`host-vkp-format-features` in `src/present/hosts.lisp`) has every format, so the
     Lisp eval tests of a spec build now take the native plan. Check the eval goldens that print texture paths
     (for example `present_textrace`).
   - Commands. The maxwell present tests take about 45 minutes each, so leave them out unless the change
     touches them:

     ```sh
     cmake -S ~/lisp-ps3-dyn -B ~/.cache/dynbuild/b-ps3 -G Ninja -DXSPE_VK_GPU=1 \
         -DCPM_SOURCE_CACHE=$HOME/.cache/cpm -DXSPE_ENABLE_TESTING=ON
     ninja -C ~/.cache/dynbuild/b-ps3 ctil
     L=/usr/local/share/vulkan/icd.d/lvp_icd.x86_64.json
     cd ~/.cache/dynbuild/b-ps3 && env VK_ICD_FILENAMES=$L VK_DRIVER_FILES=$L ctest -R \
         '^(present_(gpu|texgpu|texbc|textrace|noformat|notexformat|gpu_dyn|texgpu_dyn|texgpu_dynoff)|rsx_plan|rsx_fmtdiff|maxwell_(formats|ticfmt|rtvk)|pm4_spec_tex|vk_bans)$'
     ```

   - Always set `VK_ICD_FILENAMES` and `VK_DRIVER_FILES` to the lavapipe ICD. Without them the presenter takes
     GPU 0, the Intel iGPU, whatever `XSPE_VK_GPU` says.
   - Then update `docs/build-models.md` ("Formats: the device's native format first"): spec and profile builds
     pick at run time too, and only a device build checks nothing.
2. **ETC has no host plan.** `vk-format-codec` (`src/isa/vk/format.lisp`) takes BC and ASTC LDR only, so ETC1 and
   ETC2 guests (PICA) are always decoded. Add ETC2 as a host codec (ETC1 data is valid ETC2 RGB8), with the
   same optional-format pick.
3. **Metal has no dynamic form.** Baselines and dynamic builds take the spec tables (apple7).
4. **The mobile and Apple generic GPU cost models have one member each** (`vkmobile` = Mali-G715, `applegpu` =
   M5). Measure an Adreno and an older Apple GPU through ucas, then run `tools/costmean/costmean.py`.
5. **The run-time floor refusal is untested.** No conforming device here is below the floor. A test could build a
   dynamic present with a raised floor (a test-only `vklimits.h`) and check the refusal message.


1. **The x86 EVEX tests.** Some x86 tests on main fail since the EVEX commits (`VMOVDQU32` unknown). Decide
   whether to fix the encoder or the tests.
2. **subleq.** The default variant (sq32), end of input as -1, and the stats golden file: confirm or change.

## Horizon IPC and hooks after the one-declaration change

* The 3DS kit fails to transpile on main: src/isel/a32x86.lisp:517 calls A32-UWIDTH-LEAF (defined in
  src/isel/guest-a32.lisp) as an undefined function in the isplans step. Not caused by the IPC change; it blocks
  the 3DS before/after measurement of defctr-command.
* NVN functions are declared only in the NVN area (src/sys/nx/nvn), which the Ounce does not load: the Ounce's hook
  summary no longer counts them among the functions with no body. No Ounce test was run after the change.

## Horizon IPC: hand declarations against the dumps

The stub import of 2026-12-10 ([ALLIPC], [SWGHIDRA] in docs/refs.md) compared xspe's hand-written commands with the
Switch-Ghidra-Guides dumps; these 26 differ. Ours were kept; each may be a bug in our declaration (ngc's 0x24
against 0x18 would refuse a real request) or in the dump (its buffer_entry_sizes are often a suspect 0x301).
Check each against the SDK's or the sysmodule's code before changing it.

* nn::account::IAccountServiceForAdministrator [52] TrySelectUserWithoutInteraction (ns1/23.0.1): in 0x1, the dump 0x8
* nn::account::IAccountServiceForAdministrator [140] ListQualifiedUsers (ns1/23.0.1): in 0x0, the dump 0x8
* nn::account::IAccountServiceForAdministrator [401] GetPinCodeLength (ns1/23.0.1): in 0x0, the dump 0x10
* nn::account::IAccountServiceForApplication [52] TrySelectUserWithoutInteraction (ns1/23.0.1): in 0x1, the dump 0x8
* nn::account::IAccountServiceForSystemService [52] TrySelectUserWithoutInteraction (ns1/23.0.1): in 0x1, the dump 0x8
* nn::account::IAccountServiceForSystemService [110] StoreSaveDataThumbnail (ns1/23.0.1): in 0x10, the dump 0x18
* nn::account::IAccountServiceForSystemService [140] ListQualifiedUsers (ns1/23.0.1): in 0x0, the dump 0x8
* nn::account::IAccountServiceForSystemService [401] GetPinCodeLength (ns1/23.0.1): in 0x0, the dump 0x10
* nn::am::service::IApplicationFunctions [320] Unknown320 (ns1/23.0.1): out 0x0, the dump 0x2
* nn::am::service::IApplicationFunctions [321] Unknown321 (ns2/23.0.1): out 0x0, the dump 0x1
* nn::am::service::ILibraryAppletAccessor [90] Unknown90 (ns1/23.0.1): in 0x0, the dump 0x20
* nn::audio::detail::IAudioInManager [5] OpenAudioInProtocolSpecified (ns1/23.0.1): buffers [0x21,0x22], the dump [0x5,0x6]
* nn::fssrv::sf::IFileSystemProxy [632] TestExternalKey (ns1/23.0.1): in 0x0, the dump 0x20
* nn::fssrv::sf::IFileSystemProxy [800] GetAndClearErrorInfo (ns1/23.0.1): out 0x80, the dump 0x0; buffers [], the dump [0x1A]
* nn::nfp::detail::IUser [25] StartDetectionWithFilter (ns1/23.0.1): in 0x8, the dump 0xC
* nn::ngc::detail::IService [1] Check (ns1/23.0.1): in 0x24, the dump 0x18
* nn::ngc::detail::IService [2] Mask (ns1/23.0.1): in 0x24, the dump 0x18
* nn::ngc::detail::IService [4] Check2 (ns1/23.0.1): in 0x24, the dump 0x18
* nn::ngc::detail::IService [5] Mask2 (ns1/23.0.1): in 0x24, the dump 0x18
* nn::prepo::detail::ipc::IPrepoService [10106] SaveReport (ns1/23.0.1): in 0x8, the dump 0x10
* nn::prepo::detail::ipc::IPrepoService [10107] SaveReportWithUser (ns1/23.0.1): in 0x18, the dump 0x20
* nn::prepo::detail::ipc::IPrepoService [20102] SaveSystemReport (ns1/23.0.1): in 0x8, the dump 0x10
* nn::prepo::detail::ipc::IPrepoService [20103] SaveSystemReportWithUser (ns1/23.0.1): in 0x18, the dump 0x20
* nn::prepo::detail::ipc::IPrepoService [90100] GetStorageUsageOld (ns1/23.0.1): out 0x10, the dump 0x8; buffers [], the dump [0x6]
* nn::socket::sf::IClient [32] RegisterResourceStatisticsName (ns1/23.0.1): in 0x8, the dump 0x10
* nn::streamplay::IUserShimScopedObject [9] GetWorkBufferSizes (ns2/23.0.1): in 0x2, the dump 0x8

## Switch lle

Where the nx lle boot (Hekate -> Atmosphère -> Horizon's sysmodules on the
modelled T210) stopped, branch `nxlle`, 2026-12-09.

### Harness

- Build the kit only through the gate (RAM is short):
  `~/.cache/xspe-kitgate.sh ninja -C build-nxlle kit.nx.a57.lle`.
  The build directory's `XSPE_A32_MODELS` is now `a9sys;arm7tdmi`
  (src/sys/nx/machine.cmake replaces an old `arm7tdmi` cache entry).
- Run: `T=7200 SD=$HOME/.cache/nxmle/sd-cal3.simg ~/.cache/nxlle-runs/run.sh NAME 20000 2`
  (copies the kit first, `--no-gpu`, log in `~/.cache/nxlle-runs/NAME.log`; a
  full run is about 70 minutes, usb's init about 10-25 minutes in).
- Service map: `python3 ~/.cache/nxlle-runs/svcmap2.py NAME.log > NAME.map`,
  then `diff fd98.map NAME.map` (fd98 is the reference before this work).
  Delete the logs once read (they reach 200+ MB); keep the maps.
- Useful greps: `nx soc: XUSB`, `i2c: 18h`, `nx soc: APE`, `APE mailbox`,
  `nx adsp`, `asid 000E` (usb), `svc 26` (Break, its buffer follows).
- Scoped tests: `ctest -R 'a32_(a9|v4t|v5|v6|two|vfp|sync|prog)$|nx_soc'`
  in build-nxlle (pass). `dev_gic` fails on this branch without changes to
  src/dev/gic (pre-existing).

### usb (first blocker)

- Done: XUSB padctl/IPFS/PCI config/xHCI/device windows from the TRM
  (tools/t210gen -> src/dev/tegra/gen/xusb.lisp, src/dev/tegra/xusb.lisp):
  the device's PCI ID read, the UPHY PLL polls and EP_RELOAD now pass. usb's
  host side (7009_0000h) is never touched in these runs; the host Falcon's
  start is HLE (USBSTS.CNR) and its mailbox is not answered.
- Then usb probed the BM92T36 PD controller (I2C1 18h), got no acknowledge
  and aborted (run xu3: map identical to fd98's, usb GETs fatal:u).
- WIP on main (commit "WIP dev/i2c: the BM92T36"). **Pending issue: with it the boot is worse than fd98** (usb stops after usb:pd/usb:pd:c and its dependants never start, see below); it is kept because power delivery must be modelled anyway, so resume from here: the part answers, but usb now
  registers only usb:pd and usb:pd:c and loops reading the alert pad (gpio
  session cmd 9, PK4) every 10 ms; hid, psc, fatal and the rest never
  start (ad4.map, ad5.map: worse than fd98). With PK4 low (ad3) it read
  ALERT_STATUS in a loop instead. The last change (a SYS_RESET reports a
  pull, ALERT bit 3, PK4 low while ALERT_STATUS is non-zero) was built but
  its run was stopped before usb's PD init: run it first.
- Next: find what usb's PD init waits for, from the I2C traffic only (no
  disassembly): which ALERT bits / STATUS1 bits after SYS_RESET (candidates:
  PLUGPULL, VSAFE (STATUS1 bit 10), SPDSNK) using [L4TBM92]'s state machine
  (bm92txx.c, around its alert handler) as the facts. If it cannot be
  settled, revert the PK4 drive or the part to get back to fd98's map and
  look at usb's fatal (result 265h) instead.

### audio (second blocker: ADSP)

- Done but never exercised (commit "WIP nx lle: the APE ... and the ADSP"):
  a9sys CP15/VFP, src/sys/nx/soc/ape.lisp (AMISC mailboxes, AMC EVP+ARAM,
  AGIC -> CCPLEX SPI 102/103), src/sys/nx/adsp (reset from CAR, bus, A9
  private GIC/timers, PL310, SMMU client AB8h). No run since usb changed
  reached audio's ADSP boot (ape1.audio.txt / fd98.audio.txt show the
  sequence: EVP writes at 702E_F700h, reset vector 8050_0000h, SHRD_MBOX[0]
  write, then a 5 s wait -> fatal 2153-1542).
- Next, once audio gets there: check `nx adsp: out of reset`, its
  exceptions (`nx adsp: exception`), `APE mailbox ... by the ADSP`. Expect
  missing Thumb-2 privileged forms (CPS, SRS/RFE, SUBS pc, lr) and the A9's
  MMU (only said once: short-descriptor walk needed if the firmware maps
  non-identity). Firmware may be run, never disassembled.
- Then the expected next blocker: acc:u1 for am.

## ctil

Data-oriented rework of ctil (branch `ctil-dod`, stopped after its first commit, `_setjmp`). Measured on
fbsd-srv, the ps3 cell hle kit's `kit.c` step with `CTIL_WORKERS=1` and `XSPE_CTIL_CACHE=OFF`: before, 677 s
cold (empty search cache: 584 user, 92 sys) and 84.3 s warm, 1.36 GB peak RSS; after `_setjmp`, 574 s cold
(0.6 sys) and 78.5 s warm, `kit.c` byte-identical both times. Profile (pmcstat, cold): `eval` 28 % self,
the setjmp's sigprocmask ~13 %, `hash_obj` + `equal` 9 % (EQUAL tables keyed on deep forms), the macro
expansion cache (`expand_form`, `hash_slot`, `macro_fn_of`) ~6 %; warm: `lw_let` + `store_join` 18 %.
Next, biggest first:

* `eval`'s hot path: the keyword test reads the symbol's name (`SYM_NAME(form)[0] == ':'`, 8 % of
  `eval`): a flag set when the symbol is made. `OBJ_LINE(form)` is 13 % of `eval`: a cons as one
  16-byte record {car, cdr, pos, xi}, `pos` a u32 index into a deduplicated (file, line) table
  (`CTIL_MAX_POSITIONS`, 0 = none), `cons` copying a cached current pos; cold special operators out of
  line, so `eval`'s frame shrinks.
* The macro expansion cache: per cons (`xi` above), an arena of {form, key, expansion} reset at each
  collection, instead of an EQ hash table.
* Strings (the user's design): a deduplicated immutable pool (symbol names, package and file names,
  literals) and a mutable pool for string objects, both static `.bss` arrays with named bounds; a
  string is a view {pos u32, size u32}, compared by both fields and hashed as the 64-bit view; no NUL
  terminators, printing through `%.*s` views. The names ctil compares (`sym_is`, `eval_sym_is`,
  `strcmp(SYM_NAME...)`, ~300 places, most in `lower.c`) become an X-macro list of tokens whose views
  are interned at start-up, so a comparison is one 64-bit compare.
* The type store is done (an SoA arena, `CTIL_MAX_TYPE_ENTRIES`; on rivulet, warm `kit.c` with one
  worker 98.2 s to 77.0 s). Note for the next measurements: the search cache's digest holds ctil's own
  binary, so the first run of a new ctil is cold; measure its second run.
* **The unix resolute does not compile under gcc 14.2 (Debian 13) with `-Werror`**, on main too: 222 of
  the 320 reader, eval, reject and lower tests fail on rivulet. 173 stop at a format truncation
  (`resolute/unix/unix.c:657`, `snprintf` of a path into 4096 bytes), 45 at array bounds
  (`resolute/unix/unix.h:585` and `:630`, a subscript of a `uint8_t[0]`). Fix the resolute, not the flags.
* Keep EQUAL hashing as it is: table slot order is iteration order (`%hash-pairs`), so a new hash
  function could change emitted C.
* Docs: an arenas/bounds section in docs/ctil.md (the 0 rule, index widths, how to raise a bound).

Harness in `~/.cache/ctildod` on fbsd-srv: `runkit.sh` (the kit step with any ctil binary), `measure.sh`
(cold + warm, identity against `kit.base.c`), `idrun.sh` (scoped tests, outputs kept per tag),
`bench.sh` (12 heavy tests one at a time), `ctil.base` (main's binary) and its profiles. Already failing
on main, before any change: `reject_weakfrozen` (the `*WT-MODE*` name clash with `src/core/audwt.lisp`)
and `isel_workers` (golden byte counts).

## Frames and the guest stack

* **A recompiler for the x86-64 guest.** The PS4's and the PS5's code runs in the interpreter only. The facts of
  `src/isa/x86/frame.lisp` (leaf frames; docs/relaxations.md) wait for it: an x86-64 to x86-64 pair, or an AOT path
  over a module's FDE ranges (rec.md, "Frames from .eh_frame").
* **Cold landing pads in an AOT recompiler.** `x86-frame-cold` gives each function's cold code; the AOT path (not
  there yet) compiles a landing pad and what only it reaches as one jump into its run-time path (the JIT or the
  interpreter), and its test throws and catches through a module of ours against the interpreter.
* **Frames of non-leaf functions.** `x86-frame-scan` stops at a call. To go on, the callee's facts must say which
  argument registers and which part of the caller's stack (above its CFA: the stack arguments) it reads, and that it
  keeps the callee-saved registers (its own CFI says where it saves them). With those, the caller's frame below the
  outgoing arguments stays private across the call.
* **The direct guest stack** (docs/relaxations.md, "The guest stack is always ours"). The declaration
  (`XSPE_MACHINE_ABI`, `XSPE_MACHINE_STACK_RAM`, `src/core/abi.lisp`) and the PS1 are done. Open:
  1. **A64 (the Switch).** A thread's stack is memory the HLE kernel gives (`src/sys/horizon/kernel`): declare its
     range, and in `src/rec/a64x86.lisp` hold SP's host address in the `:stack-host` register (RBP) the way
     `mips.lisp` does, its accesses `[rbp + off]` without the wide space's mask. First measure how many accesses
     are through SP on a game (the PS5's eboot has 26 % through RSP).
  2. **The host's stack pointer for the guest's.** `regmap-stack-host` gives RBP because a block's host calls (the
     interpreter's step, a device) would run on the guest's stack. An emitter that switches to a host stack around
     each call (the host's RSP saved in the context) could hold the guest's stack pointer in RSP and its frame
     pointer, where the CFI says a function keeps one, in RBP.
  3. **The other guests**, from rec.md and the code; none takes it by declaration alone today:
     * *N64* (VR4300, `mips.lisp` + `n64.lisp`): the same glue; needs `XSPE_MACHINE_STACK_RAM` (KSEG0 RDRAM, 4 or
       8 MiB), and the three machine hooks the PS1 has in `ps1.lisp` (`rec-sp-mode` in its run loop,
       `rec-stack-store-check` on its 32768 code lines, the link guard), plus `sp` as a sign-extended 64-bit
       register (the range test on its low word and its sign). A TLB-mapped stack stays generic.
     * *PSP* (Allegrex, `psp.lisp`): the same three hooks; its ABI (the PSP's EABI-like convention: `$4`-`$11`
       arguments) needs a `defabi`; user RAM at 08800000h in a power-of-two range (08000000h + 32 MiB).
     * *PS2* (R5900, `ps2.lisp`): the same hooks and an EE ABI `defabi` (64-bit registers); stacks in the
       scratchpad (70000000h) are common and would take the generic way.
     * *PPU* (PS3, `ppc.lisp`): its map is already flat (`[r9 + (wrap 32 a)]`, no RAM test), so the gain is one add
       an access; needs the ppc glue to follow r1 (`ppc64-elf` is declared).
     * *Gekko* (GameCube): no load or store has a plan yet (every access through the bus behind the BATs): first
       plans for loads and stores.
     * *Vita* (A32 → x86-64, `a32x86.lisp`): `aapcs32` is declared; the glue would follow R13 as `mips.lisp`
       follows `sp`, and the Vita's memory map must give the stack's range.
  4. **`XSPE_MACHINE_ABI` for the rest**: the PSP, the PS2, the GameCube and the Wii (PowerPC EABI), the Xbox (the
     i386 conventions of `src/sys/xbox/kernel/abi.lisp`) have no `defabi` yet; the HLEs of the PS3 (`lv2/abi.lisp`),
     the Xbox, the Vita, the PSP and the Switch (`nn/hook.lisp`) still read their own register lists, to be moved
     onto `abi-args` / `abi-results` when each is next touched with its tests (the PS4/PS5's `*hle-arg-regs*`, the
     CFI reader's stack pointer and the host register map already read `abi.lisp`).
* **x86-64 forms the decoder or the description lacks**: done 2026-12-10 (fe983d3f6, d2ff2a95e: L-95 to L-102);
  the PS5 game's modules reach no unread form. Stale on main: the `x86_vec` and `x86_semall` goldens, and the isel
  x86 tile goldens (`isel_x86alltiles`, `isel_x86tileof`, `isel_x86tiles`) were not rerun after the new forms.
* **Recompiled tests on the build's own CPU** (b09beb74b, WIP): the rec tests that run native code now load
  `XSPE_X86_BUILD` instead of the all-features `hostall.lisp` (the SIGILL of `rec_a64_x86`: a `vmovdqu64` on the
  i5-9400), and `rec-vmove-form` picks moves by their forms' CPUID tags. Open: run `rec_a64_x86`, `rec_cbc_x86`,
  `rec_vr4300_x86`, `rec_rsp_x86`, `rec_r3000a_ps1`, `rec_vmoves` to the end (each over 40 min of ctil from an empty
  plan cache), update moved counts, confirm `rec_cbc_x86`'s SIGILL had the same cause. Host features still tested by
  name: `src/isel/x86.lisp` (two places) and `src/rec/spux86m.lisp`; make them read the forms' tags.
* **A64 direct stack, groundwork**: 25-36 % of a Switch game's memory accesses go through SP (4 dumps,
  `~/.cache/ehframe/a64/count.sh`), 11-18 % of them pre/post-indexed. `isel:guest-effects` gives "base + constant"
  and the SP write-back but refuses `stp`; the shared stack code would be a new file used by the MIPS glue
  (`define-mips-block-glue`) and `define-rec-guest`. Decide first: a shared emit path from those facts, or an SP
  memory model in isel (new plan searches).

## Shared hooks: left when sce-hooks stopped (2026-12-10)

1. The recompiler's call glue (`REC-CALL-DECIDE`, `src/rec/n64.lisp`) does not use the hooks' clobber sets yet
   (6af178891, WIP); `rec_vr4300_ultra` and `rec_vr4300_x86` were not rerun after it.
2. One solver strategy (docs/rec.md, "Solver strategies"): the fold, `REC-CALL-DECIDE` and dethunking out of
   `src/rec/mips.lisp` into the shared layer; `DEFINE-MIPS-FOLD` as a fold built from any ISA's description, no
   per-ISA cases; dethunking of ret-only, jump-only, call-then-ret, chains, register-constant calls and rewritten
   thunks (inlined by the `:inline` cost decision, also for devirtualised slots), tested on MIPS and A64.
3. ~~RTTI on the Switch: discovery, `:via :vtable`, devirtualisation as facts, Itanium/MSVC tests, a
   measurement on /tank games~~ (branch rtti, 2026-12-10: the object model of each ABI in `src/core/abi.lisp`,
   the reader `src/core/rtti.lisp`, the fold `src/rec/devirt.lisp`, `:via :vtable` in `src/core/hook.lisp`;
   tests `core_rtti`, `core_rtti_none`, `rec_devirt`; docs/rec.md, "Devirtualisation"). Left:
   - the fold called by a translator (A64's first: `define-rec-guest` has no first-pass hook for it yet) and the
     guarded call's host code (compare the vptr or the slot's word, a direct call, the indirect one where it
     differs), then the target into the same call decision as a static call's (item 2: dethunking, `:inline`);
   - slots to recompiled entries (docs/relaxations.md, "Function entries are function starts");
   - the loaders give the reader its ranges and symbols (Horizon's NSO/NRO loader: the `_ZTV` exports and the
     type_info classes' `_ZTV` imports; Orbis's, the PS3's, the Vita's), each machine its `define-rtti`;
   - `:via :vtable` in a platform's ways (the Switch's `*hook-nx-vias*`) and its install (the slot rewrite);
   - the fold made for the other ISAs whose symexec it reads (PowerPC, A32, x86-64: its memory operands through
     ModRM are not one GPR plus a constant yet);
   - the PS2's/PSP's g++ 2.x object model, if a source is found (mips-o32 has `:object-model nil`); the relative
     vtable variant has no test image yet; MSVC 32-bit (absolute references, no pSelf) is not described;
   - the reader's lookups are linear (a class, a vtable by address): a table by address before a game's
     thousands of vtables are read at load time.
4. The libultra sites and calls measured on a real N64 game with the n64 kit.
5. `hook-layout` under the ABI `none`: no facts (a hook there must declare `:clobbers`, already refused otherwise).
6. Syscall-like hooks: the bound site's host code (a jump to the hook's own entry, guarded on the
   program-patchable table entry still being the HLE's) and the dispatch's dead writes dropped (t2's target, t1's
   selector in the delay slot: caller-saved under the ABI, nothing before the call reads them; the `rand` stub
   `addiu $10,$0,160; j $10; addiu $9,$0,47` compiled with no write to $9/$10), in the shared strategy (the delay
   slot from `defcontrol` :delay). Decision and counts are in place (docs/rec.md, "Syscall-like hooks").
7. Invariant registers in the generic fold (user, 2026-12-10): registers with a value known at load (the PS-X
   EXE header's gp0 at +14h [PSXSPX] "CDROM File Formats"; a MIPS ELF's `_gp`; PowerPC EABI's r13/r2 small-data
   bases `_SDA_BASE_`/`_SDA2_BASE_` on the GameCube/Wii; the PS3's TOC r2 per module from the OPD; an ARM static
   base) or set once and kept (learnt the first time the program sets it). The loader declares them in hle mode
   only (mle/lle keep nothing unless observed); `src/core/abi.lisp`'s reserved registers (gp, TOC, SDA) name the
   candidates. The fold seeds every block with them, so `lw $x,off($gp)` is a constant-address access. Guarded:
   a write to the register (seen when a block is formed, or from an HLE body or exception path) drops the fact and
   the blocks compiled under it (the code-line/inline-site mechanism), or the block checks the register at entry
   where the solver judges that cheaper. Generic: core/fold read the facts, platforms declare them. Docs: rec.md
   "Solver strategies", relaxations.md (if broken: none, guarded; cost: recompiles when it changes). Measure on a
   PS1 game: $gp-relative accesses, and how many became constant-address.
8. Failing on main when sce-hooks stopped, not from its change: `ps5_pad`, `ps5_audio`, `ps5_rudp`, `ps5_fiber`
   (ctil: `HLE/..._NID_POSTFIX` / `HLE/NID-...` have no runtime definition), traced to the "_nid_postfix names
   registered under the plain name's NID" change.

## MIPS -> x86-64 recompiler flaws (branch mips-flaws, stopped 2026-12-11)

Measured on Vib-Ribbon (Europe), 3000 frames, `game.pad`, in the configuration of docs/rec.md ("Measuring"):
user 15.24 s and 15.08 s (two runs; instructions 926897460, draws 1081686, pixels 407199709, flips 2411, BIOS
calls 451710). pmcstat (3.5 M samples): the recompiled code is 9.3% of the time; with the interpreter calls it
makes, 26%. The rest is the run around the blocks. None of these is fixed yet; the first is written but not
verified.

1. **Time charged per instruction after the block** (`rec-account` 20.5%, `fetch-cycles` 14.8%, part of
   `ps1-cpu-charge` 4.4%): each native instruction's fetch goes through the I-cache model in C, one call each,
   with ctil's 128-bit checked arithmetic (`*now*` added without `wrap`, `fetch-cycles` returning an untyped sum).
   WIP (not built into a run, not tested): a whole block charged at once where its fetches cost one known value
   (`r3k-icache-hits-p`, `sys.ps1::fetch-run-cycles`). Left: verify identity and time; type `fetch-cycles` and the
   run loop's `(+ *now* worst)` so that ctil emits 64-bit code; the notion as a declared fact (a machine's "run of
   fetches is steady" test) for the other machines that charge time (MD, GBA, DS).
2. **The run loop per block** (`ps1-run` 17%): 42.8 M entries, only 16.6 M through links. The block table probe
   (`rec-slot`) misses the data cache (a 2^20-slot table); `rec-may-run-p`, `rec-code-check`, `rec-sp-mode` run
   every entry.
3. **Register jumps are outside blocks** (JR, JALR): the block ends before each, and the run loop steps the jump
   and its slot in the interpreter, then looks the target up. A block could hold the jump with its slot and
   exit through its cell, whose link test already compares the pc (a one-entry cache per return site). Generic:
   `rec-delay-branch-p` with a target from a register (block.lisp, `define-mips-block-glue`).
4. **Stores in blocks call the interpreter** but those through `sp`: the PS1 gives `define-rec-ram-write` no step.
   The PS2's steps fit (`(:code :sys.ps1)` after the RAM steps); `rec-step` must then leave the block after an
   interpreted instruction that sets SR.IsC, so that native stores and loads never run isolated.
5. **Device exits and steps for events**: 13.8 M device exits and 33.5 M steps for an event (80 M stepped in all).
   Polling loops on I_STAT/GPUSTAT go block, exit, step, block. Open: a declared idle/poll loop (the N64's
   `define-rec-self-loop` covers only a branch to itself).
6. **Load delay through the state** (example: `lw v0,16(sp); nop; addiu v0,v0,-1`): each load writes ldv and ldr,
   and the next instruction copies ldv to lfv and the GPR and clears ldr: five memory operations per load. The
   ldr writes are dead when the landing is in the same block; the value is already in a host register.
   Generic: dead state writes over `defcontrol` :load-delay (block.lisp's `define-rec-fields-backward`).
7. **Aliases flushed before every access**: `rec-flush-dirty` runs on the fast path of each load and store; only
   the interpreter's way needs the state. Move the flush into the out-of-line path (mips.lisp).
8. **Code-line test on each store through `sp`** (lea, sub, shr, movabs, cmp per store): hoist one test per block
   for the lines its `sp` offsets touch, or a relaxation that the stack range holds no code.
9. **Branch condition through memory**: SETcc, store to nnpc, reload, NEG/AND/ADD, three stores of pc/npc/nnpc.
   The condition could stay in a register (CMOV or Jcc) when the slot is native.
10. **Links reload everything**: a link pops, jumps, and the next block pushes, loads its aliases and computes the
    stack host register again. A loop of two blocks pays this each iteration (a busy-wait counter loop is the
    hottest recompiled code, 2.1%).
11. **No store-to-load forwarding** (`sw v0,16(sp); lw v0,16(sp)`): open in docs/rec.md "Solver strategies".
12. **Constant addresses not folded**: `lui v0,0x8004; lw v0,0x2968(v0)` writes v0's constant back, adds the
    offset and runs the RAM range and alignment tests at run time, though the fold knows the address. The fold's
    known values should reach the address plan (the RAM tests then hold at translation time). `$gp`: the game's
    `gp` is 0 at Exec (the BIOS log), so item 7 of "Shared hooks" gives nothing here.

## Recompiler strategies

The audit is docs/rec.md, "Solver strategies". Each step is one commit with no change of behaviour, verified by
the rec tests of each recompiler it touches. The shared code reads declared facts only, never which ISA, host or
console it is.

Steps 1 to 10 are done (2026-12-10); the batch of rec tests that checks them is in "Test status" below. What
is left of each:

1. **Address-keyed run loops**: done (`define-rec-run-loops`, guest.lisp; the PPU on three hosts, A64, cbc).
2. **Code lines**: done for the N64, PS1, PS2 and PSP (`define-code-watch`, core/mem.lisp;
   `define-rec-code-check`, block.lisp). Open: the GameCube (`sys/gc/bus.lisp`, its own `define-code-lines`), the
   Mega Drive (`sys/md/mem.lisp`), the GBA and the DS (their `bus.lisp`): each keeps its own protocol.
3. **Budget-fit run loop**: done for the PS2 and the PSP (`define-rec-slice-steps`, block.lisp). Open: the N64's
   and the PS1's loops (time budgets; the N64's self-loops and RSP thread).
4. **Block-boundary state**: done (`defcontrol :carried`, `rec-boundary-clear-p`) for the PS1, PS2 and PSP.
5. **Step bodies**: done (`rec-step-body-of`, `define-rec-step-entry`, guest.lisp; the PPU's parts are in ppc.lisp
   once for its three hosts).
6. **The npc walk of block ends**: done for A64 and cbc (`rec-names-npc-p`, `rec-always-raises-p`). Open: the
   PPU's predicate reads its effects list (PPU-WRITES), which also finds its HLE hooks.
7. **Summary lines**: done (`rec-say-blocks`, `rec-say-chains`, `rec-say-mips-code`).
8. **Memory access lowering**: done for the PS1, PS2 and PSP (`define-rec-ram-read`, mips.lisp). Open: the N64's,
   which needs a sign-extension step and the byte swap on both hosts.
9. **Flag liveness**: the backward pass is block.lisp's (`define-rec-fields-backward`), A32 gives its hooks. Open:
   PPC CR/XER, A64 NZCV, m68k CCR to give the hooks.
10. **Idle loops**: the self-loop's recognition is mips.lisp's (`define-rec-self-loop`), the N64's only use.
    Cycle accounting stays glue: the PS1's and the Mega Drive's share no step (docs/rec.md).
11. **AOT value numbering** (`aot.lisp`): open. The pass reads cbc's opcode numbers (`aot-opt-pure-p`) and its
    operand fields; it needs purity (no effect, no raise) and the operands from the description first, a change
    of behaviour to test on its own, not an extraction.

**Test status (2026-12-10, one batch, fbsd-srv i5-9400).** Pass: rec_vr4300_x86 (47 s from empty caches, 8.5 s
warm; it ran over 69 minutes on one core before the PCLMULQDQ tile cap and the ctil EQUAL fix), rec_vr4300_i486,
rec_vr4300_ultra, rec_rsp_x86, rec_vmoves, rec_threads, rec_search, rec_r3000a_ps1, rec_m68000_md, gc_rec, gc_rec_same,
gc_code, gba_rec, gba_rec_same, gba_rec_lines, gba_rec_links, nds_rec, nds_rec_links and nds_rec_same (the GBA's and
the DS's after the kit.cmake fix for guest-a32.lisp). Golden differences: rec_a64_x86, rec_cbc_x86, rec_diff,
rec_r5900_ps2 and rec_allegrex_psp. In each one, every program still says "same" (the recompiled run equals the
interpreted one), but the random programs differ from the golden's. Their output is byte for byte the same as on
main with the build fixes alone (no extraction), so the strategies did not change it. The cause is b09beb74b: the
rec tests now take the build CPU's selection (XSPE_X86_BUILD: skl cost model, no AVX-512), so the covered
instructions, and with them the programs the tests draw, follow the machine. Open: decide whether those goldens are
remade per machine, or whether the program draw is made independent of the plans. b09beb74b's AVX-512 SIGILL is
gone: rec_a64_x86 and rec_cbc_x86 run to the end on the i5-9400. rec_a64_x86 takes 35 to 40 minutes: A64-NAMES
(tests/rec/a64diff.lisp) canonicalises every covered instruction again for each random instruction.

Not in this list: the fold, the call decision, dethunking and hooks (sce-hooks); the direct stack and leaf frames
(ehframe-leaf).

## xcc

[tools/xcc/README.md](../tools/xcc/README.md), "The cc command line".

1. **No warnings.** xcc gives errors only. `-Wall` and `-Wextra` are taken and give no warning (the maintainer's
   choice, 2026-12-11), so a build of xspe with xcc shows none of what gcc or clang would say. To do: the
   warnings that the tree's own C needs most (unused objects, a conversion that loses bits, a missing return), each
   from the tree and the type checker of `parse.c`, and each named as gcc names it, so that `-Wno-NAME` turns it
   off.
