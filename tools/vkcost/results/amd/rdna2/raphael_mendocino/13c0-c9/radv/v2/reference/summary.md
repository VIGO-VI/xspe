
## Sync

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdPipelineBarrier2 | image 1024 rgba8 color-attachment<->shader-read, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 36 ns |
| vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->transfer-src, sync1 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 480 ns | 0.0 ns | 35 ns |
| vkCmdPipelineBarrier | image 1024 rgba8 undefined->color-attachment (discard), sync1 |  | 524 ns (N=4096) | 523 ns..524 ns | 960 ns | 524 ns | 157 ns |
| vkCmdPipelineBarrier2 | memory transfer->fragment, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 24 ns |
| vkCmdSetEvent2/vkCmdWaitEvents2 | reset, transfer->transfer, sync2 |  | 144 ns (N=4096) | 144 ns..146 ns | 160 ns | 144 ns | 9.9 ns |
| vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait, transfer->transfer, sync2 |  | 1022 ns (N=4096) | 1008 ns..1036 ns | 880 ns | 1036 ns | 46 ns |
| vkCmdPipelineBarrier2 | 8 buffer barriers 256B transfer->transfer in one call, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 76 ns |
| vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->general, sync1 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 400 ns | 0.0 ns | 35 ns |
| vkCmdPipelineBarrier2 | 1 buffer barriers 256B transfer->transfer in one call, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 23 ns |
| vkCmdPipelineBarrier | image 1024 d32 depth-attachment<->shader-read, sync1 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 38 ns |
| vkCmdPipelineBarrier2 | image 1024 rgba8 undefined->color-attachment (discard), sync2 |  | 524 ns (N=4096) | 524 ns..524 ns | 960 ns | 524 ns | 139 ns |
| vkCmdSetEvent/vkCmdWaitEvents | set, transfer->transfer, sync1 |  | 144 ns (N=4096) | 144 ns..147 ns | 120 ns | 144 ns | 12 ns |
| vkCmdPipelineBarrier2 | 1 image barriers 1024 rgba8 color-attachment<->shader-read in one call, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 36 ns |
| vkCmdSetEvent/vkCmdWaitEvents | reset, transfer->transfer, sync1 |  | 144 ns (N=4096) | 144 ns..146 ns | 140 ns | 144 ns | 9.6 ns |
| vkCmdPipelineBarrier | memory color-attachment->fragment, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 28 ns |
| vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->general, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 400 ns | 0.0 ns | 29 ns |
| vkCmdPipelineBarrier2 | 2 image barriers 1024 rgba8 color-attachment<->shader-read in one call, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 59 ns |
| vkCmdPipelineBarrier | buffer 256B transfer->transfer, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 28 ns |
| vkCmdPipelineBarrier2 | 4 image barriers 1024 rgba8 color-attachment<->shader-read in one call, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 105 ns |
| vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait+reset, transfer->transfer, sync2 |  | 1011 ns (N=4096) | 988 ns..1035 ns | 1560 ns | 1016 ns | 55 ns |
| vkCmdPipelineBarrier | buffer 64MiB transfer->transfer, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 28 ns |
| vkCmdPipelineBarrier2 | 4 buffer barriers 256B transfer->transfer in one call, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 43 ns |
| vkCmdPipelineBarrier | memory all->all, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | -0.0 ns | 40 ns |
| vkCmdPipelineBarrier2 | image 1024 d32 depth-attachment<->shader-read, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 33 ns |
| vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->transfer-src, sync2 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 480 ns | 0.0 ns | 29 ns |
| vkCmdPipelineBarrier2 | buffer 64MiB transfer->transfer, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 23 ns |
| vkCmdPipelineBarrier | execution only all->all, sync1 |  | 0.0 ns (N=4096) | 0.0 ns..0.0 ns | 80 ns | 0.0 ns | 27 ns |
| vkCmdPipelineBarrier | memory compute->compute (same stage), sync1 |  | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 27 ns |
| vkCmdPipelineBarrier2 | 16 buffer barriers 256B transfer->transfer in one call, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 139 ns |
| vkCmdPipelineBarrier2 | execution only all->all, sync2 |  | 0.0 ns (N=4096) | 0.0 ns..0.0 ns | 120 ns | 0.0 ns | 24 ns |
| vkCmdPipelineBarrier2 | memory compute->indirect+vertex-input, sync2 |  | 0.0 ns (N=4096) | 0.0 ns..0.0 ns | 0.0 ns | 0.0 ns | 24 ns |
| vkCmdPipelineBarrier2 | memory color-attachment->fragment, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 24 ns |
| vkCmdPipelineBarrier2 | 2 buffer barriers 256B transfer->transfer in one call, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 29 ns |
| vkCmdPipelineBarrier | buffer 64MiB transfer->compute, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 29 ns |
| vkCmdPipelineBarrier2 | memory transfer->transfer (same stage), sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 24 ns |
| vkCmdPipelineBarrier | memory transfer->fragment, sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 28 ns |
| vkCmdSetEvent/vkCmdWaitEvents | set+wait+reset, transfer->transfer, sync1 |  | 1014 ns (N=4096) | 995 ns..1035 ns | 1600 ns | 1021 ns | 86 ns |
| vkCmdPipelineBarrier2 | buffer 256B transfer->transfer, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 23 ns |
| vkCmdPipelineBarrier2 | memory compute->compute (same stage), sync2 |  | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 23 ns |
| vkCmdSetEvent/vkCmdWaitEvents | set+wait, transfer->transfer, sync1 |  | 1044 ns (N=4096) | 1019 ns..1075 ns | 880 ns | 1039 ns | 77 ns |
| vkCmdPipelineBarrier | memory transfer->transfer (same stage), sync1 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 720 ns | 0.0 ns | 28 ns |
| vkCmdPipelineBarrier2 | buffer 64MiB transfer->compute, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 760 ns | 0.0 ns | 24 ns |
| vkCmdPipelineBarrier | image 1024 rgba8 color-attachment<->shader-read, sync1 |  | 0.1 ns (N=4096) | 0.1 ns..0.1 ns | 440 ns | 0.0 ns | 44 ns |
| vkCmdSetEvent2/vkCmdWaitEvents2 | set, transfer->transfer, sync2 |  | 144 ns (N=4096) | 144 ns..149 ns | 140 ns | 144 ns | 11 ns |
| vkCmdPipelineBarrier2 | memory all->all, sync2 |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 36 ns |
| vkCmdPipelineBarrier | memory compute->indirect+vertex-input, sync1 |  | 0.0 ns (N=4096) | 0.0 ns..0.0 ns | 0.0 ns | 0.0 ns | 27 ns |

