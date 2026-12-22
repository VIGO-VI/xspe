;;;; ussegpu_spv.lisp - ussegpu.lisp's programs as SPIR-V, for gpurun.c (isel_ussespv_gpu).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defmacro ug-default-nan-preserve ()
  (if (isa.vk:vk-limit isa.vk::shader-signed-zero-inf-nan-preserve-float32) 1 0))

(defun case-module (name fragment)
  "the graph as NAME.spv, a stage's in the harness mode"
  (setq *gs-use-iface* 1 *gs-harness* 1 *gs-sb-set* 2 *gs-sb-base* 0 *gs-sb-readonly* 0
        *gs-nan-preserve* (ug-default-nan-preserve) *gs-denorm-preserve* 0)
  (let ((n (grvspv-compile-stage (if (= fragment 1) (gfx-code shade-stage fragment) (gfx-code shade-stage vertex)))))
    (when (= n 0) (error "~A: not lowered: grvspv why ~D kind ~D" name *grvspv-why* *grvspv-why-kind*))
    (file-out-words (format nil "~A.spv" name) *gs-words* n)))
