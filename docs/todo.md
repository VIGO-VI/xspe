# Open work and open decisions

Items that are known and not done yet, each with what to do and why. When an item is done, remove it, and say so
in the commit that does it.

## Index

* [The bus](#the-bus)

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
