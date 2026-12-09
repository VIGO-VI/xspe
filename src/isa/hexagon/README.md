# src/isa/hexagon: the Qualcomm Hexagon DSP

Package `ISA.HEXAGON`. Hexagon as a guest ISA at the user level: the
scalar instructions of V5 to V85, packets and their rules, an
interpreter. There is no machine yet: the tests load the description
alone (tests/isa/hexagon). Every encoding, syntax, attribute, version and
the semantics of each instruction come from QEMU's copy of Qualcomm's
tables ([QEMUHEX]) through `tools/hexgen` (`gen/`, committed); what the
tables cannot say is written in Lisp here.

## Models

One file a version, `model/vNN.lisp` (`defhexmodel`): v5, v55, v60, v62,
v65, v66, v67, v68, v69, v71, v73, v75, v79, v81, v83, v85. A model has the
instructions whose `:since`/`:removed` (tag_rev_info.c.inc) take it in,
and its own control register masks (USR's FPSAT bit is writable from V79).
The build's models are `xspe_isa_models(hexagon ...)` in `files.cmake`
(v73). The HVX vector length of each model is *(unverified)*: the V73
PRM does not give it.

## What is modelled

- Packets: parse bits, up to four words, the duplexes (two
  sub-instructions in a word, the 15 duplex classes), the extender
  (immext) and the extended operand of the next instruction, the loop-end
  bits (endloop0, endloop1, both), slot assignment and its refusal.
- Packet semantics: every read sees the state before the packet; writes
  are logged and committed at the end; `.new` registers (the producer
  found as QEMU's decoder finds it), `.new` predicates, `.new` stores;
  predicate writes AND together; two stores in one packet (slot 1 first),
  a slot 1 store before a slot 0 load (the load sees it);
  compare-and-jump split; the first branch taken wins, a call writes LR
  only then; a store or load that is not aligned is an exception.
- Registers: R0-R31 and pairs, P0-P3, the user control registers (SA0/1,
  LC0/1 with endloop, P3:0, M0/1, USR with sticky OVF and the immutable
  bits, PC, UGP, GP, CS0/1, UPCYCLE, FRAMELIMIT, FRAMEKEY, PKTCOUNT,
  UTIMER). The G and S register files are system mode's (below).
- Addressing: offsets, post-increment, circular (M and CS), bit-reversed,
  register offsets, absolute-set, absolute; allocframe and deallocframe
  with FRAMEKEY and the FRAMELIMIT check (exception 0x27).
- Exceptions: the V73 PRM's cause codes (Table 8-15): invalid packet
  0x15, two writes of one register 0x1D, a misaligned packet 0x1E, a
  misaligned load or store 0x20/0x21, stack limit 0x27.
- Classes: ALU32, ALU64, XTYPE (multiply, shift, permute, bit, complex,
  vector of halves and bytes), CR, J, JR, LD, ST, MEMOP, NV, the
  sub-instructions.

## Refused (counted, never wrong results)

An instruction the description cannot run is refused with a reason
(`refuse`, state.lisp): its execution stops with exception
`+exc-refused+` and the reason. In v73 (`hex-refusal-count`): 612 HVX,
10 floating point (sffma :scale and :lib, sfrecipa, sfinvsqrta,
sffixupn/d/r, dfmpyfix, dfmpyhh), 6 other semantics (pause, unpause, trace, dczeroa,
break, cabacdecbin's index). At run time (sys.lisp) the system mode
refuses: tlbpp, a second TLB match (QEMU's imprecise 0x44), setimask
and setprio of another thread, an interrupt to the guest through the
L2VIC (CCR.VV1-3), a tlblock or k0lock already held.

## Floating point (fp.lisp)

Single and double precision on core's IEEE primitives (docs/float.md):
add, sub, mpy, fma, fms, min, max, the compares, class, every
conversion. From the V73 PRM: USR.FPRND, the sticky flags and their
trap enables, min/max choose the number, conversions saturate with
invalid. From QEMU, where the PRM is silent: the default NaN of all
ones, tininess before rounding, a NaN to an integer gives all ones, a
negative value to an unsigned integer gives 0 with invalid. The trap
follows the PRM (after the commit, a sticky flag with its enable):
cause 0xBF, event 0xB, ELR the next packet. QEMU traps before the
commit, only for a flag newly set: a QEMU idiosyncrasy, deviating from
the PRM.

## System mode (sys.lisp)

A state is one hardware thread. `sysmode` 0 is the user level alone:
the mode is User, an exception stops the run (stop 2). `sysmode` 1
(`reset-sys`) is the whole thread, from QEMU's system emulation
([QEMUHEX]; the V73 PRM describes the user level only):

- the S registers (S0-S15 the thread's, S16 and above the global ones,
  with QEMU's immutable bits) and the G registers; BADVA by SSR.BVS,
  IMASK of 16 bits before V81, GPCYCLE by SSR.CE;
- the modes from SSR (Monitor, Guest, User): a `:priv` instruction
  outside Monitor raises 0x1B, a `:guest` one in User 0x1A;
- events: SSR.EX and CAUSE, ELR, pc EVB + 4 * the event; a double
  exception (cause 3, DIAG); trap0 and the faults to the guest with
  CCR.GTE and CCR.GEE (GSR, GELR, GBADVA, pc GEVB + the offset); rte;
  trap1's virtual instructions (vmrte, setie, getie, spswap) with CCR.GRE;
- the TLB (`tlbn` entries, 128 as QEMU's v73 configuration): tlbw,
  tlbr, tlbp, tlboc, ctlbw, tlbinvasid, the locks; with SYSCFG.MMUEN the
  fetch, loads and stores are translated, a miss is event 4 (0x60, 0x61)
  or 6 (0x70, 0x71), a permission 0x11, 0x12, 0x22-0x25 with BADVA0/1;
- interrupts: IPENDAD (V81: IPEND, IAD), IMASK, SYSCFG.GIE, SSR.IE;
  swi, cswi, ciad, siad, iassignw, iassignr, getimask, setimask,
  setprio; taken before a packet (pc EVB + 4 * (16 + n)); `raise-irq`
  is the machine's;
- threads: wait (stop 4, out at an interrupt), stop (stop 5); start,
  resume and nmi are requests to the machine (`startmask`,
  `resumemask`, `nmimask`); the cache, L2 and tag instructions do
  nothing, their reads give 0, as in QEMU.

## Files

| File | Contents |
|---|---|
| `package.lisp`, `model.lisp`, `model/*.lisp`, `files.cmake` | the package, `defhexmodel`, the models, the build's models |
| `state.lisp` | the CPU struct (registers, logs, the packet), the exception and refusal codes, memory |
| `csem.lisp` | C trees of the tables lowered to Lisp with C99's typing |
| `macros.lisp` | the f-macros of the semantics (QEMU's macros.h as facts) |
| `ctrl.lisp` | control register reads and writes by version |
| `fp.lisp` | floating point: USR's rounding and flags, the trap, the F2 instructions |
| `sys.lisp` | system mode: S and G registers, modes, events, the TLB, interrupts, the system instructions |
| `defhex.lisp` | `defhexinsn`, operands, immediates and their extension, the instruction tables |
| `gen/insns.lisp`, `gen/hvx.lisp`, `gen/tables.lisp` | generated by `tools/hexgen` |
| `packet.lisp` | the packet decoder, slots, `.new`, shuffle, commit, step and run |
| `asm.lisp` | an assembler of packets (tests) and `hex-render`, an instruction's text |

## Tests

`ctest -R hexagon`:

- `hexagon_sem`: semantics and packet rules on hand-worked values (181
  checks: read before write, `.new`, two stores, endloop, immext,
  circular and bit-reversed, USR overflow; system mode: the modes,
  events, double exception, guest trap0, rte, the TLB and its faults,
  interrupts, wait; floating point: rounding modes, flags, NaNs,
  conversions, the trap).
- `hexagon_enc`: two packets for each scalar and duplex instruction of
  v73 (encgen.lisp) against llvm-mc's text ([LLVMMC-HEX], encref.py,
  encref.lisp): every packet decodes to its instruction and every text
  llvm-mc gives is ours (23 packets llvm-mc refuses).
- `hexagon_qemu`: the programs of `qprog/` against qemu-system-hexagon's
  final registers ([QEMUHEX-RUN], qemuref.py, qemuref.lisp; a QEMU
  11.2.0-rc1 built here); 9 programs, 45 registers each, all the same.
  The sys* programs run from reset in system mode. `sys.s`: EVB, tlbw,
  a translated load, tlbp, a TLB miss, rte to User, trap0. `sysprv.s`:
  a privileged instruction in User mode (0x1B). `sysswi.s`: swi, then
  interrupt 1. The FreeBSD package qemu-system-hexagon 11.1.2 has two
  QEMU idiosyncrasies there, which deviate from its own source: no
  privilege check in User mode, and an interrupt sent to EVB + 8.
- `hexagon_vers`: v5, v66 and v79 loaded together: which has which
  instruction, an illegal packet before V60, USR's FPSAT from V79.
- `hexagon_regen` (with `-DXSPE_REGEN=ON`): a fresh hexgen run equals
  `gen/`.

The reference files are committed: the tests need neither LLVM nor QEMU.
To make them again: encgen.lisp through `ctil --eval`, then `encref.py
WORDS llvm-mc23`; `qemuref.py 23 qprog/*.s`.

## Next

- HVX: the 664 instructions are in `gen/hvx.lisp` and refused; the
  vector registers, `.tmp`/`.cur` loads and the vector length per model.
  The V73 PRM does not give the length. QEMU's machine configurations
  (hw/hexagon/machine_cfg_*.h.inc) give `hvx_vec_log_length` 7 (128
  bytes) for every board and simulator configuration, except V66G_1024's,
  which holds 0x80: the bytes, not their log. The aDSP machine needs no
  HVX (src/sys/adsp/README.md).
- The floating-point library instructions (recip/invsqrt
  approximations and fixups, sffma :lib and :scale, dfmpyfix, dfmpyhh).
- Several threads sharing the global S registers, the L2VIC and the
  QTimer, in the aDSP machine (src/sys/adsp).
- A recompiler after the interpreter.
