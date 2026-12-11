# Vulkan command prices on the Radeon 610M of a Ryzen 9 9950X3D, with RADV (RAPHAEL_MENDOCINO, 2026-12-11)

Measured with `tools/vkcost` of xspe (`run.sh`; its README.md gives the method). These are the first numbers for
this integrated GPU. The cost model `raphael` takes them (`tools/costgen/costgen.c`). `fits.csv` gives each
command as `cost = A + B1*C1 + ...` with standard errors, and `prices.csv` gives the price of each case.

## Machine

| | |
|---|---|
| GPU | AMD Radeon 610M of the Ryzen 9 9950X3D (RADV RAPHAEL_MENDOCINO, gfx1036, RDNA2, 2 CUs), vendorID 0x1002, deviceID 0x13c0, revision 0xc9, integrated, PCI 0000:11:00.0, Vulkan 1.4.363 |
| Driver | radv Mesa 26.3.1-arch3.5 (driverVersion 0x06803001), driver-id radv |
| OS | Linux 7.3.5-2-cachyos-eac x86_64 (CachyOS) |
| CPU | AMD Ryzen 9 9950X3D, vkcost pinned to core 14 (`taskset -c 14`) |
| vkcost | version 4, case set 2 (fingerprint 6ff8ed89c8539916), Release build of the source of commit `36890757` |
| Timestamps | timestampPeriod 10 ns |

## Which run is which

| folder | runs | conditions | used for |
|---|---|---|---|
| `reference/` | 5 (`--seed 1` to `5`), 21:43 to 22:58 UTC, about 900 s each | desktop open; the machine's discrete GPU (an RX 9060 XT) in use by its user; ctil builds and tests on cores 4 and 5 at times | these prices |

The README asks for a machine that builds nothing. Here ctil's builds and some tests ran on two other cores during
parts of the runs. They used no GPU. The runs' spreads (p5..p95 in `summary.md`) stay narrow for the GPU times,
and the CPU's record times can carry some of that noise.

## Clocks

The `clocks-seedN.csv` files come from `run.sh`'s sampler (250 ms). The shader clock stays at 2200 MHz (its mean
2194 to 2196 MHz in each run, 600 MHz only between cases), the memory clock at 1800 MHz, the busy time at 99%, and
the edge temperature from 46 C to 56 C. The power reads 0 W: the sensor does not give an integrated GPU's power.
The clocks were not locked.

## Main results

GPU time per command at the largest N, the median of the 5 runs.

* **A submit and its wait take about 22 us of the CPU**: `vkWaitForFences` 21.6 us (20.7 to 31.3),
  `vkWaitSemaphores` 22.8 us, `vkQueueWaitIdle` 21.9 us. The RX 9060 XT's are about 42 us
  (`amd/rdna4/gfx1200/7590-c0`, on another machine with a Ryzen 5 3600): this GPU shares the CPU's memory and
  is not behind PCIe.
* **A draw of 3 vertices into 1 pixel costs 16 ns** on the GPU with a trivial pipeline, and records in 6.2 ns. A
  dispatch of 1 group costs 14 ns, and records in 12 ns.
* **Barriers merge when many come together.** At N=4096, a barrier of images, buffers or memory costs 0.1 to
  0.2 ns. A discard to a colour attachment costs 524 ns.
* **Events**: a set costs 144 ns, a set and wait about 1022 to 1044 ns.