## Copies

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdCopyBufferToImage | buffer->image rgba8 1024x1024 (4MiB), src host-visible |  | 258.9 us (N=1024) | 257.4 us..261.4 us | 258.1 us | 258.8 us | 761 ns |
| vkCmdCopyBuffer | buffer->buffer 16KiB, src host-visible |  | 144 ns (N=4096) | 144 ns..145 ns | 440 ns | 144 ns | 154 ns |
| vkCmdCopyBuffer | buffer->buffer 4MiB, src host-visible |  | 171.3 us (N=1024) | 169.5 us..188.4 us | 163.7 us | 171.8 us | 158 ns |
| vkCmdCopyBuffer | buffer->buffer 64B, src device-local |  | 44 ns (N=4096) | 44 ns..44 ns | 140 ns | 44 ns | 155 ns |
| vkCmdCopyBuffer | buffer->buffer 64B, src host-visible |  | 44 ns (N=4096) | 44 ns..44 ns | 120 ns | 44 ns | 155 ns |
| vkCmdCopyBuffer | buffer->buffer 4MiB, src device-local |  | 172.3 us (N=1024) | 170.7 us..183.0 us | 166.6 us | 172.6 us | 158 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 256x256 (256KiB), src host-visible |  | 16.0 us (N=4096) | 15.8 us..16.2 us | 18.0 us | 16.0 us | 756 ns |
| vkCmdCopyBuffer | buffer->buffer 256KiB, src host-visible |  | 11.3 us (N=4096) | 11.2 us..11.5 us | 8460 ns | 11.3 us | 157 ns |
| vkCmdCopyBuffer | buffer->buffer 16KiB, src device-local |  | 144 ns (N=4096) | 144 ns..144 ns | 440 ns | 144 ns | 157 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 4096x4096 (64MiB), src device-local |  | 4.09 ms (N=64) | 4.05 ms..4.29 ms | 4.06 ms | 4.08 ms | 1217 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 16x16 (1KiB), src device-local |  | 147 ns (N=4096) | 139 ns..327 ns | 1000 ns | 149 ns | 757 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 16x16 (1KiB), src host-visible |  | 142 ns (N=4096) | 139 ns..324 ns | 1000 ns | 143 ns | 754 ns |
| vkCmdCopyBuffer | buffer->buffer 256KiB, src device-local |  | 11.4 us (N=4096) | 11.2 us..11.8 us | 8380 ns | 11.4 us | 157 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 1024x1024 (4MiB), src device-local |  | 258.7 us (N=1024) | 256.1 us..262.7 us | 258.0 us | 259.0 us | 766 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 4096x4096 (64MiB), src host-visible |  | 4.16 ms (N=16) | 4.10 ms..4.54 ms | 4.15 ms | 4.17 ms | 2641 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 64x64 (16KiB), src device-local |  | 424 ns (N=4096) | 244 ns..438 ns | 1360 ns | 483 ns | 760 ns |
| vkCmdCopyBuffer | buffer->buffer 64MiB, src host-visible |  | 2.72 ms (N=64) | 2.70 ms..3.08 ms | 2.75 ms | 2.72 ms | 184 ns |
| vkCmdCopyBuffer | buffer->buffer 1KiB, src host-visible |  | 44 ns (N=4096) | 44 ns..44 ns | 160 ns | 44 ns | 156 ns |
| vkCmdCopyBuffer | buffer->buffer 1KiB, src device-local |  | 44 ns (N=4096) | 44 ns..44 ns | 160 ns | 44 ns | 155 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 4x4 (64B), src host-visible |  | 237 ns (N=4096) | 139 ns..322 ns | 960 ns | 270 ns | 758 ns |
| vkCmdCopyBuffer | buffer->buffer 64MiB, src device-local |  | 2.79 ms (N=64) | 2.74 ms..3.15 ms | 2.79 ms | 2.80 ms | 184 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 256x256 (256KiB), src device-local |  | 16.0 us (N=4096) | 15.9 us..16.5 us | 17.9 us | 16.0 us | 766 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 64x64 (16KiB), src host-visible |  | 424 ns (N=4096) | 244 ns..436 ns | 1320 ns | 484 ns | 760 ns |
| vkCmdCopyBufferToImage | buffer->image rgba8 4x4 (64B), src device-local |  | 255 ns (N=4096) | 139 ns..321 ns | 960 ns | 294 ns | 760 ns |

