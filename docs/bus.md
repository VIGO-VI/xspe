# The bus: a machine's memory map under an ISA

## Index

* [The layer](#the-layer)
* [DEFBUS: an ISA's bus](#defbus-an-isas-bus)
* [Each ISA's bus](#each-isas-bus)
* [DEFBUSMAP: a machine's map](#defbusmap-a-machines-map)
* [The window inline](#the-window-inline)
* [The MMIO mechanism](#the-mmio-mechanism)
* [Measurements](#measurements)
* [Not done](#not-done)

## The layer

An ISA whose machines have devices in the address space has a build switch, `XSPE_<ISA>_BUS`
(`cmake/switch.cmake`: `mips-bus`, `a32-bus`, `i386-bus`, ...), which the machine's `machine.cmake`
sets. With it on, the ISA's files load `src/isa/<isa>/bus.lisp`. Core's `mem` and `set-mem` in the
instructions then reach the machine's bus functions instead of the flat memory. With it off, the
accesses are the flat memory's, inline, and pay nothing for the bus. The Z80 and the GBSM83 always
load their bus, as each of their machines has devices on it.

`src/core/bus.lisp` holds the layer's forms, and its header is the reference. `src/core/mem.lisp`
holds the expansion of an access through a bus (`bus-access-form`).

## DEFBUS: an ISA's bus

Each `src/isa/<isa>/bus.lisp` is one `defbus` form and the rest of the ISA's interface to its
machine:

```lisp
(defbus PREFIX STATE &key order addr-width sizes fetch peek lanes pairs
                          addr-mask space args addr-arg defmem bus)
```

It defines `PREFIX-readN` and `PREFIX-writeN` (N in `sizes`), and `PREFIX-fetchF` and `PREFIX-peekP`
when `fetch` and `peek` are given, with the flat memory as their bodies, so an ISA's tests print the
same with the bus as without it. They are declared notinline: the machine defines them again, and
ctil and ECL call the machine's definitions. `defbus` also declares the ISA's memory again with the
bus (`defmem :bus`), and keeps its flat path in the memory's plist (`:busflat`) for the machine's
map and for the inline window.

| Key | What it says |
|---|---|
| `:order` | the byte order: a keyword or a model form |
| `:addr-width` | the address's width, as `defmem`'s |
| `:fetch F` | an instruction fetch, the F-bit read until the machine tells them apart |
| `:peek P` | a read of the flat memory with no bus cycle and no effect (a decoder's look-ahead) |
| `:lanes (:sizes (8 16) :shift M)` | the writes of those sizes take the CPU's data lines, a 32-bit word |
| `:pairs (N)` | an N-bit access is two N/2-bit accesses through the bus, the low half at A in a little-endian order |
| `:addr-mask M` | the flat memory at `(logand a M)` |
| `:space BITS` | the core's wide space at A's low BITS bits |
| `:args ((x type) ...)` | parameters after the address that the flat memory does not read |
| `:addr-arg NAME` | the address parameter's name (default `a`) |
| `:defmem nil` | no `defmem`: the ISA's memory calls the bus itself |
| `:bus` | `defmem`'s `:bus` value, when it is not PREFIX (a model form) |

## Each ISA's bus

Every `src/isa/*/bus.lisp` is on `defbus`. Each port kept the C that ctil lowers for the bus
functions byte for byte (a lowering of each function, before and after, compared), except the
parameters' C names of MIPS and Hexagon (below).

| ISA | `defbus` | What is special | Its own functions beside |
|---|---|---|---|
| `a32` | `arm-bus`, `:le`, 8 to 64 | nothing: loads, stores and the step's fetch through `mem` | none |
| `a64` | `a64-bus`, `:le`, 8 to 64, `:space 39`, `:args ((ns u1))`, `:addr-arg pa`, `:defmem nil` | physical accesses after translation (`mmu.lisp`), with the Security attribute NS; aligned (mmu.lisp splits an unaligned one into bytes); the a57 model only (`when-a64-has (:mmu)`) | `a64-excl-global`, the global exclusive monitor |
| `gbsm83` | `gbsm83-bus`, `:le`, 8, `:addr-mask #xFFFF` | one byte an M-cycle, in the hardware's order; always loaded | `gbsm83-bus-idle`, `gbsm83-irq-pending`, `gbsm83-irq-ack`, `gbsm83-stop` |
| `hexagon` | `hex-bus`, `:le`, 8 to 64 | physical addresses after the TLB; a packet's words read from memory, not the bus (no device holds code) | none |
| `i386` | `i386-bus`, `:le`, 8 to 128, `:pairs (128)` | the 128-bit accesses (SSE, FXSAVE) two 64-bit ones, low first: a machine defines 8 to 64 only | none |
| `m6502` | `m6502-bus`, `:le`, 8, 24-bit addresses, `:peek 8` | every bus cycle a call, dummy cycles included; the step's look-ahead a peek | `m6502-bus-idle` |
| `m68k` | `m68k-bus`, `:be`, 8 to 32, `:peek 16` | a 32-bit access is two bus cycles on the 68000, which a machine splits itself; the decoder's look-ahead a peek | `m68k-bus-iack`, the interrupt acknowledge cycle |
| `mips` | `mips-bus`, the model's order, 8 to 128, `:fetch 32`, `:lanes` | SB's and SH's data lines; the VR4300's bus through its data cache (`:bus`, a model form) | none |
| `ppc` | `ppc-bus`, the model's order, 8 to 64, `:fetch 32`, the model's GPR width | effective addresses: the machine translates (the 750's BATs), the fetch through the IBATs | none |
| `z80` | `z80-bus`, `:le`, 8, `:addr-mask #xFFFF` | always loaded | `z80-io-read8`, `z80-io-write8`, the I/O ports |

`defbus` names its parameters in the ISA's package, as the hand-written functions did. MIPS and
Hexagon had moved to `defbus` with the parameters in core's package; their C parameter names are
the ISA's again (`p_mips__a` for `p_core__a`). Nothing else of their C changed.

## DEFBUSMAP: a machine's map

A machine defines the bus functions again by hand (the PS1's `src/sys/ps1/bus.lisp`: mirrors, bus
errors, lanes, a cost a word), or from its map, declared once:

```lisp
(defbusmap PREFIX STATE :order ORDER :sizes SIZES
  :devices ((NAME BASE SIZE :read RFN :write WFN [:share S]) ...))
```

`(RFN offset bytes)` gives the value, `(WFN offset bytes value)` writes. RAM that the map names
among its devices is `(NAME BASE SIZE :ram t)`: the flat memory, with no device call (the DSPs'
VTCM, 2 MiB at `09c00000h` between the fast L2VIC and the other devices). The bus functions
compare the window of all the devices (the RAM aside), then each device's range, and call the
device or the flat path that `defbus` declared. The aDSP's and cDSP's map
(`src/sys/adsp/dev.lisp`) is the only one so far.

## The window inline

A kit is built for one machine, so its map is a constant of the build. ctil lowers a function after
every file of the build is loaded, and expands the function's macros then ([ctil.md](ctil.md)). So
an ISA's `mem` and `set-mem`, written before the machine's files, expand with the machine's
`defbusmap` known. Through a bus whose map is known, an access is:

```lisp
(let ((a (wrap 32 A)))
  (if (< (wrap 32 (- a LO)) SPAN)      ; the window of all the devices
      (PREFIX-readN a)                ; the bus function: the devices' decode
      (mem-read N a ORDER)))          ; RAM: the flat memory, no call
```

A RAM of the map inside the window adds its compare to the window's, `(and (< ...) (not (< ...)))`,
so an access there (the VTCM's) pays two compares and no call, and an access below or above the
window pays one. A map of one device (`*bus-inline-decode-max*`, 1) has its device's call in place
of the bus function's: the window is the device's range, so the decode adds no compare. A larger map keeps the
decode in the bus function, as its accesses are rare and each access site would otherwise hold
every device's compare.

The result is the call's, as the bus function compares the same window first. An expansion before
the map is known is the call. ECL compiles each file as it loads, so the ECL oracle runs the calls,
with the same results. A machine that defines its bus by hand has no map, and its accesses stay
calls: the PS1, PS2, PSP and N64 (MIPS), the GBA and DS (`a32`), the GameCube (`ppc`), the Mega
Drive (`m68k`, `z80`), the NES and Atari 2600 (`m6502`), the Game Boy (`gbsm83`), the Xbox and Q35
(`i386`), the Switch (`a64`, `a32`).

## The MMIO mechanism

How a device access reaches the device is chosen per guest and host pair at build time
(`bus-mmio-mechanism`): a call (above), or a host fault on a device page mapped with no access, the
handler decoding the faulting host instruction. No host can take the fault yet, so every pair uses
the call. The header of `src/core/bus.lisp` lists what a host needs for the fault.

## Measurements

The build machine: an i5-9400, FreeBSD 15.1, clang 19, 2026-12-09.

| What | Cost |
|---|---|
| a host fault's round trip (a load from a `PROT_NONE` page, a `SIGSEGV` handler that sets the register and steps the pc) | 1135 ns |
| a call of a bus function that compares the window and returns, over a flat load | 0.9 ns |

The cDSP interpreter (`kit.cdsp.v68.lle --deterministic`, 4 million iterations of a loop of 2 loads and
2 stores in 3 packets, `~/.cache/hexagon/bench`), the user time, the least of 5 runs:

| Kit | User time | Over no bus |
|---|---|---|
| no bus (`XSPE_HEXAGON_BUS` off) | 2.80 s | |
| the map, each access a call of the bus function (main before the window inline) | 2.91 s | 3.9%, about 7 ns an access |
| the map, the window inline | 2.80 s | 0 |

The three kits are of one tree (main at "isa/hexagon: HVX's IEEE floating point", with and without this change). With the window
inline, the bus costs nothing measurable on RAM: the compare is in the noise of the interpreter's
packet (233 ns).

On a later main (with the VTCM in the map, here as RAM, `:ram`), the same loop: no bus 2.81 to 2.83 s,
the window inline with the VTCM's compare 2.88 to 2.89 s (2%), the window alone with the VTCM's
accesses through the call 2.86 s. The loop's addresses are above the window, so both pay one
compare; the 2% that the older tree did not show is not explained (the C compiler's layout of the
larger interpreter is the likely cause, not measured further). The same loop's accesses, 16 million of them, pay one compare each; a
device access pays the call as before.

No recompiler uses a map yet ("Not done"), so no recompiled path was measured.

## Not done

* No machine with a recompiler has a `defbusmap`: their buses are by hand. The MIPS recompiler
  (`src/rec/mips.lisp`, `src/isel/guest-mips.lisp`) reads a bus read as an effect, `(mips-bus-readN
  va)`. With a map, an access would be the window's `if` around the call, which the pair would need
  to read.
* No host takes a device access as a fault.
