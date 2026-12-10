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
| The guest stack is always ours | newer consoles (PS4/PS5, Switch/Switch 2: the stack pointer is a plain pointer) and the PS1 (sp checked to stay in main RAM) | stack accesses are direct host moves; leaf frames' spills and saves become values | an overrun is not caught; a stack pointer outside the known stacks falls back to generic accesses (checked) | in progress (ehframe-leaf) |
| Function entries are function starts | vtable slots, CFI ranges, symbols | a slot maps straight to its recompiled entry | a slot into a split function falls back to the lookup (checked) | in progress (sce-hooks) |
| The class hierarchy is closed | RTTI devirtualisation | a slot with one implementation becomes a direct call | a module loaded later re-checks; else guarded calls | in progress (sce-hooks) |
| RTTI and vtables are intrusive | `:via :vtable` hooks | a hook is a rewritten slot, no patched code | a guest reading or comparing the slot sees our value | in progress (sce-hooks) |
| Exceptions are cold | functions with an LSDA | landing pads not compiled ahead of time | none: they run on the slow path, exactly | in progress (ehframe-leaf) |
| Hook effects are pessimistic | every hook | nothing assumed, so nothing to break | — | in progress (sce-hooks) |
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

**Assumed.** On the newer consoles (PS4/PS5 on x86-64, the Switch and the Switch 2 on AArch64), the stack pointer is
a plain pointer the ABI puts no other rule on, and every guest thread's stack is memory the system (our HLE kernel)
gave it. So the stacks live in host-native stack areas, and the guest's stack pointer is addressed directly as host
memory: a load or store at an offset from it is one host move, with no address translation, no bus check and no slow
path. Programs are assumed to behave: they keep their stack pointer inside their own stack, aligned as the ABI says,
and do not overrun it.

**Buys.** Direct stack accesses for every function (frames, spills, saved registers, arguments on the stack). On top
of that, for a leaf function (no calls, no indirect jumps out) whose frame the module's call frame information
describes (`.eh_frame`, `.eh_frame_hdr`: its CFA and saved registers at each point), the frame below the CFA is
private while it runs and dead once it returns: stores into it and the loads back are values, a callee-saved
register saved and restored unchanged has no net effect, the stack pointer's adjustments are arithmetic, and the
solver drops what has no effect, so prologues and epilogues cost nothing.

**If broken.** An overrun is not caught (a guard page, where the host gives one, faults; the guest sees no
console-like stack fault). A write to the stack pointer that leaves the known stacks makes the code fall back to
generic memory accesses for the stack (a check on stack pointer writes other than small adjustments). The frame
of a leaf function stays in memory when an address of it escapes (passed, stored, returned). A signal or fault
handler that reads below the stack pointer would see stale values: guest-visible state is written back wherever
such an observer can run (see the last section).

**Prior art.** xpos's PS1 emulator (`~/xpos/src/bin/xps1emu/rec.c`, "sp host") recompiles MIPS to m68k with a host
register holding the host address of `sp`: each access at a fixed offset from `sp` is one move, `addiu sp,sp,n`
moves it along, any other write to `sp` checks it is still in main RAM, and a failed check falls back to generic
stack accesses for good.

**The PS1 too**, as xps1emu does it: its programs keep `sp` in main RAM (PsyQ's ABI, 8-byte aligned), so `sp` is
addressed directly as host memory (main RAM's host base plus `sp`'s offset in its 2 MiB), each access at an offset
from it one host move; `addiu sp, sp, n` moves it, any other write to `sp` checks that it is still in main RAM and
aligned, and a failed check (a stack in the scratchpad) makes the code fall back to generic stack accesses for good.
Stores through `sp` still tell the code table (a write into code drops its blocks, rec.md), as every RAM store does.

**Not relaxed** on the other older consoles until each gets the same check: their stacks can be anywhere a bus
decodes (scratchpads, mirrors), so the stack pointer goes through the bus there.

**Not yet.** Eliding non-leaf frames: that needs to know which arguments and which part of the stack a callee reads.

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

## Hooks: effects and call sites

**Assumed.** An HLE hook's effect is pessimistic unless its declaration says otherwise: it may read and write any guest
memory and state. Precise effects are declared per function, first `memcpy` and `memset` (writes `dst[0..n)`, reads
`src[0..n)`).

**Buys.** Nothing by default (it is the safe side). With a declared effect, a call site whose arguments the analysis
knows (a constant small size) becomes the hook's specialised form in the host code (`rep movsb`), with no call.

**If broken.** A wrong declared effect is a wrong result: effects are only declared from the function's definition.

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
