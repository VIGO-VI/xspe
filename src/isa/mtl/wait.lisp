;;;; wait.lisp - how Metal's present blocks: its waits in core's shared vocabulary (DEFAPICALL).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. The commands are gen/cmds.lisp's. CAMetalLayer's nextDrawable is QuartzCore's, not Metal's:
;;;; a host-only call (src/hostisa/gpu/mtl.lisp). Declared, not measured: Apple-only, compiled nowhere here.

(in-package :isa.mtl)

;; presentDrawable:atTime: aims at a host time (the frame's vblank: the schedule's own), as Vulkan's present id
(defapicall :mtl "presentDrawable:" :kind :issue :reads (drawable) :writes (queue) :gives shown)
(defapicall :mtl "presentDrawable:atTime:" :kind :issue :operands ((at :u64)) :reads (drawable) :writes (queue)
  :gives shown)
(defapicall :mtl "commit" :kind :issue :writes (queue) :gives done)
(defapicall :mtl "waitUntilCompleted" :kind :wait :takes done :on :fence)
