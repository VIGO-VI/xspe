---
name: xspe-profile
description: "Measure xspe before and after a change for speed. It covers the binary, `rec_bench`, `--profile`, ctil, `perf` on Linux, and `pmcstat` on FreeBSD. It also covers Apple Silicon Metal tools (`MTL_HUD_ENABLED`, `Metal System Trace`, `sample`, `MTLCaptureManager`). Use it before each change made for speed, and to show that a change helped."
---

# Measure before you change

A change for speed starts with a measurement that names the cost. Measure again after the change, on the same
input, with the same build options. Give both numbers in the PR body.

## Rules for a measurement

- Use `--deterministic` to compare two builds. The same image and options give the same instructions and frames
  each time. Use the paced default only for the real frame rate.
- Run each case 3 times or more, and give the median. One run is noise.
- Do not build or run other tests while you measure. On a shared machine, tell the other users first.
- Measure a scene, not the boot. Write a save state at the scene one time, and start each run from it
  (`docs/run.md`, "Save states").
- A build is specific to its CPU and GPU (`-march=native`, the Vulkan limits, the cost models). Compare builds that
  the same machine made, with the same `XSPE_COST_CPU`.

## The summary of a run

```sh
build/kit --headless --deterministic --frames 300 IMAGE 2>&1 | tail -4
build/kit --headless --deterministic --load-state st/scene.st --frames 60 IMAGE 2>&1 | tail -4
```

The last lines give these numbers:

- the instructions, the flips, and the virtual and real time.
- the frame rate (emulated and real), and the guest instructions each second.
- the blocks of the recompiler, with the native and the interpreted instructions.

The share of native instructions tells how much of the guest code the pairs cover (`docs/rec.md`, "Speed").

## Where the time goes

| Question | Tool |
| --- | --- |
| which HLE functions and syscalls the guest calls, and where threads spin | `--profile` |
| which C functions of the binary are hot | `perf` on Linux, `pmcstat` on FreeBSD, `sample` or `Time Profiler` on macOS |
| Apple Silicon GPU stages and stalls | `MTL_HUD_ENABLED=1`, `xcrun xctrace` (`Metal System Trace`), `MTL_CAPTURE_ENABLED=1` |
| the speed of the recompiler against the interpreter | `rec_bench` |
| the time of ctil to lower the binary | the ctil command of the `kit` target, timed |
| the time of the solver for the proofs | the output of `isel_prove` |

### `--profile`

```sh
build/kit --no-gpu --deterministic --profile --frames 300 IMAGE 2>&1 | grep -n '^\(calls\|slices\)' | head -40
```

`calls N module::function` lists each HLE function with one call or more for each million instructions.
`slices N pc ADDR thread ID` lists the guest addresses where 50 scheduler slices or more ended. A thread that
polls a label or tries a lock again shows at the top. That is a wait, not a cost of the CPU.

### perf (Linux)

```sh
perf record -g -o $SCRATCH/kit.perf build/kit --no-gpu --deterministic --frames 60 IMAGE
perf report -i $SCRATCH/kit.perf --no-children --sort symbol | head -40
```

### pmcstat (FreeBSD)

```sh
pmcstat -n 50000 -P CPU_CLK_UNHALTED.THREAD_P -O $SCRATCH/kit.pmc build/kit --no-gpu --deterministic --frames 60 IMAGE
pmcstat -R $SCRATCH/kit.pmc -G $SCRATCH/kit.txt
```

On FreeBSD, use `--no-gpu`. pmcstat stops its samples when the NVIDIA driver loads.

- The functions of the lowered description keep their names: `f_<package>__<name>_<n>`. Find the Lisp function from
  that name.
- Recompiled guest code shows as unknown. Its share is the time in the code cache.
- Put the sample files in the scratchpad (`$SCRATCH` above). Do not commit them.

### macOS and Apple Silicon (Metal)

Use Apple's native telemetry and Instruments workflows (`[MTLPROF]`, see `xspe-metal` `references/profiling.md`):

```sh
MTL_HUD_ENABLED=1 MTL_HUD_LOG_ENABLED=1 build/kit --headless --deterministic --frames 120 IMAGE
xcrun xctrace record --template 'Metal System Trace' --output $SCRATCH/metal.trace --launch -- build/kit --headless --deterministic --frames 120 IMAGE
sample <pid> 5 -file $SCRATCH/kit-sample.txt && ps -p <pid> -o pid,time,%cpu
```

- Set `MTL_CAPTURE_ENABLED=1` with `KIT_MTL_CAPTURE=$SCRATCH/frame.gputrace` (planned in `#181`) to inspect per-draw counters in Xcode Metal Debugger.
- Native Metal timestamps use `MTLCounterSampleBuffer` with `MTLCounterSamplingPointAtStageBoundary` (not draw-boundary sampling on Apple Silicon TBDR).
- Interleave A/B/B/A runs because fanless Apple Silicon devices throttle under sustained load. Check `ps -o time` for **CPU seconds per frame**.

### The recompiler

```sh
ctest --test-dir build -R rec_bench -V | tail -20
```

`rec_bench` times the interpreter and the recompiler on the same programs, and fails on `DIFFER`. Give its ratios
before and after. A change to the cost model or to the cover changes the plans. Check that `rec_diff` still passes.

### ctil

The lower of the binary takes about 40 s, and the C compile about 20 s. A change to `tools/ctil/src/lower.c`,
`eval.c` or a macro that many bodies use can change that time.

```sh
ninja -C build -t commands kit | grep -m1 -- '--emit'      # the exact ctil command of the binary
/usr/bin/time -v <that command> 2>&1 | grep -E 'Elapsed|Maximum resident'
CTIL_GC_STATS=1 <that command> 2>&1 | tail -3              # the collections
```

## Report

- Give the input (the scene or the state, the frame count), the options, and the commit of each build.
- Give the median and the spread of each number, before and after.
- Say what the measurement named as the cost, and how the change removes it. A change that does not move the
  number that the profile named is not a speed change. Do not keep it for speed.