## Clears and blits

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdClearColorImage | color rgba16f 1024x1024 |  | 162.5 us (N=1024) | 160.6 us..187.1 us | 159.0 us | 162.9 us | 822 ns |
| vkCmdClearColorImage | color rgba8 256x256 |  | 4021 ns (N=4096) | 3833 ns..4047 ns | 4400 ns | 4080 ns | 811 ns |
| vkCmdBlitImage | rgba8 1024->512 (scaled), nearest |  | 102.8 us (N=1024) | 101.5 us..106.1 us | 100.4 us | 103.2 us | 821 ns |
| vkCmdBlitImage | rgba32f 1024->512 (scaled), linear |  | 436.9 us (N=256) | 430.7 us..482.1 us | 428.1 us | 439.6 us | 924 ns |
| vkCmdBlitImage | rgba8 1024->512 (scaled), linear |  | 102.4 us (N=1024) | 101.0 us..106.0 us | 100.6 us | 102.7 us | 819 ns |
| vkCmdClearColorImage | color rgba8 4096x4096 |  | 1.28 ms (N=64) | 1.27 ms..1.35 ms | 1.27 ms | 1.29 ms | 1234 ns |
| vkCmdBlitImage | rgba8->rgba16f 1024->1024 (format conversion), linear |  | 251.3 us (N=1024) | 249.5 us..273.9 us | 244.9 us | 251.4 us | 817 ns |
| vkCmdClearColorImage | color rgba8 1024x1024 |  | 80.6 us (N=1024) | 79.6 us..82.0 us | 76.2 us | 80.7 us | 824 ns |
| vkCmdClearAttachments | depth d32, full 1024x1024, in pass |  | 39.7 us (N=4096) | 39.3 us..40.6 us | 72.7 us | 39.8 us | 342 ns |
| vkCmdClearDepthStencilImage | depth d32 1024x1024 |  | 462 ns (N=4096) | 462 ns..650 ns | 280 ns | 462 ns | 263 ns |
| vkCmdClearAttachments | color rgba8, full 1024x1024, in pass |  | 78.4 us (N=1024) | 77.8 us..80.7 us | 69.3 us | 78.4 us | 548 ns |
| vkCmdClearColorImage | color rgba32f 1024x1024 |  | 327.7 us (N=256) | 321.2 us..375.1 us | 314.2 us | 328.9 us | 913 ns |
| vkCmdBlitImage | rgba32f 1024->1024 (unscaled), linear |  | 697.1 us (N=256) | 688.7 us..738.7 us | 686.0 us | 687.4 us | 932 ns |
| vkCmdBlitImage | rgba16f 1024->1024 (unscaled), linear |  | 348.9 us (N=256) | 346.1 us..359.2 us | 341.0 us | 349.0 us | 910 ns |
| vkCmdBlitImage | rgba16f 1024->512 (scaled), linear |  | 215.4 us (N=1024) | 209.9 us..233.0 us | 203.2 us | 216.8 us | 844 ns |
| vkCmdClearAttachments | color rgba8, 64x64 rect, in pass |  | 356 ns (N=4096) | 232 ns..422 ns | 1040 ns | 397 ns | 382 ns |
| vkCmdBlitImage | rgba8 1024->1024 (unscaled), linear |  | 182.6 us (N=1024) | 180.9 us..190.5 us | 174.2 us | 182.7 us | 840 ns |

## Binds and dynamic state (alone, and with a 3-vertex draw in one pixel)

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdBindDescriptorSets | 3 set(s), alternate two groups | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 13 ns |
| vkCmdBindDescriptorSets | compute, 1 set, alternate, +dispatch(1) | trivial | 15 ns (N=4096) | 15 ns..15 ns | 120 ns | 15 ns | 22 ns |
| vkCmdBindDescriptorSets | 4 set(s), alternate two groups, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 24 ns |
| vkCmdSetDepthCompareOp | alternate values, +draw(3, 1px) | trivial dynamic | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 22 ns |
| vkCmdSetColorWriteMaskEXT | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 3.3 ns |
| vkCmdBindDescriptorSets | 2 set(s), alternate two groups, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 19 ns |
| vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 6.2 ns |
| vkCmdPushConstants | 16 B | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 4.4 ns |
| vkCmdSetDepthBias | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 18 ns |
| vkCmdBindDescriptorSets | 3 set(s), alternate two groups, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 22 ns |
| vkCmdBindVertexBuffers | 1 binding, alternate buffers, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 14 ns |
| vkCmdSetDepthTestEnable | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.1 ns |
| vkCmdSetDepthWriteEnable | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.0 ns |
| vkCmdPushConstants | 4 B | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 4.4 ns |
| vkCmdSetScissor | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 4.1 ns |
| vkCmdSetColorBlendEnableEXT | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.7 ns |
| vkCmdBindVertexBuffers | 1 binding, alternate buffers | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 7.0 ns |
| vkCmdBindDescriptorSets | 4 set(s), alternate two groups | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 15 ns |
| vkCmdBindPipeline | graphics, switch state depth off<->on, +draw(3, 1px) | trivial | 94 ns (N=4096) | 94 ns..95 ns | 480 ns | 94 ns | 160 ns |
| vkCmdSetFrontFace | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.1 ns |
| vkCmdSetDepthCompareOp | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.0 ns |
| vkCmdPushConstants | 64 B | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 5.4 ns |
| vkCmdPushConstants | 128 B | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 5.5 ns |
| vkCmdBindPipeline | compute, switch trivial<->medium, +dispatch(1) | trivial|medium | 39 ns (N=4096) | 39 ns..39 ns | 120 ns | 39 ns | 26 ns |
| vkCmdSetDepthTestEnable | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 22 ns |
| vkCmdBindPipeline | graphics, switch state blend off<->on | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 41 ns |
| vkCmdBindDescriptorSets | 1 set(s), alternate two groups | trivial | -0.0 ns (N=4096) | -0.0 ns..-0.0 ns | -40 ns | - | 7.1 ns |
| vkCmdBindPipeline | graphics, switch state depth off<->on | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 41 ns |
| vkCmdSetBlendConstants | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 3.9 ns |
| vkCmdBindPipeline | graphics, same pipeline again, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 36 ns |
| vkCmdBindPipeline | compute, same pipeline again, +dispatch(1) | trivial | 14 ns (N=4096) | 14 ns..14 ns | 120 ns | 14 ns | 17 ns |
| vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 14 ns |
| vkCmdPushConstants | 128 B, +draw(3, 1px) | trivial | 20 ns (N=4096) | 20 ns..20 ns | 480 ns | 20 ns | 23 ns |
| vkCmdSetViewport | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 6.3 ns |
| vkCmdBindPipeline | graphics, same pipeline again | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 18 ns |
| vkCmdSetCullMode | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.0 ns |
| vkCmdDispatch | 1 group, alone (the +dispatch baseline) | trivial | 14 ns (N=4096) | 14 ns..14 ns | 120 ns | 14 ns | 12 ns |
| vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 5.9 ns |
| vkCmdBindIndexBuffer | uint32, alternate offsets, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 8.7 ns |
| vkCmdSetStencilReference | alternate values, +draw(3, 1px) | trivial dynamic | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 7.6 ns |
| vkCmdBindPipeline | compute, switch trivial<->medium | trivial|medium | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 5.5 ns |
| vkCmdSetColorBlendEnableEXT | alternate values, +draw(3, 1px) | trivial dynamic | 89 ns (N=4096) | 89 ns..90 ns | 480 ns | 89 ns | 70 ns |
| vkCmdSetColorWriteMaskEXT | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..89 ns | 480 ns | 88 ns | 89 ns |
| vkCmdBindPipeline | graphics, switch state blend off<->on, +draw(3, 1px) | trivial | 130 ns (N=4096) | 130 ns..134 ns | 480 ns | 130 ns | 172 ns |
| vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 21 ns |
| vkCmdSetDepthWriteEnable | alternate values, +draw(3, 1px) | trivial dynamic | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 21 ns |
| vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 11 ns |
| vkCmdBindIndexBuffer | uint32, alternate offsets | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.7 ns |
| vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate | trivial | -0.0 ns (N=4096) | -0.0 ns..-0.0 ns | -40 ns | - | 4.5 ns |
| vkCmdPushConstants | 64 B, +draw(3, 1px) | trivial | 20 ns (N=4096) | 20 ns..20 ns | 480 ns | 20 ns | 23 ns |
| vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) | trivial dynamic | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 6.2 ns |
| vkCmdBindDescriptorSets | 1 set(s), alternate two groups, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 16 ns |
| vkCmdSetBlendConstants | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 16 ns |
| vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets, +draw(3, 1px) | trivial | 16 ns (N=4096) | 16 ns..16 ns | 480 ns | 16 ns | 15 ns |
| vkCmdSetDepthBias | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 3.1 ns |
| vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets, +draw(3, 1px) | trivial | 23 ns (N=4096) | 23 ns..23 ns | 480 ns | 23 ns | 19 ns |
| vkCmdSetStencilReference | alternate values | trivial dynamic | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.2 ns |
| vkCmdPushConstants | 16 B, +draw(3, 1px) | trivial | 20 ns (N=4096) | 20 ns..20 ns | 480 ns | 20 ns | 23 ns |
| vkCmdSetScissor | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 20 ns |
| vkCmdBindDescriptorSets | compute, 1 set, alternate | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 7.0 ns |
| vkCmdSetViewport | alternate values, +draw(3, 1px) | trivial dynamic | 90 ns (N=4096) | 90 ns..90 ns | 480 ns | 90 ns | 36 ns |
| vkCmdBindPipeline | compute, same pipeline again | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 2.8 ns |
| vkCmdBindPipeline | graphics, switch shaders trivial<->medium, +draw(3, 1px) | trivial|medium | 129 ns (N=4096) | 129 ns..129 ns | 480 ns | 129 ns | 156 ns |
| vkCmdBindPipeline | graphics, switch shaders trivial<->medium | trivial|medium | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 41 ns |
| vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 7.7 ns |
| vkCmdSetCullMode | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 21 ns |
| vkCmdSetFrontFace | alternate values, +draw(3, 1px) | trivial dynamic | 88 ns (N=4096) | 88 ns..88 ns | 480 ns | 88 ns | 21 ns |
| vkCmdBindDescriptorSets | 2 set(s), alternate two groups | trivial | -0.0 ns (N=4096) | -0.0 ns..0.0 ns | -40 ns | - | 9.5 ns |

