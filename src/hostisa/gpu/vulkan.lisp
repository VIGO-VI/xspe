;;;; vulkan.lisp - the Vulkan present (tools/ctil/resolute/vulkan/present.c) as a command ISA: acquire, submit, present, the fences, present_wait.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The declarations only: present.c does not run a solver's table yet (its display
;;;; thread blocks in vkAcquireNextImageKHR and the show fence), and no cost here is measured: :cpu is
;;;; left out where the build's GPU model prices the call (:vkcost, docs/cost.md's defvkcost commands,
;;;; COST-COMMAND-PRICE with :metric :cpu), and the waits' :after are to be measured on lavapipe
;;;; (Xvfb) and on a real device. FIFO and MAILBOX are the swapchain's property: with FIFO a full queue
;;;; makes QUEUE-PRESENT wait (:on :queue on some drivers), with MAILBOX it never does and a frame may
;;;; replace the one queued.

(in-package :isel)

(defhostisa vulkan
  :row ("XSPE_GPU" "vk")
  :clock :monotonic
  :resources ((queue :queue) (swapchain :surface :modes (:fifo :mailbox :immediate)) (image :slots 3)
              (show :surface) (cb :slots 2))
  :sources ((gpu :kind :fence)                  ; a VkFence: vkGetFenceStatus polls, vkWaitForFences waits
            (display :kind :periodic)           ; the swapchain's images given back, the vblank
            (presented :kind :periodic)))       ; VK_KHR_present_wait: the vblank a present id was shown at

(defhostcmd vulkan acquire
  :kind :sync :on :display :writes (swapchain) :gives image
  :splits ((acquire-issue (swapchain) :gives acquired) (wait-acquired acquired)))

(defhostcmd vulkan acquire-issue
  :kind :issue :operands ((timeout :u64)) :writes (swapchain) :gives acquired)   ; timeout 0 + a fence

(defhostcmd vulkan wait-acquired :kind :wait :takes acquired :on :fence)
(defhostcmd vulkan poll-acquired :kind :poll :takes acquired)

(defhostcmd vulkan submit
  :kind :issue :operands ((cb :slot) (command-buffers :count)) :reads (cb) :writes (queue image)
  :gives done :vkcost "vkQueueSubmit")

(defhostcmd vulkan wait-fence :kind :wait :takes done :on :fence :vkcost "vkWaitForFences")
(defhostcmd vulkan poll-fence :kind :poll :takes done :vkcost "vkGetFenceStatus")

(defhostcmd vulkan queue-present
  :kind :issue :operands ((image :slot) (present-id :u64)) :reads (image) :writes (queue swapchain)
  :gives shown :holds (image :until acquired)
  :on-mode ((:fifo :may-wait :queue) (:mailbox :never-waits t)))

(defhostcmd vulkan wait-presented
  :kind :wait :takes shown :on :vblank)          ; vkWaitForPresentKHR: the stamp for the refresh's feedback

(defhostcmd vulkan show
  :kind :sync :on :vblank
  :splits ((acquire-issue (swapchain) :gives acquired) (wait-acquired acquired) (submit cb) (queue-present image)
           (wait-presented :optional t)))         ; present.c's display thread today, as one call
