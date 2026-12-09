;;;; vk.lisp - the Vulkan present (XSPE_GPU=vk, tools/ctil/resolute/vulkan/present.c) as the frame's command ISA: src/isa/vk's commands, read through the hook.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. Vulkan is an ISA of src/isa (src/isa/vk: its commands generated from vk.xml, their costs,
;;;; their meanings); its calls' waits are src/isa/vk/wait.lisp's DEFAPICALLs and their CPU lavapipe's measured
;;;; fits (src/isa/spirv/cost/mesa/lavapipe.lisp). Here only what the frame needs on top: the present path's
;;;; resources and event sources, and its scanout (the calls the frame's end makes, in order).
;;;;
;;;; With the table (the way :mux), the frame's end shows on the machine's thread: vkAcquireNextImageKHR with timeout
;;;; 0 and a fence, the fence polled (an image not free yet retried at the deadline wait's wakes), the copy
;;;; submitted, vkQueuePresentKHR with a present id. vkWaitForPresentKHR on a stamp thread that only reads the clock
;;;; gives the vblank's stamp. With the way :helper, or the table off, present.c's display thread.

(in-package :isel)

(defhostisa vulkan
  :api :vk
  :row ("XSPE_GPU" "vk")
  :clock :monotonic
  :presents t
  :mode :fifo                                   ; the swapchain's property; MAILBOX never waits in the present
  :resources ((queue :queue) (swapchain :surface :modes (:fifo :mailbox :immediate)) (image :slots 3)
              (show :surface) (cb :slots 2))
  :sources ((gpu :kind :fence)
            ;; VK_KHR_present_wait's vblank. Its latch on Xvfb: Mesa's X11 WSI on the server's Present, the fake
            ;; CRTC's 9.7 ms (src/hostisa/window/x11_xcb.lisp); on a display the driver's vblank evasion and the
            ;; WSI's thread: declared, not measured (no display here may be driven)
            (presented :kind :periodic :latch 9700000 :latch-real 700000 :latch-real-verified nil))
  :scanout (:source presented :complete "vkWaitForPresentKHR"
            :issue ("vkAcquireNextImageKHR" "vkGetFenceStatus" "vkQueueSubmit" "vkQueuePresentKHR")))
