# The recompiler's relaxations

The recompiler does not reproduce everything a guest could in principle observe. Where a platform's rules, its
ABI or how its programs are built make a behaviour impossible or irrelevant, the recompiler assumes it does not
happen, and uses that assumption to compile less code or to compile it better. This page lists every such
assumption: what is assumed, where (which guests, which mode), what it buys, and what happens when a guest breaks it
(a check and a fallback, or nothing: a wrong result). [rec.md](rec.md) describes the recompiler itself.

A relaxation is a fact handed to the solver (the recompiler's value analysis and cost model, [isel.md](isel.md)),
never a rule for one instruction sequence: a prologue, a thunk or a virtual call is simplified because the facts make
its effect nil or its target constant, not because its shape was recognised.

Status: **in place** (on main), or **in progress** with the branch that adds it. Update this page in the commit that
adds, changes or drops a relaxation.

## Index

* [Summary](#summary)
* [Code is read and execute only](#code-is-read-and-execute-only)
* [Read-only data is immutable](#read-only-data-is-immutable)
* [The guest stack is always ours](#the-guest-stack-is-always-ours)
* [Function entries are function starts](#function-entries-are-function-starts)
* [The class hierarchy is closed](#the-class-hierarchy-is-closed)
* [RTTI and vtables are intrusive](#rtti-and-vtables-are-intrusive)
* [Exceptions are cold](#exceptions-are-cold)
* [Hooks: effects and call sites](#hooks-effects-and-call-sites)
* [Observable state only at observable points](#observable-state-only-at-observable-points)
* [What is not relaxed](#what-is-not-relaxed)

## Summary

| Relaxation | Where | Buys | If broken | Status |
|---|---|---|---|---|
| Code is read and execute only | PS4/PS5, Switch/Switch 2 (W^X systems), the PPU | no code-write checks, no invalidation, AOT code kept for the whole run | JIT mappings go to the JIT path; a write into translated code is not seen | in place (PPU: no invalidation, rec.md "The code cache"); AOT: in progress |
| Read-only data is immutable | the same | loads from it are constants: pointer chasing, GOT/PLT and vtable targets, devirtualisation | a guest that makes such pages writable (mprotect) must drop the facts | in progress (sce-hooks) |
| The guest stack is always ours | every console whose games are mainly compiled C/C++ (PS1 onward, N64, GameCube/Wii, Xbox, the handhelds from the GBA on, ...) | stack accesses are direct host moves; leaf frames' spills and saves become values | an overrun is not caught; a stack pointer outside directly mapped guest RAM falls back to generic accesses (checked) | leaf-frame facts for x86-64 in place, no recompiler uses them yet; direct accesses not started (ehframe-leaf) |
| Function entries are function starts | vtable slots, CFI ranges, symbols | a slot maps straight to its recompiled entry | a slot into a split function falls back to the lookup (checked) | in progress (sce-hooks) |
| The class hierarchy is closed | RTTI devirtualisation | a slot with one implementation becomes a direct call | a module loaded later re-checks; else guarded calls | in progress (sce-hooks) |
| RTTI and vtables are intrusive | `:via :vtable` hooks | a hook is a rewritten slot, no patched code | a guest reading or comparing the slot sees our value | in progress (sce-hooks) |
| Exceptions are cold | functions with an LSDA | landing pads not compiled ahead of time | none: they run on the slow path, exactly | cold-code facts for x86-64 in place, no AOT recompiler uses them yet (ehframe-leaf) |
| Hook effects are pessimistic | every hook | nothing assumed, so nothing to break | — | in progress (sce-hooks) |
| Exceptions are cold | functions with an LSDA | landing pads not compiled ahead of time | none: they run on the slow path, exactly | in progress (ehframe-leaf) |
| Hook effects are pessimistic | every hook | nothing assumed, so nothing to break | — | in place (`:effects :any`, src/core/hook.lisp); precise effects in progress (sce-hooks) |
| Observable state at observable points | every recompiled guest | dead flags, fewer state writes | a fault or HLE reads exact state (guards) | in place (guards, dead fields) |

## Code is read and execute only

**Assumed.** Once a module is loaded and relocated, its code is not written again. The systems whose programs the
recompiler compiles ahead of time enforce this themselves: the PS4/PS5 kernel and Horizon map code read-execute and
give a program writable executable memory only through their JIT interfaces (`sceKernelJit*`, Horizon's JIT
sessions); the PS3's PPU code is treated the same way today.

**Buys.** No check of guest stores against code pages, no invalidation, and code compiled ahead of time stays valid
for the whole run.

**If broken.** Memory a program asks for through a JIT interface is not compiled ahead of time; it goes to the JIT
path (today the PS5's JIT calls are refused, `src/sys/ps5/hle/kps5.lisp`). A write into translated code that does
not go through those interfaces is not seen: the old translation keeps running. On the PPU this is the known gap of
rec.md ("there is no invalidation yet", "Next").

**Not relaxed** on the older consoles, whose programs write code as data (N64, PS1, PSP, PS2, the RSP's IMEM, the
SPU's local store): there a write into code drops the blocks that hold it (rec.md, each guest's section).

## Read-only data is immutable

**Assumed.** Data the module maps read-only after relocation (`.rodata`, `.data.rel.ro` after relro, vtables and
typeinfo, the GOT once its imports are bound) does not change. Its values are facts for the analysis: a load from
such an address with a known value is that constant.

**Buys.** The solver follows constant pointers on its own: an import thunk's GOT load, a vtable's slot, a table of
function pointers; an indirect branch whose target is such a constant becomes a direct one, and an HLE behind it can
be inlined.

**If broken.** A program that makes such pages writable (`mprotect`) breaks the facts. The facts must then be dropped
for those pages, with the code compiled from them (today `mprotect` is accepted and ignored,
`src/sys/orbis/hle/posix.lisp`; it has to report the range before this relaxation is relied on).

## The guest stack is always ours

**Assumed.** On every console whose games are mainly compiled C or C++ (the PS1 onward, the N64, the GameCube and
the Wii, the Xbox consoles, the PS3, the PSP and the Vita, the Switch consoles, the GBA, the DS and the 3DS, the
Dreamcast, ...), the stack is used the way the compiler and the ABI use it: the stack pointer is a plain pointer into
the program's RAM, aligned as the ABI says, frames are made and unmade in pairs, and programs do not overrun their
stacks. So the guest's stack pointer is addressed directly as host memory (the host address of guest RAM plus the
pointer's offset in it): a load or store at an offset from it is one host move, with no address translation, no bus
check and no slow path. On the systems with an HLE kernel (PS4/PS5, the Switch consoles) a thread's stack is memory
that kernel gives, in host-native stack memory.

This is a property each platform declares (its machine description says that its programs are compiled C/C++ with
a well-behaved stack, which register is the stack pointer, the RAM mapped directly, the alignment), and the solver
takes it into account like any other fact: nothing in the recompiler tests for a console by name.

Fibers and user-level threads change nothing: a fiber switch only loads another value into the stack pointer (a
stack the program allocated in its own RAM), and that value is addressed directly like any other.

**Buys.** Direct stack accesses for every function (frames, spills, saved registers, arguments on the stack). On top
of that, for a leaf function (no calls, no indirect jumps out) whose frame the module's call frame information
describes (`.eh_frame`, `.eh_frame_hdr`: its CFA and saved registers at each point), the frame below the CFA is
private while it runs and dead once it returns: stores into it and the loads back are values, a callee-saved
register saved and restored unchanged has no net effect, the stack pointer's adjustments are arithmetic, and the
solver drops what has no effect, so prologues and epilogues cost nothing.

**If broken.** An overrun is not caught (a guard page, where the host gives one, faults; the guest sees no
console-like stack fault). A write to the stack pointer other than a small adjustment checks that the pointer is
still in RAM the host maps directly and aligned; a failed check (a stack in a scratchpad, a mirror, I/O space) makes
the code fall back to generic stack accesses (for good, as xps1emu does, or until the pointer is back). The frame of a
leaf function stays in memory when an address of it escapes (passed, stored, returned). A signal or fault handler
that reads below the stack pointer would see stale values: guest-visible state is written back wherever such an
observer can run (see the last section). On a guest whose code is written as data, stores through the stack pointer
still tell the code table (a write into code drops its blocks, rec.md), as every store into RAM does.

**Prior art.** xpos's PS1 emulator (`~/xpos/src/bin/xps1emu/rec.c`, "sp host") recompiles MIPS to m68k with a host
register holding the host address of `sp`: each access at a fixed offset from `sp` is one move, `addiu sp,sp,n`
moves it along, any other write to `sp` checks it is still in main RAM, and a failed check falls back to generic
stack accesses for good.

**Not relaxed** on the consoles whose games are mainly hand-written assembly (the 8- and 16-bit consoles: NES, SNES,
Mega Drive, PC Engine, the Game Boy, the Atari machines, ...): their programs use the stack as data, switch it at
will and run it over regions the bus decodes, so the stack pointer goes through the bus.

**Status (branch ehframe-leaf).** The leaf-frame facts exist for the x86-64 guest (PS4, PS5):
`src/lib/cfi.lisp` reads the CFI and `src/isa/x86/frame.lisp` (`x86-frame-scan`) states, per function, whether it is
a private leaf and which instructions have no net effect. No recompiler uses them yet: the x86-64 guest runs in the
interpreter only (there is no x86-64 to x86-64 pair or AOT path, rec.md "Frames from .eh_frame"). The direct stack
accesses (the "sp host" register) are not started on any guest. The exact rules `x86-frame-scan` implements:

* *Leaf*: no form that writes RIP and stores to memory itself (a call), no direct branch outside the FDE's range (a
  tail call), no indirect branch but a return (RIP loaded from memory the form reads itself). What a form does is
  read from its declared semantics at build time, not from its opcode.
* *Frame registers*: at each instruction, RSP and the CFA's register of the CFI row in effect (RBP in a frame-pointer
  function). RSP's offset from the CFA is the row's where the CFA is RSP-based; elsewhere it is carried from the
  previous instruction (by the declared RSP arithmetic of PUSH, POP, LEAVE..., or an explicit add/sub of an
  immediate, or a copy of the CFA's register), and is unknown after a branch target.
* *Escape check*: a frame register read as a value (an operand, or LEA's address) by a form that writes anything but
  frame registers (RSP and every register some row names as the CFA's) or memory: the frame escapes, and is kept.
  RSP written from a register not of the frame is a stack switch: kept.
* *Slots*: an access through a frame register needs no index and a known offset from the CFA. Below CFA - 8 (the
  return address) it is the function's own: the rows' frame or the SysV red zone, both dead to the caller after
  RET, because the caller's RSP is then the CFA and the ABI leaves memory below RSP to the callee. An access that
  touches [CFA - 8, CFA) other than RET's is refused; at or above the CFA it is the caller's memory and stays.
* *No net effect*: an instruction whose only effects are on frame slots, RSP or a frame register (stores into the
  frame, RSP's adjustments, PUSH of a register, MOV RBP, RSP, the POP of the frame register), and a POP of a register
  from the slot the CFI says it is saved in, when only its save stores there (the register is restored to its entry
  value; the solver renames its uses in between). A load from the frame becomes a move of the value stored.
* *Observation points*: the return, and any fault or trap. Orbis delivers no signal to a game, so a fault stops the
  run; a recompiler that delivers one writes the frame back first.

Measured on a PS5 game's executable (rec.md, "Frames from .eh_frame"): 7474 of 42808 functions are private leaves,
and 7278 instructions (0.10 %) have no net effect; 43 % of its memory accesses are at a fixed offset from RSP or RBP,
which the direct stack makes single host moves.

**Not yet.** Eliding non-leaf frames: that needs to know which arguments and which part of the stack a callee reads
(docs/todo.md, "Frames of non-leaf functions"). The direct stack accesses themselves (docs/todo.md, "The direct guest
stack").

## Function entries are function starts

**Assumed.** An address a vtable slot, a call frame information range or a symbol gives is the start of a function,
never the middle of one the recompiler split into blocks.

**Buys.** Such an address maps directly to the recompiled function's host entry (a table made ahead of time), without
the general guest-address lookup; a vtable slot's call goes straight to host code.

**If broken.** Checked ahead of time: a slot whose target is not a function entry of the recompiled code is said, and
keeps the general lookup.

## The class hierarchy is closed

**Assumed.** For devirtualisation, the classes the RTTI reader found in the loaded modules are all the classes there
are: a virtual method with one implementation across the hierarchy, or a final class, calls that implementation.

**Buys.** Indirect calls through vtables become direct calls (proven), or a vtable-pointer compare and a direct call
with the indirect call as fallback (guarded), as the cost model weighs it; inlining and hooks then apply.

**If broken.** A module loaded later can add an implementation: the proven devirtualisations that its classes
contradict must be dropped then (or compiled guarded from the start where modules are loaded at run time).

## RTTI and vtables are intrusive

**Assumed.** A program does not inspect its vtables' slots as data.

**Buys.** A hook on a virtual method (`:via :vtable`) is installed by rewriting the slot in the class and in every
derived class that does not override it: no code is patched.

**If broken.** A program that reads a slot, compares function pointers taken from vtables, or checksums its read-only
data, sees the hook's value. The non-intrusive ways remain (`:via :patch` / `:match` with `:install :thunk`).

## Exceptions are cold

**Assumed.** C++ exceptions are rare.

**Buys.** Landing pads (catch and cleanup, from each function's LSDA in `.gcc_except_table`) and the code only they
reach are not compiled ahead of time; entering them is one jump into a slow path that runs the guest from there with
the JIT or the interpreter. The throw runs as the guest's own code on that path. The hot code's analysis may assume a
call returns normally.

**If broken.** Nothing is wrong, only slow: a program that throws often runs its handlers on the slow path.

**Status (branch ehframe-leaf).** The facts exist for the x86-64 guest: `src/lib/cfi.lisp` reads each FDE's LSDA
(its call-site records and landing pads, [LIBCXXRT]'s layout) and `x86-frame-cold` (`src/isa/x86/frame.lisp`) finds
the cold code: the instructions reached from a landing pad and not from the function's entry, by a walk of each
(fall through unless the form always branches, direct targets inside the function, a call returns). A function whose
entry reaches an indirect jump (targets not known) or past 64 KiB gets no cold code. No AOT recompiler uses it: the
x86-64 guest has none, so there is no slow path to jump to yet (rec.md, "Frames from .eh_frame"). The jump into the
slow path, and a throw and catch run through it against the interpreter, come with that recompiler.

## Hooks: effects and call sites

**Assumed.** An HLE hook's effect is pessimistic unless its declaration says otherwise: it may read and write any guest
memory and state. Precise effects are declared per function, first `memcpy` and `memset` (writes `dst[0..n)`, reads
`src[0..n)`).

**Buys.** Nothing by default (it is the safe side). With a declared effect, a call site whose arguments the analysis
knows (a constant small size) becomes the hook's specialised form in the host code (`rep movsb`), with no call.

**If broken.** A wrong declared effect is a wrong result: effects are only declared from the function's definition.

**Status.** The pessimistic default is in place: every hook declaration of the shared grammar (src/core/hook.lisp:
the Switch's `defhook`, the Orbis libraries' `defhle`, the Vita's `defvhle`) has `:effects :any`, also when it gives
none; `*hook-effects*` lists the effects a declaration may give, and has no narrower one yet. The Switch's `:pure 1`
keeps its own meaning. Precise effects and call-site specialisation: in progress (sce-hooks).

## Observable state only at observable points

**Assumed.** The guest state (registers, flags, memory) has to be exact only where something can observe it: a
block's exit, an instruction that can fault or trap, an HLE call, a point where another thread or a signal can run.
Between those, values that nothing reads (dead flags, intermediate register values) are not computed.

**Buys.** Dead-field elimination and the guards of rec.md / isel.md.

**If broken.** A guard that fails takes the exact path; a fault reports exact state at the faulting instruction.

## What is not relaxed

* Determinism: a run with `--deterministic` gives the same frames every time; no relaxation may depend on timing.
* Memory ordering between guest threads beyond what the host's own model gives the recompiled code (rec.md,
  "Several threads").
* Floating point: results are the guest's, bit for bit, unless a build chooses an unsafe float model
  (`grv-host-fusions`, docs/todo.md).
