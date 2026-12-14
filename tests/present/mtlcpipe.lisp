;;;; mtlcpipe.lisp - a Metal compute pipeline from a trivial AIR kernel (mtl_compute_pipe).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A compute module with no arguments and no body is the smallest thing a compute pipeline can
;;;; be made from. This device builds one from the reference kernel `xcrun metal` makes; a module
;;;; this emitter writes keeps the Metal compiler service alive only if its metadata is complete,
;;;; which is what this checks: `air.source_file_name` was the difference.

(in-package :present)

(defvar *cpipe-sh* (isa.air:make-air-shader) "made when the file loads: a struct is not made at run time")

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((sh *cpipe-sh*) (dev (pr-device *present*)) (len 0) (fn 0) (pipe 0))
      (declare (type isa.air:air-shader sh) (type u64 dev fn pipe) (type u32 len))
      (isa.air::ais-begin-compute sh)
      (setq len (isa.air::ais-finish sh))
      (when (/= len 0)
        (setq fn (present-mtl-program *present-arena* dev (gfx-code shade-stage compute) sh)))
      (when (/= fn 0)
        (setq pipe (host-mtlp-compute-pipeline fn)))
      ;; the AIR bitcode itself, 32 bytes a line, so a dump can be disassembled and compared with
      ;; the reference kernel the toolchain makes
      (when (/= len 0)
        (let* ((bc (isa.air::ash-bc sh)) (nb (isa.air::air-bc-length bc)) (p (isa.air::air-bc-bytes bc)))
          (host-write-string "air bytes ") (host-write-udec nb) (host-newline)
          (dotimes (i nb)
            (when (= (mod i 32) 0) (host-write-string "AIR ")) 
            (host-write-hex (aref p i) 2)
            (when (= (mod i 32) 31) (host-newline)))
          (unless (= (mod nb 32) 0) (host-newline))))
      (host-write-string "mtl compute pipe: len=") (host-write-udec len)
      (host-write-string " fn=") (host-write-udec (if (= fn 0) 0 1))
      (host-write-string " pipe=") (host-write-udec (if (= pipe 0) 0 1))
      (host-newline)
      (present-close)
      (unless (and (/= len 0) (/= fn 0) (/= pipe 0))
        (host-write-string "FAIL: no compute pipeline") (host-newline)
        (return-from main 1))))
  0)
