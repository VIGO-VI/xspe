| metric | command | group | A | per category | points | worst residual |
|---|---|---|---|---|---|---|
| gpu | vkCmdClearColorImage | color | -1069 ± 50.1 | bytes: 0.01942 ± 0.000102 | 5 | 1% |
| cpu_record | vkCmdClearColorImage | color | 794.5 ± 10.9 | bytes: 6.507e-06 ± 4.67e-07 | 5 | 3% |
| gpu | vkCmdBindDescriptorSets | alone | -0.01 ± 9.01e-18 | sets: 0 ± 3.29e-18 | 4 | 0% |
| cpu_record | vkCmdBindDescriptorSets | alone | 4.249 ± 0.233 | sets: 2.742 ± 0.109 | 4 | 3% |
| gpu | vkCmdDraw | trivial, blend on, depth on | 14.76 ± 3.84 | vertices: 0.4815 ± 0.057; pixels: 0.1331 ± 0.0204 | 8 | 45% |
| cpu_record | vkCmdDraw | trivial, blend on, depth on | 6.04 ± 0.957 | vertices: 4.894e-05 ± 8.89e-06; pixels: 1.144e-05 ± 3.9e-06 | 8 | 39% |
| gpu | vkCmdDraw | medium, blend off, depth on | 14.79 ± 5.9 | vertices: 0.4719 ± 0.0893; pixels: 0.3031 ± 0.0726 | 8 | 63% |
| cpu_record | vkCmdDraw | medium, blend off, depth on | 6.303 ± 1.62 | vertices: 4.292e-05 ± 1.52e-05; pixels: 3.788e-05 ± 1.32e-05 | 8 | 56% |
| gpu | vkCmdBindDescriptorSets | compute, 1 set, alternate, +dispatch(1) [trivial] | 14.84 ± 0.0043 | | 1 | |
| cpu_record | vkCmdBindDescriptorSets | compute, 1 set, alternate, +dispatch(1) [trivial] | 21.78 ± 0.271 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | image 1024 rgba8 color-attachment<->shader-read, sync2 | 0.11 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | image 1024 rgba8 color-attachment<->shader-read, sync2 | 36.21 ± 1.91 | | 1 | |
| gpu | vkCmdBeginRenderPass+End | dontcare/store | 10.18 | color attachments: 29.95 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | dontcare/store | 54.7 | color attachments: 55.82 | 2 | 0% |
| gpu | vkCmdCopyBufferToImage | rgba8, src host-visible | 122.7 ± 68.4 | bytes: 0.03302 ± 0.012 | 6 | 57% |
| cpu_record | vkCmdCopyBufferToImage | rgba8, src host-visible | 734.6 ± 22.8 | bytes: 2.742e-05 ± 2.61e-06 | 6 | 12% |
| gpu | vkCmdDrawIndirect | 1px | 16.72 ± 1.87 | draws: 23.63 ± 0.675 | 4 | 5% |
| cpu_record | vkCmdDrawIndirect | 1px | 9.798 ± 0.262 | draws: 0.01262 ± 0.0083 | 4 | 4% |
| gpu | vkCmdDraw | trivial, blend off, depth on | 14.75 ± 6.21 | vertices: 0.4826 ± 0.0909; pixels: 0.07538 ± 0.0208 | 8 | 65% |
| cpu_record | vkCmdDraw | trivial, blend off, depth on | 6.093 ± 0.965 | vertices: 4.923e-05 ± 8.96e-06; pixels: 1.16e-05 ± 3.92e-06 | 8 | 38% |
| gpu | vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->transfer-src, sync1 | 0.12 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->transfer-src, sync1 | 34.57 ± 0.671 | | 1 | |
| gpu | vkCmdDraw | heavy, blend off, depth on | 14.84 ± 5.05 | vertices: 0.4543 ± 0.0811; pixels: 6.591 ± 1.11 | 8 | 58% |
| cpu_record | vkCmdDraw | heavy, blend off, depth on | 6.136 ± 1.94 | vertices: 5.053e-05 ± 2.35e-05; pixels: 0.0004934 ± 0.000132 | 8 | 70% |
| gpu | vkCmdBeginRendering+End | clear/dontcare | -401 ± 1.61e+03 | color attachments: 7.867e+04 ± 964 | 4 | 1% |
| cpu_record | vkCmdBeginRendering+End | clear/dontcare | 148.9 ± 64.8 | color attachments: 565.4 ± 36.2 | 4 | 7% |
| gpu | vkCmdDispatch | heavy | 0.0954 ± 0.0563 | groups of 64: 336.8 ± 0.0282 | 4 | 0% |
| cpu_record | vkCmdDispatch | heavy | 12.01 ± 0.108 | groups of 64: 0.003156 ± 5.48e-05 | 4 | 2% |
| gpu | vkCmdBeginRendering+End | only depth d32 1024, load/store | 50.44 ± 0.0172 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | only depth d32 1024, load/store | 73.1 ± 4.02 | | 1 | |
| gpu | vkCmdCopyBuffer | src host-visible | 34.91 ± 22.1 | bytes: 0.01074 ± 0.00592 | 6 | 75% |
| cpu_record | vkCmdCopyBuffer | src host-visible | 155.6 ± 0.474 | bytes: 4.211e-07 ± 1.99e-08 | 6 | 1% |
| gpu | vkCmdPipelineBarrier | image 1024 rgba8 undefined->color-attachment (discard), sync1 | 523.8 ± 0.202 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | image 1024 rgba8 undefined->color-attachment (discard), sync1 | 157.3 ± 4.62 | | 1 | |
| gpu | vkCmdDraw | heavy, blend on, depth off | 14.85 ± 4.97 | vertices: 0.4543 ± 0.0797; pixels: 6.753 ± 1.12 | 8 | 57% |
| cpu_record | vkCmdDraw | heavy, blend on, depth off | 6.072 ± 1.9 | vertices: 5.084e-05 ± 2.33e-05; pixels: 0.0005012 ± 0.000133 | 8 | 69% |
| gpu | vkCmdBeginRenderPass+End | clear/dontcare | 1878 | color attachments: 7.822e+04 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | clear/dontcare | 232.3 | color attachments: 578.3 | 2 | 0% |
| gpu | vkCmdPipelineBarrier2 | memory transfer->fragment, sync2 | 0.19 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory transfer->fragment, sync2 | 23.62 ± 0.0989 | | 1 | |
| gpu | vkCmdSetEvent2/vkCmdWaitEvents2 | reset, transfer->transfer, sync2 | 144.2 ± 0.507 | | 1 | |
| cpu_record | vkCmdSetEvent2/vkCmdWaitEvents2 | reset, transfer->transfer, sync2 | 9.86 ± 0.155 | | 1 | |
| gpu | vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait, transfer->transfer, sync2 | 1022 ± 23.7 | | 1 | |
| cpu_record | vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait, transfer->transfer, sync2 | 46.33 ± 0.563 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | buffer barriers | 0.1791 ± 0.00205 | buffer barriers: 0.0007848 ± 0.000256 | 5 | 2% |
| cpu_record | vkCmdPipelineBarrier2 | buffer barriers | 14.45 ± 0.843 | buffer barriers: 7.592 ± 0.264 | 5 | 5% |
| gpu | vkCmdDraw | trivial, blend off, depth off | 14.8 ± 4.91 | vertices: 0.4661 ± 0.069; pixels: 0.07136 ± 0.0151 | 8 | 54% |
| cpu_record | vkCmdDraw | trivial, blend off, depth off | 5.98 ± 0.573 | vertices: 5.098e-05 ± 5.39e-06; pixels: 8.218e-06 ± 2.02e-06 | 8 | 25% |
| gpu | pair copy+copy | one call, two regions | 47.6 ± 102 | bytes: 0.005252 ± 0.014 | 4 | 88% |
| cpu_record | pair copy+copy | one call, two regions | 302.9 ± 8.64 | bytes: -7.563e-08 ± 2.06e-06 | 4 | 5% |
| gpu | vkCmdBindDescriptorSets | +draw | 16.23 ± 0.00474 | sets: -0.003001 ± 0.00173 | 4 | 0% |
| cpu_record | vkCmdBindDescriptorSets | +draw | 13.75 ± 0.223 | sets: 2.617 ± 0.0917 | 4 | 1% |
| gpu | vkCmdBeginRendering+End | load/store | 10.22 ± 0.0159 | color attachments: 29.9 ± 0.0087 | 4 | 0% |
| cpu_record | vkCmdBeginRendering+End | load/store | 48.05 ± 5.24 | color attachments: 29.75 ± 2.45 | 4 | 6% |
| gpu | vkCmdBeginRendering+End | dontcare/dontcare | 10.21 ± 0.0462 | color attachments: 29.92 ± 0.0253 | 4 | 0% |
| cpu_record | vkCmdBeginRendering+End | dontcare/dontcare | 47.14 ± 5.43 | color attachments: 30.66 ± 2.55 | 4 | 6% |
| gpu | vkCmdCopyBuffer | src device-local | 34.94 ± 22.2 | bytes: 0.01071 ± 0.00595 | 6 | 75% |
| cpu_record | vkCmdCopyBuffer | src device-local | 155.9 ± 0.437 | bytes: 4.192e-07 ± 1.83e-08 | 6 | 1% |
| gpu | vkCmdSetDepthCompareOp | alternate values, +draw(3, 1px) [trivial dynamic] | 16.22 ± 0.0086 | | 1 | |
| cpu_record | vkCmdSetDepthCompareOp | alternate values, +draw(3, 1px) [trivial dynamic] | 21.53 ± 0.353 | | 1 | |
| gpu | vkCmdDraw | medium, blend on, depth on | 14.82 ± 5.18 | vertices: 0.4654 ± 0.0774; pixels: 0.2985 ± 0.0618 | 8 | 56% |
| cpu_record | vkCmdDraw | medium, blend on, depth on | 6.136 ± 1.16 | vertices: 4.538e-05 ± 1.1e-05; pixels: 2.929e-05 ± 7.52e-06 | 8 | 58% |
| gpu | pair barrier+copy | copy 256KiB; barrier transfer->transfer | 1.128e+04 ± 287 | | 1 | |
| cpu_record | pair barrier+copy | copy 256KiB; barrier transfer->transfer | 192.3 ± 10.8 | | 1 | |
| gpu | vkCmdSetColorWriteMaskEXT | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetColorWriteMaskEXT | alternate values [trivial dynamic] | 3.29 ± 0.0688 | | 1 | |
| gpu | vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->general, sync1 | 0.12 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | image 4096 rgba8 transfer-dst<->general, sync1 | 34.59 ± 0.477 | | 1 | |
| gpu | vkCmdDraw | trivial, blend on, depth off | 14.75 ± 3.72 | vertices: 0.4818 ± 0.0553; pixels: 0.1273 ± 0.019 | 8 | 45% |
| cpu_record | vkCmdDraw | trivial, blend on, depth off | 6.027 ± 0.563 | vertices: 5.135e-05 ± 5.28e-06; pixels: 7.856e-06 ± 1.96e-06 | 8 | 25% |
| gpu | vkCmdDraw | medium, blend on, depth off | 14.85 ± 4.44 | vertices: 0.4545 ± 0.0651; pixels: 0.2947 ± 0.0519 | 8 | 45% |
| cpu_record | vkCmdDraw | medium, blend on, depth off | 6.195 ± 1.16 | vertices: 4.599e-05 ± 1.09e-05; pixels: 2.927e-05 ± 7.39e-06 | 8 | 57% |
| gpu | vkCmdDraw | heavy, blend off, depth off | 14.85 ± 4.97 | vertices: 0.4543 ± 0.0797; pixels: 6.752 ± 1.12 | 8 | 57% |
| cpu_record | vkCmdDraw | heavy, blend off, depth off | 6.07 ± 1.91 | vertices: 5.102e-05 ± 2.34e-05; pixels: 0.0005047 ± 0.000134 | 8 | 69% |
| gpu | vkCmdBeginRenderPass+End | load/store | 10.13 | color attachments: 29.99 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | load/store | 56.94 | color attachments: 53.88 | 2 | 0% |
| gpu | vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) [trivial] | 16.21 ± 0.0086 | | 1 | |
| cpu_record | vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) [trivial] | 6.23 ± 0.133 | | 1 | |
| gpu | vkCmdPushConstants | alone | -0.01 ± 1.81e-18 | bytes: 0 ± 2.51e-20 | 4 | 0% |
| cpu_record | vkCmdPushConstants | alone | 4.376 ± 0.199 | bytes: 0.009745 ± 0.00309 | 4 | 7% |
| gpu | vkCmdSetDepthBias | alternate values, +draw(3, 1px) [trivial dynamic] | 88.08 ± 0.0301 | | 1 | |
| cpu_record | vkCmdSetDepthBias | alternate values, +draw(3, 1px) [trivial dynamic] | 18.22 ± 0.34 | | 1 | |
| gpu | vkCmdBlitImage | rgba8, nearest | 1.028e+05 ± 1.9e+03 | | 1 | |
| cpu_record | vkCmdBlitImage | rgba8, nearest | 820.7 ± 21.2 | | 1 | |
| gpu | vkCmdBeginRendering+End | load/dontcare | 10.2 ± 0.0148 | color attachments: 29.92 ± 0.00809 | 4 | 0% |
| cpu_record | vkCmdBeginRendering+End | load/dontcare | 46.91 ± 4.82 | color attachments: 30.42 ± 2.26 | 4 | 5% |
| gpu | vkCmdBindVertexBuffers | 1 binding, alternate buffers, +draw(3, 1px) [trivial] | 16.22 ± 0.0086 | | 1 | |
| cpu_record | vkCmdBindVertexBuffers | 1 binding, alternate buffers, +draw(3, 1px) [trivial] | 13.67 ± 0.185 | | 1 | |
| gpu | vkCmdBeginRenderPass+End | clear/store | -558.7 | color attachments: 7.919e+04 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | clear/store | 214.3 | color attachments: 590.7 | 2 | 0% |
| gpu | pair clear+draw | pass(load) + draw [trivial] | 3.869e+04 ± 1.25e+03 | | 1 | |
| cpu_record | pair clear+draw | pass(load) + draw [trivial] | 228.7 ± 6.49 | | 1 | |
| gpu | vkCmdPipelineBarrier | image 1024 d32 depth-attachment<->shader-read, sync1 | 0.11 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | image 1024 d32 depth-attachment<->shader-read, sync1 | 38.22 ± 0.946 | | 1 | |
| gpu | vkCmdSetDepthTestEnable | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetDepthTestEnable | alternate values [trivial dynamic] | 2.14 ± 0.0989 | | 1 | |
| gpu | pair barrier+copy | copy 4KiB; barrier transfer->transfer | 1061 ± 40.6 | | 1 | |
| cpu_record | pair barrier+copy | copy 4KiB; barrier transfer->transfer | 186.5 ± 11.5 | | 1 | |
| gpu | pair barrier+barrier | copy 256KiB; one barrier with both (merged) | 1.167e+04 ± 501 | | 1 | |
| cpu_record | pair barrier+barrier | copy 256KiB; one barrier with both (merged) | 213.6 ± 25.2 | | 1 | |
| gpu | vkCmdDraw | heavy, blend on, depth on | 14.84 ± 5.05 | vertices: 0.4543 ± 0.0811; pixels: 6.59 ± 1.11 | 8 | 58% |
| cpu_record | vkCmdDraw | heavy, blend on, depth on | 6.137 ± 1.92 | vertices: 5.099e-05 ± 2.34e-05; pixels: 0.0004988 ± 0.000132 | 8 | 69% |
| gpu | pair copy+copy | two calls, disjoint | 55.04 ± 91.5 | bytes: 0.01015 ± 0.0138 | 4 | 76% |
| cpu_record | pair copy+copy | two calls, disjoint | 327.2 ± 1.64 | bytes: -1.243e-06 ± 3.81e-07 | 4 | 1% |
| gpu | vkCmdPipelineBarrier2 | image 1024 rgba8 undefined->color-attachment (discard), sync2 | 523.8 ± 0.103 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | image 1024 rgba8 undefined->color-attachment (discard), sync2 | 139.4 ± 3.28 | | 1 | |
| gpu | vkCmdSetEvent/vkCmdWaitEvents | set, transfer->transfer, sync1 | 144.2 ± 0.133 | | 1 | |
| cpu_record | vkCmdSetEvent/vkCmdWaitEvents | set, transfer->transfer, sync1 | 12.27 ± 0.172 | | 1 | |
| gpu | vkCmdSetDepthWriteEnable | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetDepthWriteEnable | alternate values [trivial dynamic] | 2.02 ± 0.0817 | | 1 | |
| gpu | vkCmdDrawIndirect | half the target | 79.41 ± 768 | draws: 3.776e+04 ± 395 | 4 | 2% |
| cpu_record | vkCmdDrawIndirect | half the target | 9.509 ± 0.353 | draws: 3.678 ± 0.0786 | 4 | 3% |
| gpu | vkCmdDispatch | trivial | 10.85 ± 7.25 | groups of 64: 3.03 ± 0.985 | 4 | 44% |
| cpu_record | vkCmdDispatch | trivial | 12.08 ± 0.132 | groups of 64: 4.752e-05 ± 1.68e-05 | 4 | 2% |
| gpu | vkCmdSetScissor | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetScissor | alternate values [trivial dynamic] | 4.11 ± 0.0903 | | 1 | |
| gpu | reorder copies | copy A 4KiB; barrier; copy B 4KiB; barrier | 2128 ± 73.7 | | 1 | |
| cpu_record | reorder copies | copy A 4KiB; barrier; copy B 4KiB; barrier | 388 ± 24.1 | | 1 | |
| gpu | vkCmdSetColorBlendEnableEXT | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetColorBlendEnableEXT | alternate values [trivial dynamic] | 2.68 ± 0.0559 | | 1 | |
| gpu | vkCmdBlitImage | rgba32f, linear | 3.502e+05 | dst pixels: 0.3309 | 2 | 0% |
| cpu_record | vkCmdBlitImage | rgba32f, linear | 921.7 | dst pixels: 9.867e-06 | 2 | 0% |
| gpu | vkCmdDraw | medium, blend off, depth off | 14.83 ± 5.4 | vertices: 0.4618 ± 0.0803; pixels: 0.3022 ± 0.0661 | 8 | 56% |
| cpu_record | vkCmdDraw | medium, blend off, depth off | 6.133 ± 1.16 | vertices: 4.588e-05 ± 1.1e-05; pixels: 2.988e-05 ± 7.58e-06 | 8 | 58% |
| gpu | vkCmdBindVertexBuffers | 1 binding, alternate buffers [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindVertexBuffers | 1 binding, alternate buffers [trivial] | 7.01 ± 0.12 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | image barriers | 0.1095 ± 0.00632 | image barriers: 0.002994 ± 0.00245 | 3 | 4% |
| cpu_record | vkCmdPipelineBarrier2 | image barriers | 12.34 ± 0.057 | image barriers: 23.2 ± 0.0335 | 3 | 0% |
| gpu | pair dispatch+barrier | dispatch 1 groups of 64; barrier compute->compute [medium] | 490.8 ± 5.72 | | 1 | |
| cpu_record | pair dispatch+barrier | dispatch 1 groups of 64; barrier compute->compute [medium] | 43.35 ± 1.08 | | 1 | |
| gpu | pair clear+draw | pass(load op clear), no draw [trivial] | 7.827e+04 ± 1.07e+03 | | 1 | |
| cpu_record | pair clear+draw | pass(load op clear), no draw [trivial] | 717.2 ± 12 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, switch state depth off<->on, +draw(3, 1px) [trivial] | 94.33 ± 0.0172 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch state depth off<->on, +draw(3, 1px) [trivial] | 159.9 ± 2.91 | | 1 | |
| gpu | vkCmdSetEvent/vkCmdWaitEvents | reset, transfer->transfer, sync1 | 144.2 ± 0.129 | | 1 | |
| cpu_record | vkCmdSetEvent/vkCmdWaitEvents | reset, transfer->transfer, sync1 | 9.63 ± 0.155 | | 1 | |
| gpu | vkCmdBlitImage | rgba8, linear | 7.565e+04 | dst pixels: 0.102 | 2 | 0% |
| cpu_record | vkCmdBlitImage | rgba8, linear | 811.4 | dst pixels: 2.733e-05 | 2 | 0% |
| gpu | vkCmdBeginRendering+End | dontcare/store | 10.25 ± 0.0189 | color attachments: 29.9 ± 0.0104 | 4 | 0% |
| cpu_record | vkCmdBeginRendering+End | dontcare/store | 45.64 ± 5.69 | color attachments: 31.08 ± 2.69 | 4 | 6% |
| gpu | vkCmdBeginRenderPass+End | load/dontcare | 10.21 | color attachments: 29.93 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | load/dontcare | 55.78 | color attachments: 54.71 | 2 | 0% |
| gpu | vkCmdPipelineBarrier | memory color-attachment->fragment, sync1 | 0.2 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory color-attachment->fragment, sync1 | 27.86 ± 0.443 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->general, sync2 | 0.12 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->general, sync2 | 29.14 ± 2.01 | | 1 | |
| gpu | vkCmdDispatch | medium | 6.318 ± 0.104 | groups of 64: 8.089 ± 0.0323 | 4 | 1% |
| cpu_record | vkCmdDispatch | medium | 12.01 ± 0.092 | groups of 64: 5.166e-05 ± 1.18e-05 | 4 | 1% |
| gpu | vkCmdCopyBufferToImage | rgba8, src device-local | 126.4 ± 71.7 | bytes: 0.03288 ± 0.0122 | 6 | 57% |
| cpu_record | vkCmdCopyBufferToImage | rgba8, src device-local | 755.8 ± 4.81 | bytes: 6.834e-06 ± 2.64e-07 | 6 | 2% |
| gpu | reorder copies | copy A 4MiB; copy B 4MiB; barrier | 3.405e+05 ± 6.77e+03 | | 1 | |
| cpu_record | reorder copies | copy A 4MiB; copy B 4MiB; barrier | 369.2 ± 6.94 | | 1 | |
| gpu | reorder copies | copy A 256KiB; copy B 256KiB; barrier | 2.277e+04 ± 656 | | 1 | |
| cpu_record | reorder copies | copy A 256KiB; copy B 256KiB; barrier | 377.7 ± 6.9 | | 1 | |
| gpu | vkCmdSetFrontFace | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetFrontFace | alternate values [trivial dynamic] | 2.14 ± 0.15 | | 1 | |
| gpu | vkCmdBeginRendering+End | clear/store | 1779 ± 1.29e+03 | color attachments: 7.798e+04 ± 764 | 4 | 1% |
| cpu_record | vkCmdBeginRendering+End | clear/store | 173.9 ± 41.3 | color attachments: 552 ± 22.8 | 4 | 4% |
| gpu | vkCmdSetDepthCompareOp | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetDepthCompareOp | alternate values [trivial dynamic] | 1.96 ± 0.0344 | | 1 | |
| gpu | vkCmdDrawIndexed | 3 vertices, 1px [trivial, blend off, depth off] | 4.88 ± 0 | | 1 | |
| cpu_record | vkCmdDrawIndexed | 3 vertices, 1px [trivial, blend off, depth off] | 6.35 ± 0.0946 | | 1 | |
| gpu | pair dispatch+barrier | dispatch 16 groups of 64; barrier compute->compute [medium] | 574.5 ± 6.72 | | 1 | |
| cpu_record | pair dispatch+barrier | dispatch 16 groups of 64; barrier compute->compute [medium] | 44.15 ± 0.937 | | 1 | |
| gpu | pair barrier+barrier | copy 64B; barrier t->t; barrier color->fragment (two calls) | 871.8 ± 4.27 | | 1 | |
| cpu_record | pair barrier+barrier | copy 64B; barrier t->t; barrier color->fragment (two calls) | 202.3 ± 13.5 | | 1 | |
| gpu | vkCmdDrawIndexedIndirect | 1px | 1.586 ± 0.646 | draws: 26.54 ± 0.323 | 4 | 2% |
| cpu_record | vkCmdDrawIndexedIndirect | 1px | 9.213 ± 0.237 | draws: 0.01568 ± 0.0076 | 4 | 4% |
| gpu | pair barrier+barrier | copy 64B; one barrier with both (merged) | 877.2 ± 6.56 | | 1 | |
| cpu_record | pair barrier+barrier | copy 64B; one barrier with both (merged) | 213.3 ± 23.1 | | 1 | |
| gpu | vkCmdPipelineBarrier | buffer 256B transfer->transfer, sync1 | 0.18 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | buffer 256B transfer->transfer, sync1 | 28.42 ± 0.546 | | 1 | |
| gpu | vkCmdBeginRenderPass+End | dontcare/dontcare | 10.21 | color attachments: 29.92 | 2 | 0% |
| cpu_record | vkCmdBeginRenderPass+End | dontcare/dontcare | 57.42 | color attachments: 53.6 | 2 | 0% |
| gpu | vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait+reset, transfer->transfer, sync2 | 1011 ± 30.5 | | 1 | |
| cpu_record | vkCmdSetEvent2/vkCmdWaitEvents2 | set+wait+reset, transfer->transfer, sync2 | 54.94 ± 1.23 | | 1 | |
| gpu | reorder copies | copy A 4KiB; copy B 4KiB; barrier | 1145 ± 19.6 | | 1 | |
| cpu_record | reorder copies | copy A 4KiB; copy B 4KiB; barrier | 362.9 ± 9.15 | | 1 | |
| gpu | vkCmdPipelineBarrier | buffer 64MiB transfer->transfer, sync1 | 0.18 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | buffer 64MiB transfer->transfer, sync1 | 28.16 ± 0.58 | | 1 | |
| gpu | vkCmdBindPipeline | compute, switch trivial<->medium, +dispatch(1) [trivial|medium] | 38.81 ± 0.0129 | | 1 | |
| cpu_record | vkCmdBindPipeline | compute, switch trivial<->medium, +dispatch(1) [trivial|medium] | 26.19 ± 0.331 | | 1 | |
| gpu | vkCmdBlitImage | rgba8->rgba16f, linear | 2.513e+05 ± 5.57e+03 | | 1 | |
| cpu_record | vkCmdBlitImage | rgba8->rgba16f, linear | 816.5 ± 18.5 | | 1 | |
| gpu | vkCmdSetDepthTestEnable | alternate values, +draw(3, 1px) [trivial dynamic] | 87.62 ± 0.0172 | | 1 | |
| cpu_record | vkCmdSetDepthTestEnable | alternate values, +draw(3, 1px) [trivial dynamic] | 21.62 ± 0.516 | | 1 | |
| gpu | vkCmdDrawIndexedIndirect | half the target | 2438 ± 1.58e+03 | draws: 3.695e+04 ± 780 | 4 | 3% |
| cpu_record | vkCmdDrawIndexedIndirect | half the target | 9.025 ± 0.304 | draws: 3.723 ± 0.0697 | 4 | 3% |
| gpu | vkCmdBindPipeline | graphics, switch state blend off<->on [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch state blend off<->on [trivial] | 41.14 ± 1.44 | | 1 | |
| gpu | reorder copies | copy A 4MiB; barrier; copy B 4MiB; barrier | 3.415e+05 ± 6.93e+03 | | 1 | |
| cpu_record | reorder copies | copy A 4MiB; barrier; copy B 4MiB; barrier | 397 ± 23.9 | | 1 | |
| gpu | vkCmdPipelineBarrier | memory all->all, sync1 | 0.2 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory all->all, sync1 | 40.5 ± 0.284 | | 1 | |
| gpu | vkCmdDispatchIndirect | 64 groups of 64 [trivial] | 148.8 ± 0.043 | | 1 | |
| cpu_record | vkCmdDispatchIndirect | 64 groups of 64 [trivial] | 11.13 ± 0.185 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, switch state depth off<->on [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch state depth off<->on [trivial] | 41.19 ± 1.47 | | 1 | |
| gpu | vkCmdSetBlendConstants | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetBlendConstants | alternate values [trivial dynamic] | 3.91 ± 0.0645 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | image 1024 d32 depth-attachment<->shader-read, sync2 | 0.11 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | image 1024 d32 depth-attachment<->shader-read, sync2 | 33.11 ± 1.28 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, same pipeline again, +draw(3, 1px) [trivial] | 16.21 ± 0.0129 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, same pipeline again, +draw(3, 1px) [trivial] | 36.35 ± 0.641 | | 1 | |
| gpu | vkCmdClearAttachments | depth, in pass | 3.974e+04 ± 356 | | 1 | |
| cpu_record | vkCmdClearAttachments | depth, in pass | 342.3 ± 5.5 | | 1 | |
| gpu | vkCmdBindPipeline | compute, same pipeline again, +dispatch(1) [trivial] | 14.39 ± 0.0043 | | 1 | |
| cpu_record | vkCmdBindPipeline | compute, same pipeline again, +dispatch(1) [trivial] | 17.37 ± 0.314 | | 1 | |
| gpu | pair barrier+barrier | copy 256KiB; barrier t->t; barrier color->fragment (two calls) | 1.126e+04 ± 102 | | 1 | |
| cpu_record | pair barrier+barrier | copy 256KiB; barrier t->t; barrier color->fragment (two calls) | 198.2 ± 11.4 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->transfer-src, sync2 | 0.12 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | image 4096 rgba8 transfer-dst<->transfer-src, sync2 | 29.25 ± 1.79 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | buffer 64MiB transfer->transfer, sync2 | 0.18 ± 0.0086 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | buffer 64MiB transfer->transfer, sync2 | 23.42 ± 0.396 | | 1 | |
| gpu | vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate, +draw(3, 1px) [trivial] | 16.21 ± 0.0043 | | 1 | |
| cpu_record | vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate, +draw(3, 1px) [trivial] | 13.86 ± 6.16 | | 1 | |
| gpu | vkCmdPipelineBarrier | execution only all->all, sync1 | 0.02 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | execution only all->all, sync1 | 27.38 ± 0.378 | | 1 | |
| gpu | vkCmdPushConstants | +draw | 19.83 ± 0.00365 | bytes: -9.292e-05 ± 4.39e-05 | 3 | 0% |
| cpu_record | vkCmdPushConstants | +draw | 22.78 ± 0.501 | bytes: 0.002506 ± 0.00604 | 3 | 2% |
| gpu | vkCmdClearDepthStencilImage | depth d32 1024x1024 | 462 ± 0.107 | | 1 | |
| cpu_record | vkCmdClearDepthStencilImage | depth d32 1024x1024 | 263.1 ± 6.05 | | 1 | |
| gpu | vkCmdSetViewport | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetViewport | alternate values [trivial dynamic] | 6.27 ± 0.116 | | 1 | |
| gpu | pair clear+draw | pass(dontcare) + draw [trivial] | 3.836e+04 ± 1.52e+03 | | 1 | |
| cpu_record | pair clear+draw | pass(dontcare) + draw [trivial] | 228.7 ± 3.37 | | 1 | |
| gpu | vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, load/store | 77.24 ± 0.0387 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, load/store | 106.3 ± 8.84 | | 1 | |
| gpu | vkCmdPipelineBarrier | memory compute->compute (same stage), sync1 | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory compute->compute (same stage), sync1 | 27.44 ± 0.284 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, same pipeline again [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, same pipeline again [trivial] | 18.22 ± 0.198 | | 1 | |
| gpu | vkCmdSetCullMode | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetCullMode | alternate values [trivial dynamic] | 1.97 ± 0.159 | | 1 | |
| gpu | pair barrier+barrier | copy 4KiB; one barrier with both (merged) | 1139 ± 81.1 | | 1 | |
| cpu_record | pair barrier+barrier | copy 4KiB; one barrier with both (merged) | 212.5 ± 26.6 | | 1 | |
| gpu | vkCmdDispatch | 1 group, alone (the +dispatch baseline) [trivial] | 14.39 ± 0.0043 | | 1 | |
| cpu_record | vkCmdDispatch | 1 group, alone (the +dispatch baseline) [trivial] | 11.98 ± 0.185 | | 1 | |
| gpu | vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets [trivial] | 5.87 ± 0.0989 | | 1 | |
| gpu | vkCmdClearAttachments | color, in pass | 49.93 | pixels: 0.0747 | 2 | 0% |
| cpu_record | vkCmdClearAttachments | color, in pass | 381.8 | pixels: 0.0001584 | 2 | 0% |
| gpu | pair clear+draw | pass(load op clear) + draw [trivial] | 1.22e+05 ± 1.65e+03 | | 1 | |
| cpu_record | pair clear+draw | pass(load op clear) + draw [trivial] | 934.1 ± 15.4 | | 1 | |
| gpu | reorder copies | copy A 64B; copy B 64B; barrier | 818.4 ± 9.93 | | 1 | |
| cpu_record | reorder copies | copy A 64B; copy B 64B; barrier | 364.8 ± 21.8 | | 1 | |
| gpu | vkCmdBindIndexBuffer | uint32, alternate offsets, +draw(3, 1px) [trivial] | 16.22 ± 0.0043 | | 1 | |
| cpu_record | vkCmdBindIndexBuffer | uint32, alternate offsets, +draw(3, 1px) [trivial] | 8.67 ± 0.168 | | 1 | |
| gpu | vkCmdDrawIndexed | 98304 vertices, half the target [trivial, blend off, depth off] | 1.919e+05 ± 7.59e+03 | | 1 | |
| cpu_record | vkCmdDrawIndexed | 98304 vertices, half the target [trivial, blend off, depth off] | 20.31 ± 0.279 | | 1 | |
| gpu | pair clear+draw | clear-image + barriers + pass(load) + draw [trivial] | 1.211e+05 ± 4.22e+03 | | 1 | |
| cpu_record | pair clear+draw | clear-image + barriers + pass(load) + draw [trivial] | 1169 ± 20.3 | | 1 | |
| gpu | vkCmdSetStencilReference | alternate values, +draw(3, 1px) [trivial dynamic] | 16.22 ± 0.0043 | | 1 | |
| cpu_record | vkCmdSetStencilReference | alternate values, +draw(3, 1px) [trivial dynamic] | 7.61 ± 0.138 | | 1 | |
| gpu | vkCmdBeginRendering+End | only depth d32 1024, clear/store | 885.9 ± 12 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | only depth d32 1024, clear/store | 334.6 ± 16.2 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | execution only all->all, sync2 | 0.03 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | execution only all->all, sync2 | 23.77 ± 0.314 | | 1 | |
| gpu | pair dispatch+barrier | dispatch 64 groups of 64; barrier compute->compute [medium] | 1160 ± 4.64 | | 1 | |
| cpu_record | pair dispatch+barrier | dispatch 64 groups of 64; barrier compute->compute [medium] | 44.08 ± 0.585 | | 1 | |
| gpu | vkCmdBindPipeline | compute, switch trivial<->medium [trivial|medium] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | compute, switch trivial<->medium [trivial|medium] | 5.55 ± 0.129 | | 1 | |
| gpu | vkCmdSetColorBlendEnableEXT | alternate values, +draw(3, 1px) [trivial dynamic] | 89.48 ± 0.0301 | | 1 | |
| cpu_record | vkCmdSetColorBlendEnableEXT | alternate values, +draw(3, 1px) [trivial dynamic] | 70.39 ± 1.87 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | memory compute->indirect+vertex-input, sync2 | 0 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory compute->indirect+vertex-input, sync2 | 23.56 ± 0.185 | | 1 | |
| gpu | vkCmdSetColorWriteMaskEXT | alternate values, +draw(3, 1px) [trivial dynamic] | 88.47 ± 0.0215 | | 1 | |
| cpu_record | vkCmdSetColorWriteMaskEXT | alternate values, +draw(3, 1px) [trivial dynamic] | 88.7 ± 0.907 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | memory color-attachment->fragment, sync2 | 0.2 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory color-attachment->fragment, sync2 | 24.29 ± 0.451 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, switch state blend off<->on, +draw(3, 1px) [trivial] | 130.5 ± 0.0301 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch state blend off<->on, +draw(3, 1px) [trivial] | 172 ± 3.08 | | 1 | |
| gpu | vkCmdBeginRendering+End | 1 color rgba8 + depth, clear/store, +draw(3, half the target) | 1.235e+05 ± 2.25e+03 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | 1 color rgba8 + depth, clear/store, +draw(3, half the target) | 1206 ± 28.4 | | 1 | |
| gpu | vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets, +draw(3, 1px) [trivial] | 16.22 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets, +draw(3, 1px) [trivial] | 21.14 ± 0.533 | | 1 | |
| gpu | pair clear+draw | pass(load) + vkCmdClearAttachments + draw [trivial] | 1.213e+05 ± 2.15e+03 | | 1 | |
| cpu_record | pair clear+draw | pass(load) + vkCmdClearAttachments + draw [trivial] | 936.3 ± 15.7 | | 1 | |
| gpu | vkCmdSetDepthWriteEnable | alternate values, +draw(3, 1px) [trivial dynamic] | 16.22 ± 0.0086 | | 1 | |
| cpu_record | vkCmdSetDepthWriteEnable | alternate values, +draw(3, 1px) [trivial dynamic] | 21.46 ± 0.275 | | 1 | |
| gpu | vkCmdPipelineBarrier | buffer 64MiB transfer->compute, sync1 | 0.2 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | buffer 64MiB transfer->compute, sync1 | 28.68 ± 0.43 | | 1 | |
| gpu | vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdPushDescriptorSetKHR | 1 UBO, alternate offsets [trivial] | 11.44 ± 0.318 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | memory transfer->transfer (same stage), sync2 | 0.18 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory transfer->transfer (same stage), sync2 | 24.23 ± 0.456 | | 1 | |
| gpu | vkCmdBlitImage | rgba16f, linear | 1.709e+05 | dst pixels: 0.1697 | 2 | 0% |
| cpu_record | vkCmdBlitImage | rgba16f, linear | 822 | dst pixels: 8.419e-05 | 2 | 0% |
| gpu | pair barrier+barrier | copy 4MiB; barrier t->t; barrier color->fragment (two calls) | 1.73e+05 ± 6.71e+03 | | 1 | |
| cpu_record | pair barrier+barrier | copy 4MiB; barrier t->t; barrier color->fragment (two calls) | 189.8 ± 14.1 | | 1 | |
| gpu | vkCmdBindIndexBuffer | uint32, alternate offsets [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindIndexBuffer | uint32, alternate offsets [trivial] | 2.68 ± 0.0344 | | 1 | |
| gpu | vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetDescriptorBufferOffsetsEXT | offsets only, alternate [trivial] | 4.46 ± 0.0946 | | 1 | |
| gpu | pair dispatch+barrier | dispatch 1024 groups of 64; barrier compute->compute [medium] | 1.101e+04 ± 31.8 | | 1 | |
| cpu_record | pair dispatch+barrier | dispatch 1024 groups of 64; barrier compute->compute [medium] | 44.05 ± 0.525 | | 1 | |
| gpu | vkCmdPipelineBarrier | memory transfer->fragment, sync1 | 0.19 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory transfer->fragment, sync1 | 28.01 ± 0.499 | | 1 | |
| gpu | vkCmdSetEvent/vkCmdWaitEvents | set+wait+reset, transfer->transfer, sync1 | 1014 ± 8.73 | | 1 | |
| cpu_record | vkCmdSetEvent/vkCmdWaitEvents | set+wait+reset, transfer->transfer, sync1 | 86.11 ± 1.49 | | 1 | |
| gpu | vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) [trivial dynamic] | 16.22 ± 0.0043 | | 1 | |
| cpu_record | vkCmdDraw | 3 vertices, 1px, alone (the +draw baseline) [trivial dynamic] | 6.23 ± 0.146 | | 1 | |
| gpu | pair barrier+barrier | idle: barrier t->t; barrier color->fragment (two calls) | 0.21 ± 0.0043 | | 1 | |
| cpu_record | pair barrier+barrier | idle: barrier t->t; barrier color->fragment (two calls) | 47.24 ± 0.675 | | 1 | |
| gpu | vkCmdSetBlendConstants | alternate values, +draw(3, 1px) [trivial dynamic] | 87.97 ± 0.0172 | | 1 | |
| cpu_record | vkCmdSetBlendConstants | alternate values, +draw(3, 1px) [trivial dynamic] | 16.33 ± 0.31 | | 1 | |
| gpu | pair barrier+copy | copy 64B; barrier transfer->transfer | 792.1 ± 14.8 | | 1 | |
| cpu_record | pair barrier+copy | copy 64B; barrier transfer->transfer | 187.8 ± 10.6 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | buffer 256B transfer->transfer, sync2 | 0.18 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | buffer 256B transfer->transfer, sync2 | 23.44 ± 0.43 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | memory compute->compute (same stage), sync2 | -0.01 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory compute->compute (same stage), sync2 | 23.27 ± 0.602 | | 1 | |
| gpu | reorder copies | copy A 256KiB; barrier; copy B 256KiB; barrier | 2.27e+04 ± 458 | | 1 | |
| cpu_record | reorder copies | copy A 256KiB; barrier; copy B 256KiB; barrier | 406.8 ± 25.7 | | 1 | |
| gpu | vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets, +draw(3, 1px) [trivial] | 16.22 ± 0.0086 | | 1 | |
| cpu_record | vkCmdBindDescriptorBuffersEXT+Offsets | bind buffers + set offsets, +draw(3, 1px) [trivial] | 15.16 ± 0.232 | | 1 | |
| gpu | vkCmdSetEvent/vkCmdWaitEvents | set+wait, transfer->transfer, sync1 | 1044 ± 16.3 | | 1 | |
| cpu_record | vkCmdSetEvent/vkCmdWaitEvents | set+wait, transfer->transfer, sync1 | 77.32 ± 1.05 | | 1 | |
| gpu | vkCmdSetDepthBias | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetDepthBias | alternate values [trivial dynamic] | 3.1 ± 0.0559 | | 1 | |
| gpu | vkCmdPipelineBarrier | memory transfer->transfer (same stage), sync1 | 0.18 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory transfer->transfer (same stage), sync1 | 27.87 ± 0.305 | | 1 | |
| gpu | vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets, +draw(3, 1px) [trivial] | 23.45 ± 0.0086 | | 1 | |
| cpu_record | vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets, +draw(3, 1px) [trivial] | 18.86 ± 0.825 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | buffer 64MiB transfer->compute, sync2 | 0.19 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | buffer 64MiB transfer->compute, sync2 | 23.57 ± 0.305 | | 1 | |
| gpu | pair barrier+copy | copy 4MiB; barrier transfer->transfer | 1.726e+05 ± 3.1e+03 | | 1 | |
| cpu_record | pair barrier+copy | copy 4MiB; barrier transfer->transfer | 188.9 ± 11.1 | | 1 | |
| gpu | pair barrier+barrier | copy 4MiB; one barrier with both (merged) | 1.746e+05 ± 2.7e+03 | | 1 | |
| cpu_record | pair barrier+barrier | copy 4MiB; one barrier with both (merged) | 202.5 ± 21.2 | | 1 | |
| gpu | vkCmdSetStencilReference | alternate values [trivial dynamic] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdSetStencilReference | alternate values [trivial dynamic] | 2.16 ± 0.198 | | 1 | |
| gpu | pair barrier+barrier | idle: one barrier with both (merged) | 0.2 ± 0 | | 1 | |
| cpu_record | pair barrier+barrier | idle: one barrier with both (merged) | 30.22 ± 0.168 | | 1 | |
| gpu | reorder copies | copy A 64B; barrier; copy B 64B; barrier | 1577 ± 8.2 | | 1 | |
| cpu_record | reorder copies | copy A 64B; barrier; copy B 64B; barrier | 379.8 ± 27.2 | | 1 | |
| gpu | pair barrier+barrier | copy 4KiB; barrier t->t; barrier color->fragment (two calls) | 1200 ± 40.2 | | 1 | |
| cpu_record | pair barrier+barrier | copy 4KiB; barrier t->t; barrier color->fragment (two calls) | 196 ± 13.8 | | 1 | |
| gpu | vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, clear/store | 7.959e+04 ± 921 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | 1 color rgba8 + depth d32 1024, clear/store | 932 ± 12.6 | | 1 | |
| gpu | vkCmdSetScissor | alternate values, +draw(3, 1px) [trivial dynamic] | 87.8 ± 0.0215 | | 1 | |
| cpu_record | vkCmdSetScissor | alternate values, +draw(3, 1px) [trivial dynamic] | 19.55 ± 0.473 | | 1 | |
| gpu | vkCmdBindDescriptorSets | compute, 1 set, alternate [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindDescriptorSets | compute, 1 set, alternate [trivial] | 7 ± 0.0946 | | 1 | |
| gpu | vkCmdSetViewport | alternate values, +draw(3, 1px) [trivial dynamic] | 90.37 ± 0.0172 | | 1 | |
| cpu_record | vkCmdSetViewport | alternate values, +draw(3, 1px) [trivial dynamic] | 35.72 ± 1.31 | | 1 | |
| gpu | vkCmdBindPipeline | compute, same pipeline again [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | compute, same pipeline again [trivial] | 2.77 ± 0.181 | | 1 | |
| gpu | vkCmdPipelineBarrier | image 1024 rgba8 color-attachment<->shader-read, sync1 | 0.11 ± 0.0043 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | image 1024 rgba8 color-attachment<->shader-read, sync1 | 44.46 ± 0.666 | | 1 | |
| gpu | vkCmdSetEvent2/vkCmdWaitEvents2 | set, transfer->transfer, sync2 | 144.2 ± 0.0989 | | 1 | |
| cpu_record | vkCmdSetEvent2/vkCmdWaitEvents2 | set, transfer->transfer, sync2 | 11.35 ± 0.279 | | 1 | |
| gpu | vkCmdBeginRendering+End | 1 color rgba8 + depth, dontcare/store, +draw(3, half the target) | 3.655e+04 ± 1.12e+03 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | 1 color rgba8 + depth, dontcare/store, +draw(3, half the target) | 229.2 ± 2.79 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, switch shaders trivial<->medium, +draw(3, 1px) [trivial|medium] | 128.9 ± 0.0344 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch shaders trivial<->medium, +draw(3, 1px) [trivial|medium] | 155.6 ± 2.09 | | 1 | |
| gpu | vkCmdBindPipeline | graphics, switch shaders trivial<->medium [trivial|medium] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindPipeline | graphics, switch shaders trivial<->medium [trivial|medium] | 41.42 ± 1.06 | | 1 | |
| gpu | vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets [trivial] | -0.01 ± 0 | | 1 | |
| cpu_record | vkCmdBindDescriptorSets | 1 set, one dynamic UBO offset, alternate offsets [trivial] | 7.71 ± 0.8 | | 1 | |
| gpu | vkCmdPipelineBarrier2 | memory all->all, sync2 | 0.2 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier2 | memory all->all, sync2 | 36.07 ± 0.563 | | 1 | |
| gpu | vkCmdSetCullMode | alternate values, +draw(3, 1px) [trivial dynamic] | 87.61 ± 0.0172 | | 1 | |
| cpu_record | vkCmdSetCullMode | alternate values, +draw(3, 1px) [trivial dynamic] | 20.51 ± 0.469 | | 1 | |
| gpu | vkCmdPipelineBarrier | memory compute->indirect+vertex-input, sync1 | 0 ± 0 | | 1 | |
| cpu_record | vkCmdPipelineBarrier | memory compute->indirect+vertex-input, sync1 | 27.42 ± 0.365 | | 1 | |
| gpu | vkCmdBeginRendering+End | 1 color rgba8 + depth, load/store, +draw(3, half the target) | 3.732e+04 ± 1.43e+03 | | 1 | |
| cpu_record | vkCmdBeginRendering+End | 1 color rgba8 + depth, load/store, +draw(3, half the target) | 235.4 ± 4 | | 1 | |
| gpu | vkCmdSetFrontFace | alternate values, +draw(3, 1px) [trivial dynamic] | 87.62 ± 0.0172 | | 1 | |
| cpu_record | vkCmdSetFrontFace | alternate values, +draw(3, 1px) [trivial dynamic] | 20.54 ± 0.77 | | 1 | |
| cpu | vkQueueSubmit | empty | 2569 ± 83.2 | command buffers: 368.7 ± 11.1 | 7 | 6% |
| cpu | vkQueueSubmit | fill64 | 2709 ± 86.8 | command buffers: 365.7 ± 11.2 | 7 | 6% |
| cpu | vkQueueSubmit2 | empty | 2517 ± 86.5 | command buffers: 366.4 ± 11.6 | 7 | 6% |
| cpu | vkQueueSubmit2 | fill64 | 2704 ± 91.5 | command buffers: 364.7 ± 11.9 | 7 | 6% |
| cpu | vkQueueSubmit2 | 1 command buffer empty, timeline signal | 3203 ± 41.2 | | 1 | |
| cpu | vkWaitForFences | signaled fence | 392.1 ± 12.4 | | 1 | |
| cpu | vkGetFenceStatus | signaled fence | 366.9 ± 11.7 | | 1 | |
| cpu | vkResetFences | unsignaled fence | 332.9 ± 4.58 | | 1 | |
| cpu | vkGetSemaphoreCounterValue | timeline | 363.2 ± 5.12 | | 1 | |
| cpu | vkWaitSemaphores | value reached | 412.4 ± 9.67 | | 1 | |
| cpu | vkSignalSemaphore | host signal | 546.2 ± 7.23 | | 1 | |
| cpu | vkWaitForFences | submit+wait round trip | 2.159e+04 ± 1.72e+03 | | 1 | |
| cpu | vkWaitSemaphores | submit+wait round trip | 2.277e+04 ± 1.31e+03 | | 1 | |
| cpu | vkQueueWaitIdle | submit+wait round trip | 2.186e+04 ± 1.76e+03 | | 1 | |
