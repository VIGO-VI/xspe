# Apple Metal specifications and SDK reference

This file pins exact Apple Metal rules from `[MSLSPEC]` (Version 4.1, 2026-06-04), `[MTLFST]` (23 October 2026), `[MTLSDK]` (macOS SDK `27.2`, build `26B118`), and `[APPLEM5]`.

## GPU families (`MTLGPUFamily`)

`MTLDevice.h` defines the Apple GPU family enum values that `cmake/mtllimits.cmake` and `src/isa/mtl/model/` (planned in `#178`) map at build time:

| Enum | Value | Target hardware and baseline role |
| --- | --- | --- |
| `MTLGPUFamilyApple5` | `1005` | A12, minimum mobile baseline with raster order groups |
| `MTLGPUFamilyApple6` | `1006` | A13, adds 32 residency sets per queue and command buffer |
| `MTLGPUFamilyApple7` | `1007` | M1 and A14, Apple Silicon Mac baseline |
| `MTLGPUFamilyApple8` | `1008` | M2, A15, and A16, SIMD-group matrix and dynamic cache limits |
| `MTLGPUFamilyApple9` | `1009` | M3, M4, A17, and A18, dynamic cache and mesh shading updates |
| `MTLGPUFamilyApple10` | `1010` | M5 and A19, Metal 4 feature alignment |
| `MTLGPUFamilyApple11` | `1011` | Latest Apple family enum in SDK `27.2` (`MTLDevice.h:243`) |
| `MTLGPUFamilyMetal3` | `5001` | Metal 3 capability baseline (macOS 13+, iOS 16+, minimum `Apple7` per `[MTLFST]` Footnote 1) |
| `MTLGPUFamilyMetal4` | `5002` | Metal 4 capability baseline (macOS 26+, iOS 26+, minimum `Apple7` per `[MTLFST]` Footnote 1) |

Apple deprecates `MTLGPUFamilyMac2` (`2002`) in macOS 27.0 and points callers to `MTLGPUFamilyApple7` (`MTLDevice.h:246`). The October 2026 `[MTLFST]` omits `Mac2` and lists `Apple2` through `Apple11`. Keep `mac2` in `src/isa/mtl/model/` (planned in `#178`) only if Intel or AMD Mac builds remain active.

## Metal Shading Language (MSL 3.2 and 4.0)

`MTLLibrary.h` defines `MTLLanguageVersion3_0` through `MTLLanguageVersion4_1` (`MTLLanguageVersion3_2` for macOS 15+ and iOS 18+, `MTLLanguageVersion4_0` for macOS 26+ and iOS 26+).

- **Address spaces (`[MSLSPEC]`)**:
  - `device`: read/write GPU buffer memory with arbitrary size.
  - `constant`: read-only uniform memory optimised for broadcast across SIMD-group lanes.
  - `threadgroup`: fast on-chip shared memory per threadgroup.
  - `thread`: private per-thread registers and stack.
- **IEEE 754 precision (`[MTLSDK]` `MTLLibrary.h:269-338`, `[MSLSPEC]` 1.6.3, `[APPLEM5]`)**:
  - Set `MTLCompileOptions.mathMode = MTLMathModeSafe` (`0`) to block unsafe reassociation and reciprocal approximations.
  - Note that `MTLMathModeSafe` keeps statement-level FP contraction active (`[MSLSPEC]` 1.6.3, `[APPLEM5]`). Emit `#pragma METAL fp contract(off)` (or `-ffp-contract=off`) in shaders that require unfused IEEE 754 multiply and add.
  - Set `MTLCompileOptions.mathFloatingPointFunctions = MTLMathFloatingPointFunctionsPrecise` (`1`) to replace `MTLMathFloatingPointFunctionsFast`.
  - Match CMake's `-ffp-contract=off` and Vulkan's `[FLOATCTL]` `SignedZeroInfNanPreserve` rules across translated shaders.
  - Note that `Apple10` flushes dynamic FP32 subnormal inputs and outputs to zero (`[APPLEM5]`), and hardware FP32 denormals begin at `Apple11` (`[MTLFST]` p. 6).
- **SIMD-group and tile features**:
  - Use `simd_*` shuffle, ballot, and reduction intrinsics instead of barriers inside one SIMD group.
  - Use raster order groups (`[[raster_order_group(n)]]`) and `[[color(n)]]` fragment parameters for programmable blending on Apple Silicon.

## Pixel formats and derived conversions

- Consult `[MTLFST]` per `MTLGPUFamily` for filterable, colour-renderable, blendable, MSAA, and resolve support on every `MTLPixelFormat`.
- **Compressed textures**: Apple Silicon and iOS support native ASTC (`MTLPixelFormatASTC_*`), while macOS supports BC1 through BC7 (`MTLPixelFormatBC*`).
- **Depth-stencil formats**: Apple Silicon lacks `MTLPixelFormatDepth24Unorm_Stencil8`, and macOS 27.0 deprecates `isDepth24Stencil8PixelFormatSupported` (`[MTLSDK]`, `[APPLEM5]`). Use `MTLPixelFormatDepth32Float_Stencil8` as the hardware target on Apple Silicon and derive conversions in `src/core/texfmt.lisp`.
- Report unsupported formats once and count skipped draws rather than write a wrong format silently.

## Storage modes (`MTLResource.h:82-87`)

| Mode | Memory and behaviour | Use in xspe |
| --- | --- | --- |
| `MTLStorageModeShared` (`0`) | Unified CPU and GPU coherent memory | Upload buffers and CPU readbacks on Apple Silicon and iOS |
| `MTLStorageModePrivate` (`2`) | GPU-only memory with hardware lossless compression | Render targets, depth attachments, and sampled textures |
| `MTLStorageModeMemoryless` (`3`) | On-chip tile memory with no RAM allocation | Transient depth, stencil, and MSAA attachments |
| `MTLStorageModeManaged` (`1`) | Deprecated in macOS 27.0, unavailable on iOS | Avoid on Apple Silicon and iOS. Use `Shared` |

## Binding, residency, and Metal 4

- **Tier 2 argument buffers and `MTLResidencySet`**: Track buffers, textures, and heaps with `addAllocation:`, `commit`, `requestResidency`, and `endResidency` (`MTLResidencySet.h`). `[MTLFST]` caps `MTLResidencySet` attachments at 32 per command queue and 32 per command buffer on Apple Family 6+. Tier 2 argument buffers support 128 samplers per stage on `Apple6`, 996 on `Apple7`-`Apple8`, and 500,000 on `Apple9`-`Apple11` (`[MTLFST]` p. 8, `[APPLEM5]`).
- **Pipeline compilation**: Cache compiled pipelines across runs with `MTLBinaryArchive` (`#179`, `#181`).
- **Metal 4 decoupled model (`#178`, `#179`)**: `MTL4CommandAllocator` holds command memory separately from `MTL4CommandBuffer`, and `MTL4CommandQueue` submits them. `MTL4ComputeCommandEncoder` merges blit and compute, while `MTL4ArgumentTable` binds resources. Gate Metal 4 behind build-time `defmodel` features with a Metal 3.2 baseline fallback.