## Rendering begin and end

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, dontcare/store, render pass object |  | 130 ns (N=4096) | 130 ns..311 ns | 0.0 ns | 130 ns | 278 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, clear/dontcare |  | 314.7 us (N=256) | 312.5 us..325.4 us | 301.8 us | 314.9 us | 2328 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, clear/dontcare |  | 237.8 us (N=1024) | 236.0 us..245.3 us | 227.1 us | 237.0 us | 1838 ns |
| vkCmdBeginRendering+End | only depth d32 1024, load/store |  | 50 ns (N=4096) | 50 ns..51 ns | -40 ns | 50 ns | 73 ns |
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, clear/dontcare, render pass object |  | 314.8 us (N=256) | 312.5 us..336.9 us | 304.2 us | 315.1 us | 2546 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, dontcare/store, render pass object |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 111 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, load/store |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 76 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, dontcare/dontcare |  | 70 ns (N=4096) | 70 ns..71 ns | -40 ns | 70 ns | 115 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, clear/dontcare |  | 78.6 us (N=1024) | 78.1 us..82.0 us | 68.5 us | 78.7 us | 698 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, load/store, render pass object |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 111 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, load/dontcare |  | 130 ns (N=4096) | 130 ns..131 ns | 0.0 ns | 130 ns | 166 ns |
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, clear/store, render pass object |  | 316.2 us (N=256) | 313.9 us..332.6 us | 302.8 us | 316.4 us | 2577 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, load/store |  | 130 ns (N=4096) | 130 ns..131 ns | 0.0 ns | 130 ns | 166 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, dontcare/store |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 75 ns |
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, load/dontcare, render pass object |  | 130 ns (N=4096) | 130 ns..314 ns | 0.0 ns | 130 ns | 275 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, load/store |  | 100 ns (N=4096) | 100 ns..101 ns | -40 ns | 100 ns | 134 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, clear/store |  | 315.6 us (N=256) | 312.9 us..327.3 us | 300.5 us | 316.6 us | 2317 ns |
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, load/store, render pass object |  | 130 ns (N=4096) | 130 ns..300 ns | -20 ns | 130 ns | 272 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, load/dontcare, render pass object |  | 40 ns (N=4096) | 40 ns..41 ns | -40 ns | 40 ns | 110 ns |
| vkCmdBeginRenderPass+End | 4 color rgba8 1024, dontcare/dontcare, render pass object |  | 130 ns (N=4096) | 130 ns..316 ns | -40 ns | 130 ns | 272 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, dontcare/store |  | 100 ns (N=4096) | 100 ns..101 ns | -40 ns | 100 ns | 135 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, load/store |  | 70 ns (N=4096) | 70 ns..71 ns | -40 ns | 70 ns | 114 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, load/dontcare |  | 70 ns (N=4096) | 70 ns..70 ns | -40 ns | 70 ns | 114 ns |
| vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, load/store |  | 77 ns (N=4096) | 77 ns..77 ns | -40 ns | 77 ns | 106 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, load/dontcare |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 76 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, clear/store |  | 236.1 us (N=1024) | 234.8 us..262.9 us | 223.7 us | 235.8 us | 1843 ns |
| vkCmdBeginRendering+End | only depth d32 1024, clear/store |  | 886 ns (N=4096) | 871 ns..1064 ns | 1240 ns | 889 ns | 335 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, clear/store |  | 80.0 us (N=1024) | 79.4 us..83.9 us | 69.2 us | 80.3 us | 715 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, dontcare/store |  | 130 ns (N=4096) | 130 ns..137 ns | 0.0 ns | 130 ns | 169 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, load/dontcare |  | 100 ns (N=4096) | 100 ns..101 ns | -40 ns | 100 ns | 136 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, clear/dontcare, render pass object |  | 80.1 us (N=1024) | 79.1 us..81.8 us | 68.3 us | 80.1 us | 811 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, clear/dontcare |  | 154.8 us (N=1024) | 153.9 us..159.1 us | 146.0 us | 155.0 us | 1374 ns |
| vkCmdBeginRendering+End | 1 color rgba8 + depth, clear/store, +draw(3, half the target) | trivial | 123.5 us (N=1024) | 122.6 us..131.0 us | 117.4 us | 123.6 us | 1206 ns |
| vkCmdBeginRendering+End | 4 color rgba8 1024, dontcare/dontcare |  | 130 ns (N=4096) | 130 ns..131 ns | 0.0 ns | 130 ns | 167 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, dontcare/store |  | 70 ns (N=4096) | 70 ns..71 ns | -40 ns | 70 ns | 115 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, dontcare/dontcare, render pass object |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 111 ns |
| vkCmdBeginRendering+End | 3 color rgba8 1024, dontcare/dontcare |  | 100 ns (N=4096) | 100 ns..101 ns | -40 ns | 100 ns | 137 ns |
| vkCmdBeginRendering+End | 2 color rgba8 1024, clear/store |  | 156.0 us (N=1024) | 154.7 us..160.0 us | 146.4 us | 156.1 us | 1329 ns |
| vkCmdBeginRendering+End | 1 color rgba8 1024, dontcare/dontcare |  | 40 ns (N=4096) | 40 ns..40 ns | -40 ns | 40 ns | 76 ns |
| vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, clear/store |  | 79.6 us (N=1024) | 79.2 us..80.6 us | 71.9 us | 79.8 us | 932 ns |
| vkCmdBeginRendering+End | 1 color rgba8 + depth, dontcare/store, +draw(3, half the target) | trivial | 36.6 us (N=4096) | 36.2 us..38.1 us | 39.6 us | 36.5 us | 229 ns |
| vkCmdBeginRenderPass+End | 1 color rgba8 1024, clear/store, render pass object |  | 78.6 us (N=1024) | 78.2 us..80.8 us | 68.9 us | 78.7 us | 805 ns |
| vkCmdBeginRendering+End | 1 color rgba8 + depth, load/store, +draw(3, half the target) | trivial | 37.3 us (N=4096) | 36.5 us..38.7 us | 40.1 us | 37.0 us | 235 ns |

