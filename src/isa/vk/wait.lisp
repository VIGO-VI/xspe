;;;; wait.lisp - how the swapchain's and the fences' commands block: their waits in core's shared vocabulary (DEFAPICALL).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The commands are the registry's (gen/cmds.lisp, from vk.xml); this file adds only what the
;;;; registry does not say: which return at once and give an event, which wait and on what, which poll, what the
;;;; device holds until when. The frame's solver (src/isel/hostisa.lisp) reads them as the command ISA of the
;;;; Vulkan present (src/hostisa/gpu/vk.lisp: (defhostisa vulkan :api :vk ...)), and the run time does them as
;;;; tools/ctil/resolute/vulkan/present.c's show_try and show_present do.
;;;;
;;;; Their CPU prices are cost models' measured fits (core's DEFVKCOST, COST-COMMAND-PRICE: :price (MODEL GROUP)):
;;;; lavapipe's (src/isa/spirv/cost/mesa/lavapipe.lisp, measured on fbsd-srv on Xvfb); :p99 is the 99th
;;;; percentile of the same measure.

(in-package :isa.vk)

(defmacro defvkwait (command &rest props)
  "DEFAPICALL :vk COMMAND, COMMAND checked against the registry"
  (vk-find-command command)
  `(defapicall :vk ,command ,@props))

;; the swapchain's next image: with timeout 0 an issue (VK_NOT_READY when none is free), the fence the event
;; that the image is the application's (the presentation engine may still read it until then)
(defvkwait "vkAcquireNextImageKHR"
  :kind :issue :operands ((swapchain :surface) (timeout :u64) (fence :fence)) :writes (swapchain) :gives acquired
  :price (lavapipe "timeout 0, a fence") :p99 31000)
(defvkwait "vkWaitForFences" :kind :wait :takes acquired :on :fence)
(defvkwait "vkGetFenceStatus" :kind :poll :takes acquired :price (lavapipe "signalled") :p99 1200)
;; the copy of the frame into the image, on the shared queue: its fence the event that the command buffer is free
(defvkwait "vkQueueSubmit"
  :kind :issue :operands ((queue :queue) (cb :slot)) :reads (cb) :writes (queue image) :gives done
  :price (lavapipe "one copy, 256 x 240") :p99 95000)
;; FIFO: the presentation engine's queue may make it wait (:on :queue); MAILBOX never waits and a frame may replace
;; the one queued; the image is the engine's until it is acquired again
(defvkwait "vkQueuePresentKHR"
  :kind :issue :operands ((queue :queue) (image :slot) (present-id :u64)) :reads (image) :writes (queue swapchain)
  :gives shown :holds (image :until acquired)
  :on-mode ((:fifo :may-wait :queue) (:mailbox :never-waits t))
  :price (lavapipe "FIFO, a present id") :p99 160000)
;; VK_KHR_present_wait: the present id's vblank. Its :after, the return after the vblank (Mesa's WSI thread on the
;; X server's CompleteNotify), measured with the stamps' lower envelope on Xvfb
(defvkwait "vkWaitForPresentKHR" :kind :wait :takes shown :on :vblank :after 350000 :p99 900000)
