# Open work and open decisions

Items that are known and not done yet, each with what to do and why. When an item is done, remove it, and say so
in the commit that does it.

## Index

* [The bus](#the-bus)
* [Media](#media)
* [Android](#android)
* [The CPU shader path (grvx64)](#the-cpu-shader-path-grvx64)
* [Older open questions](#older-open-questions)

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

## Media

[docs/media.md](media.md).

1. **ATRAC3 and ATRAC3plus through the media state.** libavcodec needs the stream's channel count and sample
   rate, and `host-media-open-config` does not pass them, so these two codecs cannot open yet. Add them with their
   first HLE user (the PS3's cellAdec).
2. **The first raw video engine: i915 MFX.** H.264 first, then JPEG, on the UHD 630. The H.264 slice header is
   described as data, and the per-picture MFX command sequence is in docs/media.md. Start it when no other work
   drives the same GPU, with the GPU rules (render node only, a timeout on each run, the kernel log checked after
   each run).

## Android

[docs/android.md](android.md).

1. **UBWC in the raw GPU writer (Adreno).** The android_sc buffers may be UBWC-compressed, and the raw writer
   writes linear bytes. On such a device the picture is wrong and the device can crash. Do not run on a device
   until this is fixed.
2. **Runs on a device.** Everything on a device is compiled only. First the rooted kit through `adb push` and
   `adb shell` (headless), then an APK (no manifest or packaging exists yet).
3. **XSPE_ANDROID_CPU.** Set `-mcpu` when the target phone is known.

## The CPU shader path (grvx64)

1. **Mask fusions** (`grv-host-fusions` on `:x86-lanes`).
2. **Polynomial transcendentals under the unsafe float model.** They are call-outs today.

## Older open questions

1. **The x86 EVEX tests.** Some x86 tests on main fail since the EVEX commits (`VMOVDQU32` unknown). Decide
   whether to fix the encoder or the tests.
2. **subleq.** The default variant (sq32), end of input as -1, and the stats golden file: confirm or change.