## Other draws and dispatches

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| vkCmdDrawIndirect | drawCount 16, 3 vertices each, 1px | trivial, blend off, depth off | 399 ns (N=4096) | 398 ns..401 ns | 840 ns | 398 ns | 10 ns |
| vkCmdDrawIndirect | drawCount 16, 3 vertices each, half the target | trivial, blend off, depth off | 612.9 us (N=256) | 606.4 us..635.3 us | 601.3 us | 613.7 us | 67 ns |
| vkCmdDrawIndirect | drawCount 64, 3 vertices each, half the target | trivial, blend off, depth off | 2.42 ms (N=64) | 2.36 ms..2.46 ms | 2.38 ms | 2.42 ms | 245 ns |
| vkCmdDrawIndexed | 3 vertices, 1px | trivial, blend off, depth off | 4.9 ns (N=4096) | 4.9 ns..4.9 ns | 480 ns | 4.8 ns | 6.3 ns |
| vkCmdDrawIndexedIndirect | drawCount 16, 3 vertices each, 1px | trivial, blend off, depth off | 424 ns (N=4096) | 424 ns..425 ns | 880 ns | 424 ns | 9.6 ns |
| vkCmdDrawIndexedIndirect | drawCount 4, 3 vertices each, 1px | trivial, blend off, depth off | 110 ns (N=4096) | 110 ns..110 ns | 560 ns | 110 ns | 9.6 ns |
| vkCmdDrawIndirect | drawCount 4, 3 vertices each, 1px | trivial, blend off, depth off | 106 ns (N=4096) | 106 ns..106 ns | 560 ns | 106 ns | 10 ns |
| vkCmdDrawIndexedIndirect | drawCount 16, 3 vertices each, half the target | trivial, blend off, depth off | 578.1 us (N=256) | 575.8 us..639.8 us | 577.6 us | 578.4 us | 69 ns |
| vkCmdDispatchIndirect | 64 groups of 64 | trivial | 149 ns (N=4096) | 149 ns..149 ns | 320 ns | 149 ns | 11 ns |
| vkCmdDrawIndirect | drawCount 1, 3 vertices each, 1px | trivial, blend off, depth off | 41 ns (N=4096) | 41 ns..41 ns | 480 ns | 41 ns | 9.4 ns |
| vkCmdDrawIndexedIndirect | drawCount 64, 3 vertices each, half the target | trivial, blend off, depth off | 2.45 ms (N=64) | 2.42 ms..2.70 ms | 2.39 ms | 2.46 ms | 243 ns |
| vkCmdDrawIndexed | 98304 vertices, half the target | trivial, blend off, depth off | 191.9 us (N=1024) | 190.0 us..195.9 us | 187.0 us | 189.3 us | 20 ns |
| vkCmdDrawIndirect | drawCount 1, 3 vertices each, half the target | trivial, blend off, depth off | 38.0 us (N=4096) | 37.1 us..39.1 us | 41.2 us | 38.0 us | 13 ns |
| vkCmdDrawIndexedIndirect | drawCount 1, 3 vertices each, half the target | trivial, blend off, depth off | 39.5 us (N=4096) | 38.9 us..40.7 us | 41.1 us | 39.2 us | 13 ns |
| vkCmdDrawIndexedIndirect | drawCount 64, 3 vertices each, 1px | trivial, blend off, depth off | 1680 ns (N=4096) | 1680 ns..1681 ns | 2120 ns | 1680 ns | 10 ns |
| vkCmdDrawIndexedIndirect | drawCount 4, 3 vertices each, half the target | trivial, blend off, depth off | 148.8 us (N=1024) | 146.2 us..156.3 us | 145.2 us | 148.1 us | 25 ns |
| vkCmdDrawIndirect | drawCount 64, 3 vertices each, 1px | trivial, blend off, depth off | 1568 ns (N=4096) | 1568 ns..1569 ns | 2000 ns | 1568 ns | 11 ns |
| vkCmdDrawIndexedIndirect | drawCount 1, 3 vertices each, 1px | trivial, blend off, depth off | 28 ns (N=4096) | 28 ns..28 ns | 480 ns | 28 ns | 8.9 ns |
| vkCmdDrawIndirect | drawCount 4, 3 vertices each, half the target | trivial, blend off, depth off | 148.6 us (N=1024) | 145.9 us..164.5 us | 148.9 us | 148.9 us | 25 ns |

