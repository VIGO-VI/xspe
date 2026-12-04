# Apple Silicon Metal profiling reference

This file covers Apple Silicon GPU and CPU profiling workflows from `[MTLPROF]` and `[MTLSDK]` (macOS SDK `27.2`).

## 1. Live telemetry: Metal Performance HUD

Use `MTL_HUD_ENABLED=1` to inspect frame time, GPU time, memory footprint, and display cadence live on macOS and iOS:

```sh
MTL_HUD_ENABLED=1 MTL_HUD_LOG_ENABLED=1 MTL_HUD_LOG_SHADER_ENABLED=1 build/kit IMAGE
```

On macOS GUI launches through LaunchServices, set `/bin/launchctl setenv MTL_HUD_ENABLED 1` and remove it after the session. The HUD samples encoder GPU time with counter sample buffers, so disable it if you attach manual `MTLCounterSampleBuffer` reads.

## 2. Temporal profiling: Instruments Metal System Trace

Record cross-frame CPU encoding, GPU shader stages, queue stalls, residency transitions, and thermal state from the CLI with `xcrun xctrace`:

```sh
xcrun xctrace record --template 'Metal System Trace' --output $SCRATCH/metal.trace --launch -- build/kit --headless --deterministic --frames 120 IMAGE
```

Inspect `Metal System Trace` in Instruments to separate CPU command-encoding stalls from GPU vertex, fragment, compute, or blit saturation. Use `--template 'Time Profiler'` for CPU symbol sampling on macOS or iOS devices.

## 3. Native GPU timestamps: `MTLCounterSampleBuffer`

- Query `MTLDevice.supportsCounterSampling:` with `MTLCounterSamplingPointAtStageBoundary` (`MTLDevice.h:356`, `1197`) before sampling.
- Apple Silicon TBDR executes vertex and fragment stages across tiles rather than draw-by-draw in sequence, so hardware supports stage-boundary sampling rather than draw-boundary sampling.
- Attach `sampleBufferAttachments` on render, compute, and blit pass descriptors (`MTLRenderPass.h:252`, `MTLComputePass.h:37`, `MTLBlitPass.h:35`). On Metal 4 (`MTL4Counters.h`), use `MTL4CounterHeap`.

## 4. Per-draw GPU inspection: `MTLCaptureManager`

Capture a `.gputrace` document when a counter or frame anomaly needs per-draw inspection in Xcode Metal Debugger:

```sh
MTL_CAPTURE_ENABLED=1 KIT_MTL_CAPTURE=$SCRATCH/frame.gputrace build/kit --headless --deterministic --frames 10 IMAGE
```

(`#181` plans `KIT_MTL_CAPTURE`.) Open `$SCRATCH/frame.gputrace` in Xcode to inspect shader occupancy, ALU vs memory stalls, bandwidth, and tile-memory traffic per encoder.

## 5. CPU sampling on macOS: `sample` and `ps`

```sh
sample <pid> 5 -file $SCRATCH/kit-sample.txt
ps -p <pid> -o pid,time,%cpu
```

`sample` samples every thread, so idle threads can skew percentages. Check `ps -o time`, compute **CPU seconds per frame**, and use `sample` only for the call-tree split.

## 6. Apple Silicon measurement protocol

- Run `--deterministic` with identical `XSPE_MTL_LIMITS` and `XSPE_COST_GPU` settings across both builds.
- Run at least 3 trials per configuration and report the median and spread.
- Interleave A/B/B/A runs because fanless Apple Silicon devices throttle after sustained load.
- Verify output frames with `--dump-frames` so a faster run never hides wrong pixels.
- Store `.trace`, `.gputrace`, and sample logs in `$SCRATCH`, never inside the repository.
