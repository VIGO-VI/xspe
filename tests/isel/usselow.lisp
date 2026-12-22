;;;; usselow.lisp - the USSE translator, evaluated (isel_ussespv) and lowered to C (lower_ussespv): the same modules.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; usseprog.lisp's programs (loaded first), in guest memory. Prints each module's word count, why it failed (0: it did not),
;;;; and an FNV-1a hash of its words. With USSELOW-DIR bound, writes the
;;;; modules there for spirv-val (tests/isel/usseval.cmake).

(in-package :isel)

(defmacro low-nan-preserve ()
  (if (isa.vk:vk-limit isa.vk::shader-signed-zero-inf-nan-preserve-float32) 1 0))

(defun low-compile-code (addr count fragment)
  (declare (type u32 addr count fragment))
  (when (= (ussegrv-code-graph *gs-iface* addr count fragment) 0) (return-from low-compile-code 0))
  (setq *gs-use-iface* 1 *gs-harness* 1 *gs-sb-set* 2 *gs-sb-base* 0 *gs-sb-readonly* 0
        *gs-nan-preserve* (low-nan-preserve) *gs-denorm-preserve* 0)
  (grvspv-compile-stage (if (= fragment 1) (gfx-code shade-stage fragment) (gfx-code shade-stage vertex))))

(defun low-compile-gxp (addr stage key)
  (declare (type u32 addr stage) (type usse-shade-key key))
  (when (= (ussegrv-translate-graph *gs-iface* addr stage key) 0) (return-from low-compile-gxp 0))
  (setq *gs-use-iface* 1 *gs-harness* 0 *gs-sb-set* 1 *gs-sb-base* 0 *gs-sb-readonly* 1
        *gs-nan-preserve* (low-nan-preserve) *gs-denorm-preserve* 0)
  (grvspv-compile-stage stage))

(defun low-report (name n)
  (declare (type u32 n))
  (let ((h #xCBF29CE484222325))
    (declare (type (unsigned-byte 64) h))
    (dotimes (i n) (setq h (wrap 64 (* (logxor h (aref *gs-words* i)) #x100000001B3))))
    (host-write-string name)
    (host-write-string " words ")
    (host-write-dec n)
    (host-write-string " why ")
    (host-write-dec *ug-why*)
    (host-write-string " hash ")
    (host-write-hex h 16)
    (host-newline)
    (low-save name n)))

(declaim (notinline low-save))
(defun low-save (name n) (declare (ignore name n)) nil)

(define-entry main "main" ()
  (dotimes (i 26) (mem-write 32 (+ #x10000 (* 4 i)) (aref *low-harness* i) :le))
  (dotimes (i 224)
    (mem-write 32 (+ #x20000 (* 4 i)) (aref *low-vgxp* i) :le)
    (mem-write 32 (+ #x30000 (* 4 i)) (aref *low-fgxp* i) :le))
  (low-report "harness" (low-compile-code #x10000 13 0))
  (let* ((key *low-key*)
         (vn (low-compile-gxp #x20000 (gfx-code shade-stage vertex) key))
         (vin (sif-in-used *gs-iface*))
         (vout (sif-out-used *gs-iface*)))
    (declare (type u32 vn vin vout))
    (low-report "vertex" vn)
    (low-report "fragment" (low-compile-gxp #x30000 (gfx-code shade-stage fragment) key))
    (let ((cn (low-compile-gxp #x30000 (gfx-code shade-stage vertex) key)))
      (declare (type u32 cn))
      (host-write-string "stage-check: vertex words ")
      (host-write-dec vn)
      (host-write-string ", fragment as vertex words ")
      (host-write-dec cn)
      (host-write-string " why ")
      (host-write-dec *ug-why*)
      (host-write-string "; inputs ")
      (host-write-hex vin 8)
      (host-write-string " outputs ")
      (host-write-hex vout 8)
      (host-newline))))

#-ctil (main)