## Compound: a draw with the pipeline it runs (GPU ns per draw, at the largest N)

| pipeline | 3 vertices, 1px (vertex-bound) | 3 vertices, half the 1024x1024 target | 3072 vertices, 1px (vertex-bound) | 3072 vertices, half the 1024x1024 target | 98304 vertices, 1px (vertex-bound) | 98304 vertices, half the 1024x1024 target | 1048575 vertices, 1px (vertex-bound) | 1048575 vertices, half the 1024x1024 target |
|---|---|---|---|---|---|---|---|---|
| trivial, blend off, depth off | 16 ns | 29.9 us | 1386 ns | 57.0 us | 44.4 us | 178.4 us | 473.2 us | 509.0 us |
| trivial, blend off, depth on | 16 ns | 31.0 us | 1386 ns | 75.2 us | 44.3 us | 245.0 us | 473.1 us | 623.2 us |
| trivial, blend on, depth off | 16 ns | 59.4 us | 1386 ns | 66.8 us | 44.4 us | 205.8 us | 473.1 us | 691.3 us |
| trivial, blend on, depth on | 16 ns | 59.4 us | 1386 ns | 74.7 us | 44.4 us | 211.1 us | 473.1 us | 694.0 us |
| medium, blend off, depth off | 16 ns | 119.7 us | 1386 ns | 250.7 us | 44.3 us | 459.5 us | 473.1 us | 666.3 us |
| medium, blend off, depth on | 16 ns | 119.4 us | 1386 ns | 248.7 us | 44.4 us | 544.6 us | 473.1 us | 774.0 us |
| medium, blend on, depth off | 16 ns | 119.2 us | 1386 ns | 217.1 us | 44.4 us | 361.1 us | 473.1 us | 611.5 us |
| medium, blend on, depth on | 16 ns | 119.1 us | 1386 ns | 224.4 us | 44.3 us | 455.3 us | 473.2 us | 693.7 us |
| heavy, blend off, depth off | 16 ns | 2.86 ms | 1387 ns | 3.21 ms | 44.4 us | 4.85 ms | 473.1 us | 9.36 ms |
| heavy, blend off, depth on | 16 ns | 2.86 ms | 1386 ns | 3.03 ms | 44.4 us | 4.86 ms | 473.1 us | 9.36 ms |
| heavy, blend on, depth off | 16 ns | 2.86 ms | 1386 ns | 3.21 ms | 44.4 us | 4.85 ms | 473.1 us | 9.36 ms |
| heavy, blend on, depth on | 16 ns | 2.85 ms | 1387 ns | 3.03 ms | 44.4 us | 4.86 ms | 473.0 us | 9.36 ms |
| **median** | 16 ns | 119.3 us | 1386 ns | 236.6 us | 44.4 us | 457.4 us | 473.1 us | 693.9 us |

Median over every draw case: 149.1 us.

## Compound: a dispatch with its pipeline (GPU ns per dispatch)

| pipeline | 1 groups of 64 | 64 groups of 64 | 1024 groups of 64 | 16384 groups of 64 |
|---|---|---|---|---|
| trivial | 14 ns | 149 ns | 5586 ns | 81.1 us |
| medium | 14 ns | 520 ns | 8318 ns | 133.1 us |
| heavy | 337 ns | 21.6 us | 344.9 us | 5.52 ms |
| **median** | 14 ns | 520 ns | 8318 ns | 133.1 us |

Median over every dispatch case: 6952 ns.

## Pairs, merges and reorders

