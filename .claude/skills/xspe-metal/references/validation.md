# Metal five-tier validation reference

This file defines xspe's strict-first Metal validation workflow from `[MTLVAL]` (`man MetalValidation`, macOS SDK `27.2`) and issue `#185`.

## Critical order rule (`[MTLVAL]`)

Set every `MTL_DEBUG_LAYER*` and `MTL_SHADER_VALIDATION*` environment variable before the process creates any `MTLDevice`. Changes after device creation have no effect.

## Tier 1: Cross-platform Lisp and spec checks (Linux and macOS, planned in #178-#185)

Tier 1 tests require no Mac and no GPU:

- `mtl_gen_fresh` (`-DXSPE_REGEN=ON`): checks `src/isa/mtl/gen/` against SDK definitions.
- `mtl_limits`, `mtl_limits_fold`, `mtl_limits_spec`: verify `cmake/mtllimits.cmake` constant folds and `spec` mode.
- `mtl_sem`, `mtl_cost`, `mtl_emit_sem`, `mtl_trace`: check `defmtl` semantics, cost model, and reference traces.
- `msl_sem`, `msl_emit`: verify MSL lane semantics and emitted shader text.
- `present_mtl_trace`: checks Metal presenter trace output against golden files (`XSPE_MTL_LIMITS=spec`).
- `XSPE_ECL_ORACLE=ON`: compares ctil output against ECL.

## Tier 2: Offline compiler and SDK ABI checks (macOS, no GPU required, planned in #181, #185)

Run the offline Metal compiler as a strict validation gate equivalent to `spirv-val`:

```sh
xcrun -sdk macosx metal -std=metal4.0 -fmetal-math-mode=safe -fmetal-math-fp32-functions=precise -ffp-contract=off -Werror -Wall -Wextra -c shader.metal -o /dev/null
```

Planned Tier 2 ctests: `msl_val`, `isel_*msl_val`, `mtl_layout` (`sizeof`, `_Alignof`, and `offsetof` against `<Metal/Metal.h>`), `mtl_resolute`, and `present_mtl_sdl3`.

## Tier 3: Metal API Validation (default for planned Metal GPU ctests)

Export these `[MTLVAL]` variables before any Metal GPU test so every API warning or error aborts immediately:

```sh
export MTL_DEBUG_LAYER=1
export MTL_DEBUG_LAYER_ERROR_MODE=assert
export MTL_DEBUG_LAYER_WARNING_MODE=assert
export MTL_DEBUG_LAYER_VALIDATE_LOAD_ACTIONS=1
export MTL_DEBUG_LAYER_VALIDATE_STORE_ACTIONS=1
export MTL_DEBUG_LAYER_VALIDATE_UNRETAINED_RESOURCES=4
```

| Variable | Value | Effect (`[MTLVAL]`) |
| --- | --- | --- |
| `MTL_DEBUG_LAYER` | `1` | Enables Metal API validation |
| `MTL_DEBUG_LAYER_ERROR_MODE` | `assert` | Logs and asserts on API errors (default `assert`) |
| `MTL_DEBUG_LAYER_WARNING_MODE` | `assert` | Logs and asserts on warnings (overrides default `ignore`) |
| `MTL_DEBUG_LAYER_VALIDATE_LOAD_ACTIONS` | `1` | Replaces `MTLLoadActionDontCare` with fuchsia clear |
| `MTL_DEBUG_LAYER_VALIDATE_STORE_ACTIONS` | `1` | Writes red and white checkerboard on `MTLStoreActionDontCare` |
| `MTL_DEBUG_LAYER_VALIDATE_UNRETAINED_RESOURCES` | `4` (or `5`) | Bitfield (`0x1` tag non-retained, `0x2` tag retained, `0x4` trap on dealloc). Use `5` (`0x1 \| 0x4`) to tag and trap immediately |

## Tier 4: Metal Shader Validation (GPU-assisted, planned `mtl_shader_val` label)

Export these `[MTLVAL]` variables for GPU memory, texture usage, threadgroup bounds, and stack-overflow instrumentation:

```sh
export MTL_SHADER_VALIDATION=1
export MTL_SHADER_VALIDATION_GLOBAL_MEMORY=1
export MTL_SHADER_VALIDATION_TEXTURE_USAGE=1
export MTL_SHADER_VALIDATION_THREADGROUP_MEMORY=1
export MTL_SHADER_VALIDATION_RESOURCE_USAGE=1
export MTL_SHADER_VALIDATION_STACK_OVERFLOW=1
export MTL_SHADER_VALIDATION_REPORT_TO_STDERR=1
export MTL_SHADER_VALIDATION_ABORT_ON_FAULT=1
```

Pair shader validation with `MTLCommandBufferErrorOptionEncoderExecutionStatus` (`MTLCommandBuffer.h:140`) to find the bad encoder. `MTL_SHADER_VALIDATION_NAN_INF` defaults to `1` (`[MTLVAL]`) and checks vertex interpolants other than `position`. For NaN/Inf hunts or buffer provenance, set `MTL_SHADER_VALIDATION_NAN_INF=1` and `MTL_SHADER_VALIDATION_REPORT_ALLOCATION_STACK_TRACE=1`. Keep `MTL_SHADER_VALIDATION_FAIL_MODE=zerofill` (default) during `ABORT_ON_FAULT=1` runs, or `RETURN_BADFOOD_ON_FAULT=1` for `0x8badf00d` fault tags.

## Tier 5: Frame capture and differential verification (planned in #181, #185)

- **Programmatic capture**: Set `MTL_CAPTURE_ENABLED=1` and `KIT_MTL_CAPTURE=<path.gputrace>` (planned in `#181`, through `MTLCaptureManager` and `MTLCaptureDestinationGPUTraceDocument`) to capture command streams for Xcode Metal Debugger.
- **Differential tests (`#185`)**: `present_mtl_gpu`, `present_mtl_cleargpu`, `present_mtl_raster`, `mtl_fmtdiff`, and headless Vulkan-vs-Metal PPM comparisons check Apple Silicon frames. `isel_*msl_gpu` checks 64+ invocations against the guest interpreter, skips NaN/Inf lanes, and counts them.
