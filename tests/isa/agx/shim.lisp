;;;; shim.lisp - the AGX guest's entries for the test library agxshim (tests/isa/agx/agxshim.c): Mesa's Asahi driver's requests in, the counts out.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Lowered with ctil --emit and the resolute agxshim (agxshim.h): drm-shim's buffers are the host's
;;;; (vm.lisp's host functions), the program's memory is the process's.

(in-package :isa.agx)

(define-entry agx-shim-ioctl "agx_ioctl" (nr arg)
  (declare (type (unsigned-byte 32) nr) (type (unsigned-byte 64) arg))
  (agx-dev-ioctl nr arg))

(define-entry agx-shim-reset "agx_reset" ()
  (agx-dev-reset)
  0)

;; the counts by number: what the library prints at its end
(define-entry agx-shim-count "agx_count" (k)
  (declare (type (unsigned-byte 32) k))
  (cond ((= k 0) *agx-submits*) ((= k 1) *agx-computes*) ((= k 2) *agx-launches*) ((= k 3) *agx-groups-run*)
        ((= k 4) *agx-steps*) ((= k 5) *agx-refusal*) ((= k 6) *agx-refusal-arg*) ((= k 7) *agx-cdm-refusal*)
        ((= k 8) *agx-cdm-refusal-arg*) ((= k 9) *agx-faults*) ((= k 10) *agx-fault-va*) ((= k 11) *agx-refused-cmds*)
        ((= k 12) *agx-bad-requests*) ((= k 13) *agx-refusals*)
        (t 0)))