| command | variant | pipeline | GPU/cmd (N max) | p5..p95 | GPU at N=1 | slope | CPU record |
|---|---|---|---|---|---|---|---|
| pair copy+copy | copy 64B; copy 64B (one call, two regions) |  | 111 ns (N=4096) | 111 ns..299 ns | 140 ns | 111 ns | 320 ns |
| pair barrier+copy | copy 256KiB; barrier transfer->transfer |  | 11.3 us (N=4096) | 11.1 us..11.8 us | 10.8 us | 11.3 us | 192 ns |
| pair clear+draw | pass(load) + draw | trivial | 38.7 us (N=4096) | 38.3 us..40.1 us | 40.0 us | 38.7 us | 229 ns |
| pair barrier+copy | copy 4KiB; barrier transfer->transfer |  | 1061 ns (N=4096) | 1030 ns..1106 ns | 1080 ns | 1058 ns | 186 ns |
| pair barrier+barrier | copy 256KiB; one barrier with both (merged) |  | 11.7 us (N=4096) | 11.2 us..12.3 us | 11.0 us | 11.7 us | 214 ns |
| pair copy+copy | copy 4MiB; copy 4MiB (two calls, disjoint) |  | 344.3 us (N=256) | 342.2 us..347.5 us | 334.7 us | 344.5 us | 317 ns |
| reorder copies | copy A 4KiB; barrier; copy B 4KiB; barrier |  | 2128 ns (N=4096) | 2112 ns..2160 ns | 2120 ns | 2129 ns | 388 ns |
| pair dispatch+barrier | dispatch 1 groups of 64; barrier compute->compute | medium | 491 ns (N=4096) | 487 ns..509 ns | 560 ns | 491 ns | 43 ns |
| pair clear+draw | pass(load op clear), no draw | trivial | 78.3 us (N=1024) | 77.5 us..82.4 us | 68.6 us | 78.3 us | 717 ns |
| pair copy+copy | copy 256KiB; copy 256KiB (one call, two regions) |  | 22.7 us (N=4096) | 22.5 us..23.6 us | 18.8 us | 22.6 us | 292 ns |
| pair copy+copy | copy 4KiB; copy 4KiB (two calls, disjoint) |  | 97 ns (N=4096) | 97 ns..281 ns | 300 ns | 97 ns | 324 ns |
| reorder copies | copy A 4MiB; copy B 4MiB; barrier |  | 340.5 us (N=256) | 337.3 us..392.2 us | 335.4 us | 341.6 us | 369 ns |
| reorder copies | copy A 256KiB; copy B 256KiB; barrier |  | 22.8 us (N=4096) | 22.5 us..23.9 us | 21.4 us | 22.8 us | 378 ns |
| pair copy+copy | copy 256KiB; copy 256KiB (two calls, disjoint) |  | 22.5 us (N=4096) | 22.3 us..23.2 us | 19.0 us | 22.5 us | 329 ns |
| pair dispatch+barrier | dispatch 16 groups of 64; barrier compute->compute | medium | 574 ns (N=4096) | 557 ns..602 ns | 600 ns | 573 ns | 44 ns |
| pair barrier+barrier | copy 64B; barrier t->t; barrier color->fragment (two calls) |  | 872 ns (N=4096) | 866 ns..893 ns | 1040 ns | 873 ns | 202 ns |
| pair barrier+barrier | copy 64B; one barrier with both (merged) |  | 877 ns (N=4096) | 866 ns..895 ns | 1040 ns | 879 ns | 213 ns |
| reorder copies | copy A 4KiB; copy B 4KiB; barrier |  | 1145 ns (N=4096) | 1131 ns..1270 ns | 1140 ns | 1149 ns | 363 ns |
| reorder copies | copy A 4MiB; barrier; copy B 4MiB; barrier |  | 341.5 us (N=256) | 337.6 us..353.4 us | 332.6 us | 340.1 us | 397 ns |
| pair barrier+barrier | copy 256KiB; barrier t->t; barrier color->fragment (two calls) |  | 11.3 us (N=4096) | 11.1 us..11.8 us | 10.8 us | 11.2 us | 198 ns |
| pair clear+draw | pass(dontcare) + draw | trivial | 38.4 us (N=4096) | 38.0 us..39.6 us | 40.1 us | 38.4 us | 229 ns |
| pair barrier+barrier | copy 4KiB; one barrier with both (merged) |  | 1139 ns (N=4096) | 1119 ns..1167 ns | 1160 ns | 1139 ns | 213 ns |
| pair clear+draw | pass(load op clear) + draw | trivial | 122.0 us (N=1024) | 120.1 us..130.5 us | 113.8 us | 121.8 us | 934 ns |
| reorder copies | copy A 64B; copy B 64B; barrier |  | 818 ns (N=4096) | 796 ns..938 ns | 980 ns | 817 ns | 365 ns |
| pair clear+draw | clear-image + barriers + pass(load) + draw | trivial | 121.1 us (N=1024) | 119.4 us..135.1 us | 114.3 us | 120.4 us | 1169 ns |
| pair copy+copy | copy 4MiB; copy 4MiB (one call, two regions) |  | 346.0 us (N=256) | 340.9 us..357.9 us | 336.3 us | 344.5 us | 303 ns |
| pair dispatch+barrier | dispatch 64 groups of 64; barrier compute->compute | medium | 1160 ns (N=4096) | 1156 ns..1170 ns | 1200 ns | 1160 ns | 44 ns |
| pair clear+draw | pass(load) + vkCmdClearAttachments + draw | trivial | 121.3 us (N=1024) | 120.6 us..124.7 us | 114.9 us | 121.3 us | 936 ns |
| pair barrier+barrier | copy 4MiB; barrier t->t; barrier color->fragment (two calls) |  | 173.0 us (N=1024) | 171.4 us..178.5 us | 166.4 us | 173.2 us | 190 ns |
| pair copy+copy | copy 64B; copy 64B (two calls, disjoint) |  | 111 ns (N=4096) | 111 ns..284 ns | 120 ns | 111 ns | 328 ns |
| pair dispatch+barrier | dispatch 1024 groups of 64; barrier compute->compute | medium | 11.0 us (N=4096) | 11.0 us..11.1 us | 11.0 us | 11.0 us | 44 ns |
| pair barrier+barrier | idle: barrier t->t; barrier color->fragment (two calls) |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 47 ns |
| pair barrier+copy | copy 64B; barrier transfer->transfer |  | 792 ns (N=4096) | 779 ns..816 ns | 960 ns | 787 ns | 188 ns |
| reorder copies | copy A 256KiB; barrier; copy B 256KiB; barrier |  | 22.7 us (N=4096) | 22.4 us..25.5 us | 21.5 us | 22.7 us | 407 ns |
| pair barrier+copy | copy 4MiB; barrier transfer->transfer |  | 172.6 us (N=1024) | 171.0 us..179.9 us | 168.3 us | 172.6 us | 189 ns |
| pair barrier+barrier | copy 4MiB; one barrier with both (merged) |  | 174.6 us (N=1024) | 171.2 us..182.8 us | 168.6 us | 175.7 us | 202 ns |
| pair barrier+barrier | idle: one barrier with both (merged) |  | 0.2 ns (N=4096) | 0.2 ns..0.2 ns | 800 ns | 0.0 ns | 30 ns |
| reorder copies | copy A 64B; barrier; copy B 64B; barrier |  | 1577 ns (N=4096) | 1564 ns..1632 ns | 1840 ns | 1582 ns | 380 ns |
| pair barrier+barrier | copy 4KiB; barrier t->t; barrier color->fragment (two calls) |  | 1200 ns (N=4096) | 1189 ns..1223 ns | 1200 ns | 1202 ns | 196 ns |
| pair copy+copy | copy 4KiB; copy 4KiB (one call, two regions) |  | 67 ns (N=4096) | 67 ns..146 ns | 320 ns | 67 ns | 299 ns |

