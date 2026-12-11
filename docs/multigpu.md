<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
# More than one GPU in a build

A build can drive more than one GPU device: an RX 9060 XT and the Radeon 610M of the same Ryzen, an Intel iGPU and
an AMD dGPU, or four Voodoo2 cards. Each device is a **slot**, with its host, its model and its cost model. The
build's dispatches are shared among the slots by their prices. A build of one device, the default, pays nothing for
this: no slot table, no test, no indirection ([design.md](design.md), "Zero cost").

## Index

* [The slots](#the-slots)
* [Prices](#prices)
* [Sharing a dispatch](#sharing-a-dispatch)
* [What a build of one device keeps](#what-a-build-of-one-device-keeps)
* [Safety](#safety)
* [Steps](#steps)

## The slots

`XSPE_GPUS` lists the slots, the first one the device that presents (the window's, the scanout's):

```sh
cmake -B build-2gpu -DXSPE_GPUS="amdgpu:gfx1200@0000:03:00.0;amdgpu:gfx1036@0000:11:00.0"
cmake -B build-mix  -DXSPE_GPUS="i915:tgl@0000:00:02.0;amdgpu:gfx1201@0000:03:00.0"
cmake -B build-sli  -DXSPE_GPUS="voodoo:voodoo2;voodoo:voodoo2;voodoo:voodoo2;voodoo:voodoo2"
```

A slot is `HOST[:MODEL][@DEVICE][=COST]`:

| part | what | default |
|---|---|---|
| `HOST` | an `XSPE_GPU` host | (none) |
| `MODEL` | the model of the host's ISA (`src/isa/<isa>/model/<model>.lisp`) | the host's default model |
| `DEVICE` | the PCI address (`DDDD:BB:DD.F`) of the device the slot opens | the host's own choice, in the slot's order |
| `COST` | its cost model (`src/isa/spirv/cost/...`, `src/isa/voodoo/cost.lisp`) | the device's model in `src/isa/vk/gpus.lisp` (by the PCI address's vendor and device IDs), else the model's |

Configure checks the list. All slots are raw hosts, or all are Vulkan: a build is never both
([CLAUDE.md](../CLAUDE.md), "GPU back ends"). Two slots of one host and two models load that host's ISA with both
models. `XSPE_GPU` is the first slot's host. Configure writes the table into `<build>/gen/gpuslots.lisp`, one
`defgpuslot` a slot, with its resolved model, cost model and device.

## Prices

The solver prices a dispatch on each slot in femtoseconds, from the slot's cost model and the dispatch's facts (its
operations by class, its items, its bytes in and out). One rule serves every host (`gpu-slot-price` in
[src/core/gpuslot.lisp](../src/core/gpuslot.lisp)): the item's rows in the model's unit, times the time of that
unit.

* **work**: the item's operations priced by the slot's rows (in fadds), times the device's time of one fadd over
  the whole device, `:fadd-fs` (femtoseconds, the reference test of the model's run: 134 for the RX 9060 XT, 3526
  for the Radeon 610M). A Voodoo's model is in clocks: its item is a pixel (`:pixel`), its launch a triangle's
  setup (`:setup`), and a clock is `:clock-mhz`'s. A model without the time of its unit (the generic model) or
  without a class of the item cannot price the work: its slot takes no share, and the plan names why.
* **launch**: the measured fit of the dispatch command (`vkCmdDispatch`'s `:a` and `:groups-of-64`,
  `tools/vkcost`), plus the item list `:launch` in the model's classes. A model with neither is priced 0 and named
  once: a cost in speed, never a wrong result.
* **move** (step 2): the bytes that another slot owns, at the bus's measured rate (`vkCmdCopyBuffer`'s fit from
  host-visible memory).

A host that cannot run a dispatch has no price for it: a Voodoo has no compute, so only the rasterizer's spans go to
it.

## Sharing a dispatch

Two ways, which the plan chooses for each pass:

* **Static.** The build knows the pass and its size (a constant, or a bound): the solver at build time fixes the
  pass to one slot, or to fixed shares of its items. The generated code calls each slot's dispatch with its share as
  constants.
* **Dynamic.** The size is known only at run time: the build bakes each slot's line, `launch + items * per-item`, and
  the run splits the items by them, so that all slots end together (`gpu-split`, in the static subset). It is one
  linear pass over at most 8 slots, in double precision, after an insertion sort by launch (a slot whose launch is
  later than the end of the slots before it does not take part). The shares are whole groups, and the rest goes to
  the fastest slot. A slot's per-item price
  changes at run time only where a measurement shows that the run is better for it ([CLAUDE.md](../CLAUDE.md),
  "Use a dynamic value at run time only when a measurement shows that it makes the run better").

The shares are whole groups (a workgroup, a Voodoo's scanline pair). A Voodoo2 SLI pair interleaves scanlines, its
own hardware split; four cards are two SLI pairs, and the solver splits the frame between the pairs.

## What a build of one device keeps

With `XSPE_GPUS` empty (or one slot) the build is as before: `XSPE_GPU_MULTI` is off, configure writes no
`gen/gpuslots.lisp`, the table and the solver are not loaded, and a dispatch expands to the host's own call. The
test `gpu_multi_zero` checks that the kit's ctil input (`gen/kit.rsp`) names no slot file.

## Safety

A slot opens only its own device: the PCI address, and for amdgpu the model's family (`:amdgpu-family`), as
`amdgpu-open` checks today. A test never opens a device it did not name. On a machine whose dGPU is in use, the
tests run their raw slots on the iGPU only (two slots on one device are two contexts, which tests the sharing).

## Steps

1. The table and the prices: `XSPE_GPUS` ([cmake/gpuslots.cmake](../cmake/gpuslots.cmake)), `gen/gpuslots.lisp`,
   `:fadd-fs` from costgen, the solver, and its tests with no GPU (`core_gpuslot`, `gpu_multi_zero`). Done: the
   slots after 0 are priced, not yet driven.
2. The run-time split, and two amdgpu slots: per-slot devices and kernels for two RDNA models.
3. i915 with amdgpu; the Voodoo's SLI pairs; Vulkan slots (one `VkDevice` a slot).

For the maintainer:
1. The list's syntax. (a) `XSPE_GPUS`, one list of slots, as above. (b) `XSPE_GPU` takes a list. I suggest (a):
   `XSPE_GPU` keeps one meaning, and every build of today is unchanged.
2. The CPU as a slot (the software rasterizer and `grvrun`). (a) A slot `sw` in the list. (b) Always a slot of a
   build with more than one device. I suggest (a): the build says it, as the other slots.
