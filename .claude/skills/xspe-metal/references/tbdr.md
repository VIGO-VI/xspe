# Apple Silicon TBDR and enterprise Metal patterns

This file covers Apple Silicon Tile-Based Deferred Rendering (`[MTLTBDR]`) and scaled patterns from enterprise native Metal codebases.

## Tile memory lifecycle and load/store actions

Apple Silicon GPUs split each render target into screen-space tiles and execute vertex work before fragment work per tile (`[MTLTBDR]`). Wrong load or store actions force extra DRAM traffic and break hardware compression.

| State | `MTLLoadAction` | `MTLStoreAction` | Reason |
| --- | --- | --- | --- |
| Fresh full-target draw | `MTLLoadActionDontCare` or `Clear` | `MTLStoreActionStore` | Avoid a load of stale tile data from RAM |
| Transient depth or MSAA | `MTLLoadActionClear` | `MTLStoreActionDontCare` | Keep depth or MSAA samples purely inside tile memory |
| MSAA resolve | `MTLLoadActionClear` | `MTLStoreActionMultisampleResolve` | Resolve to the target without a multisample RAM write |
| Mid-frame readback | `MTLLoadActionLoad` | `MTLStoreActionStore` | Preserve previous pass results when a split occurs |

`MTLRenderPassDescriptor.h:140` deprecates `storeActionOptions` on Apple Silicon because custom sample-position store options have no effect there. Always test load and store choices under `MTL_DEBUG_LAYER_VALIDATE_LOAD_ACTIONS=1` and `MTL_DEBUG_LAYER_VALIDATE_STORE_ACTIONS=1` (`[MTLVAL]`).

## Unified memory and lossless compression

- **Render targets and textures (`MTLStorageModePrivate`)**: Private allocations unlock Apple GPU lossless framebuffer and texture compression.
- **Transient attachments (`MTLStorageModeMemoryless`)**: Memoryless depth and MSAA textures consume zero system RAM and never touch DRAM.
- **Uploads and readbacks (`MTLStorageModeShared`)**: Apple Silicon and iOS unify CPU and GPU memory, so `Shared` buffers avoid staging blit copies. Keep `Shared` uploads double-buffered or triple-buffered per frame in flight to prevent CPU-GPU races.

## Programmable blending and raster order groups

Guest GPUs such as PS Vita GXM (flag 7) read the current destination pixel inside a fragment shader.

- On Apple Silicon (`[MTLTBDR]`, `[MSLSPEC]`), read the tile colour directly through fragment input `[[color(n)]]` inside one render pass.
- Add `[[raster_order_group(n)]]` when fragment invocations read and write shared buffer or texture addresses in primitive submission order.
- This native path avoids render-pass splits and Vulkan-style `GENERAL` layout barriers.

## Coordinates, rasterisation, and exact fallbacks

- **Clip-space Z**: Metal uses `[0, 1]` clip-space depth. Map guest clip coordinates (`[-1, 1]` on RSX, or GXM depth transforms) in the vertex shader or viewport, never silently clamp out-of-range values.
- **Winding and provoking vertex**: Map guest front-face winding to `MTLWinding` and follow first-vertex provoking conventions (`[MOLTENVK]`).
- **Exact compute rasterisation (`src/present/raster.lisp`, `#183`)**: Keep integer compute shaders when fixed-function coverage or rounding differs from PS1 GPU or PS2 GS rules.

## Synchronisation and resource residency

- Attach long-lived heaps and textures to `MTLResidencySet` on the `MTLCommandQueue` and dynamic per-frame allocations to the `MTLCommandBuffer` (`MTLResidencySet.h`).
- On pre-Apple6 or Metal 3 fallback paths, call `useResource:usage:stages:` or `useHeap:stages:` explicitly before draws or dispatches that read argument buffers.
- Synchronise cross-pass hazards on untracked resources with `MTLFence` (within a queue) or `MTLEvent` (across queues or CPU-GPU sync).
- Do not pass `MTLRenderStages.fragment` or `.tile` in `after`, or `MTLBarrierScope.renderTargets`, to render-pass `memoryBarrier` on `Apple3`-`Apple11` (`[MTLFST]` Footnote 3).

## Enterprise native Metal references (`docs/refs.md`)

Consult these proven codebases for `src/isa/mtl`, `src/isa/msl`, and `tools/ctil/resolute/metal`:

| Project | Licence | What to consult |
| --- | --- | --- |
| `[DAWN]` | BSD-3-Clause | `src/dawn/native/metal/`: validation discipline, `MTLGPUFamily` capability matrices, residency, MSL lowering |
| `[WGPU]` | MIT OR Apache-2.0 | `wgpu-hal/src/metal/`: command encoding, pipeline state caches, storage mode selection, format tables |
| `[SDL3MTL]` | Zlib | `src/gpu/metal/SDL_gpu_metal.m`: compact Objective-C Metal presenter, `SDL_Metal_CreateView`, `CAMetalLayer` |
| `[DXMT]` | MIT | Metal 3 Tier 2 argument buffers, `MTLResidencySet` lifecycle, async pipeline compile, MSL emission |
| `[MESAMTL]` | MIT | `src/asahi/` (TBDR, float rounding, lossless compression) and `src/kosmickrisp/` (`MTLResidencySet`, MSL lowering) |
| `[MOLTENVK]` | Apache-2.0 | Apple GPU family tables, viewport and provoking-vertex mapping, Vulkan-vs-Metal differential checks |
| `[DOLPHIN]` | GPL-2.0-or-later | `Source/Core/VideoBackends/Metal/`: framebuffer feedback, programmable blending, depth/stencil readback |
| `[PCSX2]` | GPL-3.0-or-later | `pcsx2/GS/Renderers/Metal/`: GS Metal device info, texture cache, and `tfx.metal` shaders |
