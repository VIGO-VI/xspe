# Host APIs as command ISAs

## Index

* [The idea](#the-idea)
* [A command ISA, as data](#a-command-isa-as-data)
  * [Commands](#commands)
  * [Resources: the state edges](#resources-the-state-edges)
  * [Events and what blocks](#events-and-what-blocks)
  * [Costs](#costs)
  * [Splits: finer commands](#splits-finer-commands)
  * [Examples](#examples)
* [Ways to wait: block, helper thread, fiber, interleaved polls](#ways-to-wait-block-helper-thread-fiber-interleaved-polls)
  * [Fibers and thin switches](#fibers-and-thin-switches)
* [What the solver decides at build time](#what-the-solver-decides-at-build-time)
  * [The frame around vsync](#the-frame-around-vsync)
  * [The objective](#the-objective)
  * [The search](#the-search)
* [What stays at run time](#what-stays-at-run-time)
* [The RVSDG: grv with host node sets](#the-rvsdg-grv-with-host-node-sets)
* [What each back end declares, and where](#what-each-back-end-declares-and-where)
* [The prototype: x11_xcb + the software rasterizer on Xvfb](#the-prototype-x11_xcb--the-software-rasterizer-on-xvfb)
* [Open questions](#open-questions)

## The idea

Every host back end (window, GPU present, audio, input) is a **command
ISA**: its API calls are the instructions of a "CPU" (the X server, the GPU
queue, the display controller, the sound card, the kernel), each with
operands, effects, a price and, for some, a wait. A Vulkan present is then
not one opaque call but a short program (acquire, submit, present), and a
build-time solver can schedule it the way an instruction scheduler orders
instructions: reorder what does not depend, hoist work before a blocking
call, split a blocking call into its issue and its wait, and choose for each
wait how it is spent (in place, on a helper thread, on a fiber, or folded
into polls between other work).

The point of it is the scanout. A frame should reach the display just
before the vertical blank that shows it: not early (the input it read is
older than it had to be, a frame of latency), not late (a missed blank, a
frame shown twice), and with no thread spinning or blocked in the API while
there was work to do.

**Build time pays, run time does not** ([meta.md](meta.md)): the command
descriptions, the costs and the choices are all build-time data, one back
end a build (`xspe_host_option`, cmake/switch.cmake). The run time follows a
table. Its dynamic inputs are the display's measured refresh period and
vsync phase, and (measured to pay, below) the guest's frame time fed back
into the lead ("What stays at run time").

A higher-level API (SDL's `SDL_RenderPresent`, GDI's `BitBlt` + `DwmFlush`,
an old console SDK's "swap buffers") is a **strict primitive**: one command
that blocks, with no finer form. The solver can still move work around it
and put it on a helper thread or a fiber; it cannot split it. A lower-level
API (DRM, KGSL, Vulkan, XCB, ALSA's mmap) describes its parts, and the
solver gets every choice.

## A command ISA, as data

One file a back end, Lisp, loaded only in builds of that back end
(`src/hostisa/<option>/<host>.lisp`, below). The forms
(`src/isel/hostisa.lisp`):

```lisp
(defhostisa x11-xcb
  :row ("XSPE_WINDOW_HOST" "x11_xcb")          ; the host row it belongs to
  :clock :monotonic                            ; the clock its stamps are on
  :resources ((conn :queue) (window :surface) (pic :slots 2))
  :sources ((server :round-trip) (vblank :periodic)))

(defhostcmd x11-xcb present-pixmap
  :operands ((pic :slot) (target-msc :u64))
  :reads (pic) :writes (conn window)
  :kind :issue                                 ; returns at once
  :cost (:cpu (:a 2100) :per ((:pixels 0)))    ; ns on the calling thread
  :gives (complete :source vblank)             ; the event it will produce
  :holds (pic :until idle))                    ; PIC is the server's until IDLE

(defhostcmd x11-xcb wait-complete
  :takes complete :kind :wait :on vblank
  :cost (:cpu (:a 900)))                       ; the wake-up's own price
(defhostcmd x11-xcb poll-complete
  :takes complete :kind :poll
  :cost (:cpu (:a 350)))
```

### Commands

A command has:

| Field | What |
|---|---|
| `:operands` | its operands, each a kind: a resource's slot, a count (`:bytes`, `:pixels`, `:frames`, `:commands`), a value another command gave (a cookie, a fence, an image index) |
| `:reads`, `:writes` | the resources whose state it reads and writes (the state edges) |
| `:kind` | `:issue` (returns at once, may give an event), `:wait` (blocks until an event), `:poll` (asks whether an event came, never blocks), `:sync` (an issue and its wait as one call that cannot be split: a strict primitive), `:work` (the kit's own CPU work: the guest's frame, the rasterizer, the mixer) |
| `:gives` | the event an issue produces, and the source it comes from |
| `:takes` | the event a wait or a poll is for |
| `:on` | what a wait or a sync blocks on: `:vblank`, `:fence` (a GPU's), `:period` (an audio device's), `:round-trip` (a server's reply), `:kernel` (a syscall that sleeps), `:queue` (room in a bounded queue) |
| `:holds` | a resource the command lends to the device until an event (a picture until the server's IdleNotify, a swapchain image until it is acquired again, an audio period until it is played) |
| `:cost` | below |
| `:splits` | the finer commands it is made of, below |
| `:fd` | for an event source, whether its wait is a file descriptor (the XCB connection, a DRM fd, a sync file, a KGSL timestamp's sync file, an eventfd): then it can join a multiplexed wait (`kevent`, `poll`) with others |

### Resources: the state edges

A resource is anything whose order matters: the X connection's request
stream, a picture's MIT-SHM segment, a swapchain, a queue, an audio ring's
period, the window's contents. Each has a **state**, as grv's memory has a
state a binding ([meta.md](meta.md), "Run time: an RVSDG per region"): a
command that writes it takes its state and gives the next; one that reads it
takes its state. Two commands with no path between them through values or
states may run in either order, or at once. `:slots N` makes N independent
states (double buffering: picture 0 and picture 1 do not order each other).

### Events and what blocks

An issue gives an **event**, a value that a wait or a poll takes. An event
comes from a **source** with a price of its own (below): a server's reply
(a round trip), a GPU fence, the display's vblank, the audio device's
period. A source with `:fd` can be waited for together with others in one
kernel wait.

### Costs

Every price is in nanoseconds on the build's host model, as the Vulkan
command costs are ([cost.md](cost.md), "The interface": `defvkcost`'s
terms):

* **`:cpu`**: the time the calling thread spends in the call: a fixed term
  `:a` and terms per count (`:bytes`, `:pixels` ...), each `(value stderr)`.
* **`:latency`**: for an issue, the time from the call to its event, on the
  source: a fixed term and terms per count. A vblank's event has no fixed
  latency: it is the next vblank at or after the time the request is ready
  in the server, plus the server's own delay (`:after`).
* **`:through`**: a source's throughput where it is a queue (a GPU queue's
  commands a second, a server's requests).

Where the numbers come from: measured on the build's host as
[cost.md](cost.md)'s are (`tests/hostisa/calibrate`), each with its
standard error, the date and the machine. A wait's price is its wake-up
(the kernel's scheduling of the thread back) plus its lateness, as
`src/core/wait.lisp` prices a wait's ways (sleep, spin, sleep + spin): the
same model, reused.

### Splits: finer commands

A command that is not a strict primitive names its parts, in order, with
the values between them:

```lisp
(defhostcmd vk queue-present-fifo
  :splits ((acquire-issue (img) :gives acquired)       ; vkAcquireNextImageKHR, timeout 0, a fence
           (wait-acquired acquired)                    ; the fence (or a poll of it)
           (submit-copy img)                           ; vkQueueSubmit: the copy, signals RENDERED
           (queue-present img rendered)                ; vkQueuePresentKHR: an issue on the queue
           (wait-presented :optional t)))              ; VK_KHR_present_wait: the vblank it was shown at
```

The meaning of a split is the coarse command: the solver may use either.
When it uses the parts, each is a node of its own, and the wait in it is a
choice of the solver's.

### Examples

| Back end | Its commands |
|---|---|
| Vulkan (`vulkan/present.c`) | `acquire` (an issue with timeout 0 + a fence; or `:sync` with a timeout: blocks for a free image, FIFO), `submit` (an issue: CPU per command buffer, `defvkcost`'s `vkQueueSubmit`), `queue-present` (an issue on the queue; in FIFO a full queue makes it block on some drivers: `:on :queue`), `wait-fence` / `poll-fence` (`vkGetFenceStatus`), `wait-presented` (VK_KHR_present_wait, the vblank's stamp; or VK_GOOGLE_display_timing's past timings) |
| X11, XCB (window `winx11.c`) | every request is an issue (a cookie); `flush` (an issue: one `writev`); a reply's `wait` (`xcb_wait_for_reply`) or `poll` (`xcb_poll_for_reply`); MIT-SHM `put-image` / `copy-area` of a SHM pixmap (an issue, the segment held until the server's reply or completion event); Present's `present-pixmap` (an issue with a target MSC; `CompleteNotify` the vblank's UST/MSC, `IdleNotify` the pixmap back) |
| DRM / KMS (i915 raw, android_kms) | `atomic-commit` with NONBLOCK + PAGE_FLIP_EVENT (an issue; the event on the DRM fd, its stamp the vblank's), `execbuffer2` (an issue giving a syncobj or a sync file), `syncobj-wait` (a wait, `:fd` through a sync file) |
| KGSL (Adreno raw) | `gpu-command` (an issue giving a timestamp), `wait-timestamp` (a wait, `:on :fence`), the timestamp's sync file (`:fd`) |
| Mali kbase | `job-submit` (an issue), the event read on the fd (`:fd`) |
| Android (branch android) | `ASurfaceTransaction` set-buffer with an acquire fence + `setDesiredPresentTime` + `apply` (issues; the release fence an event), `AChoreographer` frame callback (the vblank's source and stamp) |
| ALSA mmap | `avail` (a poll), `mmap-begin` / `mmap-commit` (issues: the period written in place), `wait` (a wait on a period, `:fd` through `snd_pcm_poll_descriptors`) |
| OSS mmap (unix `oss.c`) | `getoptr` (a poll: where the card reads), `write` (`:sync`, `:on :period`, unmapped) |
| PulseAudio, PipeWire | the server's round trips (issues with callbacks: their events come on the main loop's fd) |
| ASIO, AAudio | the driver's callback thread: a **forced helper thread** (`:thread :driver`): the solver cannot move it, only what it does |
| SDL 3 (window, audio, input) | `SDL_RenderPresent` with vsync (`:sync :on :vblank`, a strict primitive), `SDL_PutAudioStreamData` (an issue into a queue), `SDL_PumpEvents` (a poll) |
| The software rasterizer (`screen`) | `:work`, divisible by rows or tiles (each a node), so the rows a scanout needs first can be drawn first |
| Input (hid) | `hidb_pump` (a poll), an evdev read (a poll, `:fd`) |
| DOS hosts | the Sound Blaster's DMA position (a poll: one port read), its IRQ (an event), the VGA's retrace bit (a poll: the only vblank there is) |

## Ways to wait: block, helper thread, fiber, interleaved polls

A wait in a frame's program is spent one of these ways, each priced from
the commands' and the thread model's costs:

| Way | What it costs | When it pays |
|---|---|---|
| **block** in place | the wake-up; the thread does nothing until the event | nothing else is ready (the frame's work is done) |
| **helper thread**: the wait (or the whole tail after it) moved to a thread of its own | a hand-off (a mutex, a condition, the other thread's wake-up), measured; a thread's memory; the resources it touches shared, so ordered by the hand-off | the wait is long and the work after it does not need its event (present.c's display thread today: the vblank's wait off the machine's thread) |
| **fiber**: the wait's tail on a fiber of the same thread, switched to when the event comes | a fiber switch, priced from the two sides' footprints (below), plus the poll that finds the event | as the helper thread, where the hand-off's price matters, or where the API wants the calls on one thread (X11, Android's Choreographer) |
| **interleaved polls**: the wait replaced by polls between later work | the polls' CPU, times how many; lateness up to the gap between two polls | the event's arrival is not on the critical path and the gaps are short |
| **multiplexed**: several `:fd` waits and the next scheduled time as one `kevent` with a timeout | one wake-up for all | the frame's idle time: the pump |

A strict `:sync` command can only be blocked on, or moved to a helper
thread or fiber with all of its wait.

### Fibers and thin switches

A fiber is a stack and a context on a host thread; a switch saves what one
side uses and loads what the other uses. A **generic switch** keeps the
whole of a thread's context: the callee-saved registers (x86-64 SysV: rbx,
rbp, r12-r15, rsp; Win64 also rsi, rdi and xmm6-xmm15), the FP control
word and MXCSR, the TLS pointer (fs base, set by the kernel), the signal
mask (a syscall: `swapcontext` pays it, a hand switch does not), errno,
the stack-guard canary when the fibers' stacks have their own.

The solver knows each fiber's code at build time, so it knows its
**footprint**: which of those it touches. A switch only keeps the union of
the two sides' footprints:

* **declared or derived.** ctil derives a fiber's footprint from the code
  it lowers for it: the registers its functions use across the switch point
  (the switch is a call, so the callee-saved registers the function at the
  switch keeps live), whether any function it reaches touches a TLS
  variable, the floating point (an `f32`/`f64` operation or a call into
  libm: MXCSR, x87's control word), vector registers, `errno` (a host call
  ctil knows sets it), the signal mask (none of the kit's code changes it).
  A host call ctil cannot see into (a driver, libc) is declared in the
  back end's table: its footprint is all unless the table says less
  (`xcb_poll_for_event` touches errno and nothing of the FPU).
* **pinned.** A fiber is pinned to one host thread (`:thread`), and never
  migrates. TLS then needs no switch at all: the TLS pointer is the
  thread's, the same for every fiber on it. Only TLS *variables* whose
  value must differ per fiber need saving, and only by fibers that touch
  them. When only fibers 1 and 2 (each on its own host thread) touch TLS,
  every other fiber on those threads ignores it.
* **the price** of a switch from A to B: a fixed term (the jump and the
  stack pointer) plus each resource in footprint(A) ∪ footprint(B) at its
  own price (a callee-saved register a store and a load; MXCSR `stmxcsr` /
  `ldmxcsr`; the x87 control word; a vector register; errno a load and a
  store; a TLS variable a load and a store; the signal mask a syscall). The
  prices are the host cost model's (`x86-form-cost` of each store, load,
  `ldmxcsr`), so the solver compares "a fiber with a thin switch" with "a
  helper thread" and "interleaved polls" in the same units.

**The switch code's form** is a choice too, priced the same way: a pad a
footprint pair (exactly thin, more code), a few shared pads (footprints
rounded up to the nearest pad: less code, fatter switches), or the switch
inlined at each site (no call and return, the saves merged with the code
around). A save form that takes many registers (s390x STMG/LMG, ARM32
PUSH/POP and LDM/STM, VPUSH/VPOP, AArch64 STP/LDP pairs, 32-bit PowerPC
stmw/lmw) makes inlining and exact pads cheap; x86-64's one store a
register makes them dear. The prices are the host cost model's (the
stores', loads' and branches' classes; [cost.md](cost.md)), the forms the
CPU's (`defhostcpu`), so the choice falls out per host ISA. Size counts
twice: a switch run a few times a frame is cold code, each 64-byte line a
miss from L2 a frame (in the CPU term), and bytes break ties after it.
The prototype's numbers are in its section.

In a frame program the fibers are few and their code is the kit's: the
machine's loop (the guest's frame, the mixer) and the present's tail. A
present's tail that touches only the X connection's state and errno
switches with rsp, rip, the callee-saved registers its frame keeps live
and errno: tens of cycles, against a condition variable's microseconds.

Where a switch is emitted: ctil, as it lowers the fiber's entry and each
switch point (a `(fiber-switch to)` form, a host form of the resolute's
common layer), writes the save and load of exactly the footprint's union;
the resolute gives the stacks and the first entry (`tools/ctil/resolute/
common`: one assembly stub a host ISA, x86-64 and arm64 first). The repo has
no host fiber or coroutine yet: SceFiber (`src/sys/vita/hle/fiber.lisp`)
is a guest's, switched as guest registers in tables, and the deterministic
scheduler (`src/sched`) switches guest threads as table rows on one host
thread. Both are the same idea at the guest's level, and show the cost
model's shape; the host's is new work.

## What the solver decides at build time

The program of a frame is a graph: the kit's work (the guest's frame, which
samples its input at its own poll [hid.md, branch hid]; the mixer's
periods; the rasterizer's rows or the GPU's command recording) and the back
ends' commands, with value edges (events, cookies, images) and state edges
(resources). The solver chooses:

1. **the order** of commands with no path between them (a mix before or
   after the present's issue; two flushes made one);
2. **hoisting**: work moved before a blocking call, so that the wait finds
   nothing left to do (the mix of the next audio period before the vblank's
   wait, not after);
3. **splits**: a blocking command used as its issue and its wait where its
   API allows, and the wait put as late as its event's first reader;
4. **each wait's way**: block, helper thread, fiber (and its switch's
   footprint), interleaved polls, or the multiplexed wait;
5. **the frame's schedule around vsync**: the offset before the vblank at
   which the frame's program starts, so that the scanout's issue reaches the
   device in time for the blank (its latency and the server's delay
   included) and no sooner than the margin needs; the input sampled by the
   guest's frame as late as that allows; the mixer's periods put in the
   slack (before the frame's start or after the present's issue), never on
   the critical path; and what the thread does between the present's issue
   and the next frame's start (sleep with a deadline, with the event fds
   in the same wait).

### The frame around vsync

With the refresh period T and the critical path C (the guest's frame, the
rasterizer, the present's issue, the device's latency until the request is
ready for the blank) and a margin m, the frame starts at

    start = vblank(n) - (C + m)

and the scanout lands on vblank(n). The thread sleeps (a deadline, not a
spin, not an API's block) from the present's issue and the slack's work
until the next start. A guest at another rate than the display (50 Hz on 60)
makes some vblanks show the last frame again: the schedule is per guest
frame, aimed at the vblank after its end, and nothing waits for a vblank it
does not use.

### The objective

Lexicographic, in this order:

1. no missed vblank, with the margin from the costs' standard errors (a
   deadline that the costs make likely to miss is refused);
2. the least **latency**: from the frame's start (its input's sample) to
   the vblank that shows it;
3. the least **wasted wait**: time a thread is blocked in an API or spins
   while a node of the graph was ready, plus the polls' CPU;
4. the least CPU in all (hand-offs, switches).

### The search

A frame's program is small: a few blocking commands, a few independent
works. The choices multiply to tens or hundreds: the solver enumerates
them, computes each one's timeline by the costs (a list schedule over the
threads and the sources) and keeps the best. The enumeration is complete,
so the choice is proved best for the model, not sampled
([meta.md](meta.md): proofs, not sampling). A program too large for that
(a GPU host's per-draw commands) goes to the same e-graph and costs the
isel uses (`egraph.lisp`), with SAT for the orderings' constraints; none is
that large yet.

## What stays at run time

| Input | Why it cannot be decided at build time | How it is used |
|---|---|---|
| the display's refresh period T | the display, its mode, a mode switch, VRR, a compositor; Xvfb's own | measured from the completion events' stamps (X Present's CompleteNotify UST/MSC; VK_KHR_present_wait or VK_GOOGLE_display_timing; DRM's page-flip event; Android's Choreographer; DXGI's frame statistics): the mean interval |
| the vsync phase | when the display's blanks are, on the host's clock | the last completion's stamp: the next vblank is that plus k T |
| the guest's frame's measured time | a game's frame costs what it costs, scene by scene | the schedule's C is the build's estimate; fed back, the last frame's when it is more, else an average falling by 1/8 a frame, replaces the guest's term. Measured on the prototype: 11 % less latency than the worst case's table for one or two late frames more in 600 (below) |
| the server's kind of CRTC (a fact, not a measure) | Xvfb's fake CRTC latches half a period early, a real one a few hundred microseconds | a γ between two tables the build made |

Everything else (the order, each wait's way, the threads and fibers, the
switches' footprints, the offsets as a function of T and C) is a table the
build emits. The run time does one add a step (the phase plus the row's
offset) and one kernel wait a frame.

## The RVSDG: grv with host node sets

**Recommendation: yes**, the same RVSDG, with a back end's command ISA as
a node set (`:set x11-xcb`), for the representation; a build-time graph,
not grv's run-time arena, for the scheduling.

* What fits as it is: a command is an effectful node; a resource is a state
  value per binding, exactly grv's memory state a binding; `:slots N` is N
  bindings; an event (a cookie, a fence, an image index) is a value edge;
  the frame loop is a θ; a back end's conditional path (a swapchain out of
  date, a picture whose size changed) a γ. Two commands with no path
  between them are free to reorder, as grv's nodes are.
* A split is an extension the other way round from the isel's: there, an
  extension token's meaning is a subgraph of base tokens, proved equal; here
  a coarse command's meaning is the subgraph of its parts, and the solver
  picks a cover, as the fusion picks between a fused node and its parts.
* What is new: nodes carry time (CPU cost, latency, the source they wait on)
  instead of a fold's meaning, and the scheduling is a timeline over
  threads and sources, not a register allocation. grv's declarations
  (`defgrv-kind` with `:effect t :fold nil :set <host>`) take the commands,
  with the times in a table beside them indexed by the kind's number.
* Why not grv's arena: the frame's program is fixed for a build, so it is
  scheduled once, at build time; nothing about it is built at run time.

## What each back end declares, and where

One file a back end, beside its host row: `src/hostisa/<option>/<host>.lisp`
(`window/x11_xcb.lisp`, `audio/alsa.lisp`, `gpu/vulkan.lisp`), loaded when
`xspe_host_option` resolves that host (an interface addition to
cmake/switch.cmake: the concrete host's file appended to the build's Lisp
when it exists). It declares:

1. its `defhostisa`: the row, the clock, the resources, the event sources
   (and which are fds);
2. its commands (`defhostcmd`), each with operands, reads and writes, kind,
   events, holds, costs, and splits where the API has them;
3. its measured costs, with how they were measured (a `calibrate` test in
   `tests/hostisa`);
4. what calls of its own the solver's table calls at run time (the
   resolute's functions, one a command, `CTIL_N(<host>_<cmd>)`), and the
   completion stamps it gives for the refresh's feedback;
5. for a host call ctil cannot see into, its footprint for fiber switches.

| Back end | Must add |
|---|---|
| window x11_xcb (branch window) | Present: `present-pixmap` with a target MSC and the `CompleteNotify` / `IdleNotify` events (a special event queue), in place of `CopyArea` + `GetInputFocus`; the connection's fd for the multiplexed wait; the completion's UST as the vsync stamp |
| window sdl3 | strict primitives only; the refresh from `SDL_GetCurrentDisplayMode` |
| window win | DXGI's present (`:sync` with a waitable object: `:fd`-like through `WaitForMultipleObjects`), frame statistics as the stamp |
| Vulkan present (`vulkan/present.c`) | acquire with timeout 0 + a fence (split), present with VK_KHR_present_id/present_wait where the device has them (the stamp), FIFO vs MAILBOX as a resource property (MAILBOX: the queue never blocks, a frame may replace another) |
| i915 raw, android_kms | atomic commit NONBLOCK + PAGE_FLIP_EVENT, the DRM fd; execbuffer2's sync file |
| Adreno raw, Mali raw | the submit's timestamp or event, its sync file or fd |
| Android (branch android) | ASurfaceTransaction's set-buffer + desired present time + apply, the release fences, Choreographer as the vsync source |
| audio (unix: oss, alsa, pulse, pipewire; aaudio, asio, SDL 3) | each host's poll (`taken`, `avail`), its wait's fd, its period as an event source; ASIO and AAudio's callback as a forced thread |
| input (hid) | `hidb_pump` as a poll with its price; nothing to schedule beyond that, the guest's own poll samples |

## The prototype: x11_xcb + the software rasterizer on Xvfb

The scanout of one window/GPU pair, end to end, headless:

| File | What |
|---|---|
| `src/isel/hostisa.lisp` | the forms (`defhostisa`, `defhostcmd`, `defhostcpu`, `defhostframe`), the solver (`hostisa-solve`), the C table (`hostisa-emit-c`), the fiber switches' prices and code forms (`hostisa-switch`, `hostisa-pads`) |
| `src/hostisa/window/x11_xcb.lisp` | x11_xcb as commands: `present-pixmap`, `wait-complete`, `poll-events`, `copy-area` (the window branch's show today, with its split), the vblank's latch |
| `src/hostisa/screen/sw.lisp` | the software rasterizer's picture as work, per pixel |
| `src/hostisa/thread/unix.lisp` | a helper's hand-off, a kernel wait's CPU, the deadline wait's lateness; five host CPUs for fiber switches |
| `tests/hostisa/x11.lisp` | the frame (the guest's frame, the mixer's period, the raster, the present), solved for a guest of 6 ms and one of 11 ms; the fiber switches' forms. The ctest `isel_hostisa` checks its output |
| `tests/hostisa/frameloop.c` | the frame loop on Xvfb: `calibrate` (the tables' numbers), `block`, `thread`, `sched` (the solver's table, `-F 1` with the frame's time fed back) |
| `tests/hostisa/run.sh BUILD [DISPLAY]` | the tables, frameloop built with each, every mode on an Xvfb of its own (`:93`) |

The picture is shown with Present's `PresentPixmap` of a MIT-SHM pixmap at a
target MSC (the window branch's `CopyArea` + `GetInputFocus` has no vblank to
aim at); its `CompleteNotify` gives the vblank's UST and MSC, the refresh's
feedback (`frameloop.c`'s `vblank_at`: the period over the longest
baseline, the phase the lower envelope of the last 32 stamps, since a stamp
is never early); its `IdleNotify` gives the pixmap back.

### Xvfb's vsync

Xvfb has no display: Present runs on its **fake CRTC**, a server timer
every 16666 us (set in whole milliseconds) on CLOCK_MONOTONIC, the clock
the frame loop reads too. What that means for the numbers:

* the refresh is exact and steady, and nothing is ever scanned out: "shown"
  is the server's copy into the window at the timer;
* its MSC counter turns half a period *before* the copy (it is the rounded
  quotient of the time by the period). A `PresentPixmap` aimed at MSC n must
  reach the server before n's counter turns, 8.3 ms before the copy, plus
  the timer's millisecond rounding: measured, 100 % of presents issued
  9.15 ms or more before the copy made it, 15-17 of 20 at 8.6-9.0 ms, none
  at 8 ms. The table's **latch** is 9.7 ms. A real CRTC's latch is the
  driver's vblank evasion, a few hundred microseconds, so **on real
  hardware each latency below that ends in the latch is about 9 ms
  shorter**; the comparisons between the modes hold;
* the completion event arrives 181 us after its UST (median; p99 246 us),
  the timer's and the server's delay;
* fbsd-srv was loaded (load average 4.6-5.7 from other agents' builds) during
  the runs: the rare late frames are the host's scheduling.

Which latch is in force is a fact of the server, not of the build: a γ at
run time between two tables the build made (fake CRTC or a real one; Present
says which through RandR's CRTCs), not a measured number.

### The costs (calibrate, fbsd-srv, 2026-12-09)

| Command | Median | p99 |
|---|---|---|
| `present-pixmap` (+ `xcb_flush`) | 2.8 us CPU | 17.7 us |
| `poll-events` (none there) | 0.48 us | 0.50 us |
| `wait-complete`: the event after its UST | 181 us | 246 us |
| the deadline wait (`ppoll`) late by | 135 us | 170 us |
| a kernel wait's CPU on the waiting thread | 1.35 us | |
| a helper thread's hand-off (signal to wake) | 2.7 us | 6.4 us |
| the raster, 640 x 480 | 33.7 us | |

### What the solver chose

For each guest, 30 choices (3 anchors x 2 places for the mixer x 5 ways
to wait); `tests/golden/isel_hostisa.out` lists them priced. For both:
**anchored at the vblank, the mixer's period after the present's issue,
the completion's wait in the frame's one deadline wait (`:mux`)**. The
lead is the critical path (guest + raster + issue) + the latch + the
margin (the commands' p99 beyond their medians and the deadline wait's
p99 lateness: 185 us). A fiber prices the same as `:mux` here (a 3 ns
switch: the present's tail touches errno and two registers); a helper
thread costs 8.1 us a frame (two hand-offs and their kernel waits);
blocking costs 1.8 us and, with the 11 ms guest, 0.18 ms of wasted wait
(the event's p99 comes after the next frame's start). The leads: 15.9 ms
(the 6 ms guest) and 20.9 ms (the 11 ms one); a measured latency a little
under its lead is the fake timer's millisecond rounding (a copy can fire
early).

### Measured (600 frames, the first 10 left out; ms)

| Guest | Mode | Latency mean | p50 | p99 | Repeated vblanks | Late | Blocked in the API | Asleep by plan |
|---|---|---|---|---|---|---|---|---|
| 6 ms | block (FIFO's order) | 16.66 | 16.74 | 17.55 | 7 | 5 | 6102 | 0 |
| 6 ms | thread (today's: pace + display thread) | 26.41 | 26.03 | 42.36 | 1 | 1 | 37 | 5984 |
| 6 ms | **sched** | **16.20** | 15.67 | 21.00 | 2 | 2 | 9 | 6002 |
| 11 ms | block | 33.16 | 32.84 | 34.91 | **590** | 590 | 12952 | 0 |
| 11 ms | thread | 31.40 | 31.28 | 32.61 | 0 | 0 | 0.3 | 3037 |
| 11 ms | **sched** | **20.65** | 20.39 | 21.76 | 0 | 0 | 10 | 3054 |

* **11 ms**: the fixed blocking order starts each frame at the completion,
  so its issue (11.5 ms later) misses the latch and every frame is shown
  twice (30 fps on a 60 Hz display, 33 ms); today's paced order keeps 60
  but at a random phase plus the display thread's queue (31 ms); the
  table starts the frame 20.9 ms before the vblank it aims at: 60 fps,
  20.7 ms, and 37 % less latency than today's.
* **6 ms**: the latch (9.7 ms of Xvfb's) dominates; the table is 0.5 ms
  better than blocking and 10 ms better than today's. On a real CRTC
  (latch ~0.5 ms) the table's lead would be ~7 ms against blocking's
  16.7.
* **Wasted wait**: blocking spends 37-78 % of the thread's time blocked in
  `xcb_wait_for_special_event`; the table spends it asleep to a deadline,
  with the connection's fd in the same `ppoll` (9 ms blocked in 10 s: the
  picture's idle waits at start-up).

### The guest's frame time as a dynamic input

The user's rule: a dynamic input only where it measurably helps. Scenes of
6 ms and 11 ms alternating every 120 frames, with 0.5 ms of jitter:

| Mode | Latency mean | p50 | p99 | Repeated | Late |
|---|---|---|---|---|---|
| block | 23.37 | 16.95 | 34.81 | 242 | 243 |
| thread (today's) | 28.13 | 28.13 | 29.54 | 0 | 0 |
| sched, table of the 6 ms guest | 22.71 | 16.57 | 34.04 | 4 | 241 |
| sched, table of the worst case (11 ms) | 21.09 / 21.20 / 20.57 | 20.58 | 29.61 | 1 | 1 |
| **sched + the frame's time fed back** (up at once, down by 1/8 a frame) | **18.84 / 18.71 / 18.46** | 17.06 | 24.33 | 2-4 | 2-3 |

(Three runs where three numbers are given.) The feedback gives **2.3 ms
less latency on average (11 %) than the worst case's table**, for one or
two late frames more in 600 (the first heavy frame of a scene). A
symmetric average (by 1/8 both ways) was worse: 16 late frames at the
transitions. On a real CRTC the share would be larger (the latch no
longer hides it). It is justified: **recommended**, asymmetric, its
margin still the build's.

### Fiber switches' code forms

`tests/hostisa/x11.lisp` prices a frame's five switches between three
fibers (the machine's: six registers, vectors, MXCSR, errno, the canary,
its own TLS variable; the present's tail: two registers and errno; the
mixer's: four registers, vectors, MXCSR) on five host CPUs, each priced
by the build's cost model (core's generic-cpu for every host here: only
x86 has models of its own, docs/cost.md) and its save forms (one register
an instruction on x86-64, pairs on arm64, one STMG/LMG for all on s390x,
one PUSH/POP or VPUSH/VPOP on arm32, one stmw/lmw on ppc32). The switch
code runs a few times a frame, so it is cold: each 64-byte line it has costs
a miss from L2 a frame, which is what code size costs at run time; bytes
then break ties.

| CPU | Best | then | Inline |
|---|---|---|---|
| x86-64 | one shared pad, 28 ns a frame, 150 B | a pad a pair 31 ns, 225 B | 45 ns, 550 B |
| arm64 | shared 56 ns, 128 B | pads 65 ns | 81 ns |
| s390x | shared 34 ns, 204 B | pads 39 ns | 59 ns |
| arm32 | **a pad a pair**, 75 ns, 116 B | shared 78 ns, 80 B | 82 ns |
| ppc32 | shared 145 ns | pads 151 ns | 191 ns |

The choice falls out per CPU (arm32's one-instruction saves make exact pads
pay); inlining loses everywhere at a few switches a frame because its copies
are cold. A switch run thousands of times a frame (a guest's fibers) is hot,
and there inlining wins. A present tail's switch is 3 ns on x86-64 against a
helper's 2.7 us hand-off.

### Audio hosts' waits (the audio agent's question)

PulseAudio's and PipeWire's waits are timers. A pipe written from the pa
loop's write callback would give the frame loop's `ppoll` an fd, at one
`write` (about 1 us, a syscall like the kernel wait's 1.35 us) per request
on the pa loop's thread. It pays only where the audio paces the frame loop,
when the loop must wake for a period, not at its own deadline. The
server hosts never pace (`HOST-AUDIO-INFO` 6 is 0), and the mixer's period
sits in the frame's slack, read by a `taken()` poll (0.5 us) at the frame's
deadline wake. So the pipe never pays for pulse. PipeWire's RT thread gets
no syscall in any case. **Recommended: no pipe.** ALSA's and OSS's wait fds
join the deadline wait as they are.

## Open questions

Decisions for the user:

1. **The guest's frame time as a dynamic input:** measured above (2.3 ms,
   11 % less latency, one or two late frames more in 600). Recommended:
   yes, asymmetric.
2. **Xvfb's latch vs a real CRTC's:** two tables and a γ at run time chosen
   by whether Present runs on a fake CRTC. Recommended: yes; the real
   CRTC's latch must be measured on a display (not here: never :0).
3. **Present instead of CopyArea in x11_xcb** (the window agent): needed
   for any vblank-aimed scanout on X11. Recommended: yes, CopyArea kept for
   a server without Present.
4. **The frame's one deadline wait (`ppoll`/`kevent` on every back end's
   fds)** as the run loop's only idle point, in place of `pace-wait`'s
   sleep and the display thread. Recommended: yes, with the run loop's
   pace becoming "the next frame's start" from the table.
5. **grv's declarations for host commands**: recommended to move the
   commands to `defgrv-kind :set <host>` once a second back end's table is
   written; the prototype keeps its own lists.
