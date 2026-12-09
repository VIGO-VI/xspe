;;;; lavapipe.lisp - the CPU prices of the Vulkan present's commands on lavapipe (Mesa's llvmpipe Vulkan), measured.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. Only the swapchain's and the fences' commands that the frame's schedule calls
;;;; (src/isa/vk/wait.lisp), their CPU time on the calling thread (lavapipe's "GPU" is the host's CPU, so a copy's
;;;; work is in vkQueueSubmit's or its worker threads'). Measured by a kit's KIT_FRAME_STATS=2 (each call timed
;;;; with CLOCK_MONOTONIC around it, tools/ctil/resolute/vulkan/present.c) on fbsd-srv (i5-9400, FreeBSD 15,
;;;; Mesa 26.2.2, llvmpipe LLVM 19.1.7, 256 bits) through Xvfb 21.1 (640 x 480 x 24): a term (:a median-ns
;;;; stderr-ns). Loaded by the frame's solver alone (cmake/hostisa.cmake), never into a kit: it is not the build's
;;;; GPU model.

(in-package :isa.spirv)

(defcostmodel lavapipe :isa :spirv :role :gpu :unit :fadd
  :doc "Mesa lavapipe (llvmpipe, LLVM 19, 256-bit) on fbsd-srv's i5-9400: the present's commands' CPU only")