## CPU time (no GPU timestamps)

| call | variant | n | median | p5..p95 |
|---|---|---|---|---|
| vkQueueSubmit | 1 command buffers empty | 1 | 3010 ns | 2887 ns..3563 ns |
| vkQueueSubmit | 2 command buffers empty | 2 | 3341 ns | 3206 ns..3812 ns |
| vkQueueSubmit | 4 command buffers empty | 4 | 4018 ns | 3823 ns..4393 ns |
| vkQueueSubmit | 8 command buffers empty | 8 | 5366 ns | 5268 ns..5793 ns |
| vkQueueSubmit | 16 command buffers empty | 16 | 8088 ns | 7975 ns..8645 ns |
| vkQueueSubmit | 32 command buffers empty | 32 | 14.3 us | 14.1 us..15.5 us |
| vkQueueSubmit | 64 command buffers empty | 64 | 27.9 us | 27.5 us..30.0 us |
| vkQueueSubmit | 1 command buffers fill64 | 1 | 3124 ns | 3007 ns..3389 ns |
| vkQueueSubmit | 2 command buffers fill64 | 2 | 3541 ns | 3477 ns..3836 ns |
| vkQueueSubmit | 4 command buffers fill64 | 4 | 4132 ns | 4024 ns..4410 ns |
| vkQueueSubmit | 8 command buffers fill64 | 8 | 5408 ns | 5289 ns..5769 ns |
| vkQueueSubmit | 16 command buffers fill64 | 16 | 8256 ns | 8149 ns..9248 ns |
| vkQueueSubmit | 32 command buffers fill64 | 32 | 14.3 us | 14.1 us..15.2 us |
| vkQueueSubmit | 64 command buffers fill64 | 64 | 27.8 us | 27.5 us..29.1 us |
| vkQueueSubmit2 | 1 command buffers empty | 1 | 2968 ns | 2846 ns..3251 ns |
| vkQueueSubmit2 | 2 command buffers empty | 2 | 3304 ns | 3189 ns..3710 ns |
| vkQueueSubmit2 | 4 command buffers empty | 4 | 3933 ns | 3848 ns..4439 ns |
| vkQueueSubmit2 | 8 command buffers empty | 8 | 5215 ns | 5111 ns..5445 ns |
| vkQueueSubmit2 | 16 command buffers empty | 16 | 8042 ns | 7917 ns..8743 ns |
| vkQueueSubmit2 | 32 command buffers empty | 32 | 14.3 us | 14.0 us..16.0 us |
| vkQueueSubmit2 | 64 command buffers empty | 64 | 27.6 us | 27.3 us..29.2 us |
| vkQueueSubmit2 | 1 command buffers fill64 | 1 | 3162 ns | 2997 ns..3308 ns |
| vkQueueSubmit2 | 2 command buffers fill64 | 2 | 3494 ns | 3369 ns..3826 ns |
| vkQueueSubmit2 | 4 command buffers fill64 | 4 | 4110 ns | 3993 ns..4391 ns |
| vkQueueSubmit2 | 8 command buffers fill64 | 8 | 5368 ns | 5299 ns..6224 ns |
| vkQueueSubmit2 | 16 command buffers fill64 | 16 | 8234 ns | 8127 ns..8780 ns |
| vkQueueSubmit2 | 32 command buffers fill64 | 32 | 14.3 us | 14.1 us..15.6 us |
| vkQueueSubmit2 | 64 command buffers fill64 | 64 | 27.7 us | 27.4 us..29.6 us |
| vkQueueSubmit2 | 1 command buffer empty, timeline signal | 1 | 3203 ns | 2984 ns..3438 ns |
| vkWaitForFences | signaled fence | 1 | 392 ns | 384 ns..408 ns |
| vkGetFenceStatus | signaled fence | 1 | 367 ns | 363 ns..386 ns |
| vkResetFences | unsignaled fence | 1 | 333 ns | 330 ns..347 ns |
| vkGetSemaphoreCounterValue | timeline | 1 | 363 ns | 360 ns..371 ns |
| vkWaitSemaphores | value reached | 1 | 412 ns | 407 ns..453 ns |
| vkSignalSemaphore | host signal | 1 | 546 ns | 532 ns..622 ns |
| vkWaitForFences | submit+wait round trip | 1 | 21.6 us | 20.7 us..31.3 us |
| vkWaitSemaphores | submit+wait round trip | 1 | 22.8 us | 21.8 us..24.9 us |
| vkQueueWaitIdle | submit+wait round trip | 1 | 21.9 us | 20.9 us..24.2 us |
