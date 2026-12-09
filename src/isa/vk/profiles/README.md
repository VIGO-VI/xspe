# Vulkan profiles: the GPU baselines

<!-- SPDX-License-Identifier: GPL-3.0-or-later (this file); the JSON files are Apache-2.0 -->

A GPU baseline (`XSPE_GPU_MODEL`, docs/build-models.md) names a Khronos Vulkan profile. A build for a baseline
takes its limits, features and extensions from the profile, and the spec's requirements where the profile has
none, with no probe of a device (`XSPE_VK_LIMITS=profile`, `cmake/vkdevice.cmake`).

The files are copied unchanged from Khronos's Vulkan-Profiles, tag `vulkan-sdk-1.4.363.0` (the tag
`cpmfile.json` pins, [VKPROF-BASE]), directory `profiles/`. Copyright The Khronos Group Inc., Apache-2.0.

| File | Profile | Vulkan | Baseline | SHA-256 |
| --- | --- | --- | --- | --- |
| `VP_KHR_roadmap_2022.json` | VP_KHR_roadmap_2022 | 1.3.204 | `vk-1.3-desktop` | `fc9c5278...8d6ed59` |
| `VP_ANDROID_15_minimums.json` | VP_ANDROID_15_minimums | 1.3.273 | `vk-1.3-mobile` | `2a32f8be...bd782ba` |
| `VP_ANDROID_baseline_2022.json` | VP_ANDROID_baseline_2022 | 1.1.106 | (the parent of VP_ANDROID_15_minimums) | `1ea115eb...c7353c` |

Where a profile gives alternatives (`[ "swBresenhamLines", "hwBresenhamLines" ]`), the build takes the first.
The profiles' formats are not read: the build keeps the spec's format table.
