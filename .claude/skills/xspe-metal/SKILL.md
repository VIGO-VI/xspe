---
name: xspe-metal
description: "Native Metal 4 GPU host skill for xspe on macOS 26+ and iOS 26+ (`XSPE_GPU=mtl`, `Apple7`+, planned in #176). It covers `src/isa/mtl`, `src/isa/msl`, Objective-C `.m` (MRC) resolutes in `tools/ctil/resolute/metal`, Apple Silicon TBDR, MSL 4.0 and 4.1, strict validation, and profiling. Use it for Metal commands, MSL shaders, Objective-C resolutes, Apple GPU limits, Metal validation, or Apple Silicon profiling."
---

# Native Metal host for xspe

xspe treats the Metal API and Metal Shading Language as host ISAs, just like Vulkan and SPIR-V (`docs/isa.md`). Umbrella issue `#176` plans this Metal backend across sub-issues `#177` through `#186`. Today `main` implements only `XSPE_GPU=vk`, so every `#176` path, switch, and test below carries its planned sub-issue number.

## Architecture in xspe (planned in #176)

- **API ISA (`src/isa/mtl/`, planned in `#179`)**: Each Metal command acts on the shared abstract graphics state (`src/core/gfx.lisp`). Generated SDK definitions live in `src/isa/mtl/gen/` (`tools/mtlgen`, planned in `#178`).
- **Shader ISA (`src/isa/msl/`, planned in `#180`)**: MSL instructions use the 4-lane vocabulary of `src/core/shade.lisp` with a `:role :gpu` cost model.
- **Objective-C resolute (`tools/ctil/resolute/metal/`, planned in `#181`)**: Thin `.m` platform calls with Manual Retain/Release (MRC, no ARC) connect lowered C to `Metal.framework` and `QuartzCore.framework`. The `sdl3` resolute handles `SDL_WINDOW_METAL` and `CAMetalLayer`.
- **Zero-cost limits (`cmake/mtllimits.cmake`, planned in `#178`)**: Configure-time device probes (`XSPE_MTL_LIMITS=device|spec`) and `defmodel` entries fold GPU family features into compile-time constants (`<build>/gen/mtllimits.{lisp,h}`).
- **Shared presenter (`src/present/`, planned in `#182`, `#183`)**: One backend-neutral presenter core serves `vk` and `mtl` through build-time selection with zero runtime dispatch.

## Authoritative sources (`docs/refs.md`)

1. **Primary authority (Apple specifications and SDK)**:
   - `[MSLSPEC]` (Metal Shading Language Specification v3.2 and v4.0)
   - `[MTLFST]` (Metal Feature Set Tables)
   - `[MTLSDK]` (macOS SDK `27.2` `Metal.framework` and `QuartzCore.framework` headers)
   - `[MTLVAL]` (`MetalValidation(1)` manual page)
   - `[MTLTBDR]` (Apple Silicon TBDR and Unified Memory Architecture guides)
   - `[MTLPROF]` (Metal Performance HUD, Xcode Metal Debugger, and Instruments `Metal System Trace`)
2. **Enterprise native Metal references**: Consult `[DAWN]`, `[WGPU]`, `[SDL3MTL]`, `[DXMT]`, `[MESAMTL]`, and `[MOLTENVK]` for scaled patterns (`docs/refs.md`). Keep copyright lines and attribution if you port code. Never cite ScarletNX as a Metal authority.

## Mandatory Metal rules

- **Exact IEEE 754 math**: Compile MSL pipelines with `MTLMathModeSafe` and `MTLMathFloatingPointFunctionsPrecise` (`[MSLSPEC]`, `[MTLSDK]`). The SDK default uses fast math and breaks guest float rules.
- **Zero runtime capability dispatch**: Fold `MTLGPUFamily` limits and features through `defmodel` and `build-case` at transpile time (`CLAUDE.md`).
- **TBDR and unified memory discipline**: Set exact `MTLLoadAction` and `MTLStoreAction` values (`[MTLTBDR]`). Use `MTLStorageModePrivate` for render targets, `MTLStorageModeMemoryless` for transient depth or MSAA, and `MTLStorageModeShared` for unified-memory uploads. Avoid deprecated `MTLStorageModeManaged` on Apple Silicon and iOS (`[MTLSDK]`).
- **Metal 4 native submission and residency**: Require `Apple7`+ on macOS 26+ and iOS 26+ (`MTLGPUFamilyMetal4`, and omit `Mac2` and Metal 3 fallbacks). Use `MTL4ArgumentTable`, `MTL4CommandAllocator`, `MTL4CommandBuffer`, `MTL4ComputeCommandEncoder`, `MTL4PipelineDataSetSerializer`, and `MTLResidencySet`.
- **Native hardware over software workarounds**: Use `[[color(n)]]` programmable blending and raster order groups on Apple Silicon for in-place reads. Keep integer compute rasterisation (`src/present/raster.lisp`, planned in `#183`) only where fixed-function hardware cannot match guest rounding.
- **Strict-first validation**: Run `xcrun metal -Werror`, `MTL_DEBUG_LAYER=1` in assert mode, and `MTL_SHADER_VALIDATION=1` (`[MTLVAL]`).
- **No silent wrong pixels**: Refuse, count, or name an unsupported format or feature once.

## Reference files

| Topic | File |
| --- | --- |
| MSL 4.0/4.1, `Apple7`+ GPU families, formats, residency, Metal 4 | `references/specs.md` |
| Apple Silicon TBDR, load/store, storage, enterprise patterns | `references/tbdr.md` |
| Five-tier validation, `xcrun metal`, `MetalValidation(1)` recipes | `references/validation.md` |
| `MTL_HUD_ENABLED`, `Metal System Trace`, counters, `sample` | `references/profiling.md` |
