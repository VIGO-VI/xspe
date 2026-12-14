;;;; refusal.lisp - a host with no GXM pair says so, once, and counts it (vita_refusal).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A build whose GPU host has no GXM pair still loads (src/isel/files.cmake), and it must not
;;;; draw nothing in silence (src/isel/gxmpair.lisp): each draw is counted as skipped with reason 9,
;;;; and the first says so once. The counters are set only while the presenter is open, so this
;;;; runs live on the Metal device.

(in-package :present)

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    ;; two draws: the line is said once, and both are counted
    (gxmpair:present-vita-draw nil)
    (gxmpair:present-vita-draw nil)
    (host-write-string "draws ") (host-write-udec gxmpair:*vita-draws*)
    (host-write-string " skips ") (host-write-udec gxmpair:*vita-skips*)
    (host-write-string " why ") (host-write-udec gxmpair:*vita-why*)
    (host-write-string " no-pair ") (host-write-udec (aref gxmpair:*vita-why-count* 9))
    (host-newline)
    (present-close)
    (unless (and (= gxmpair:*vita-skips* 2) (= gxmpair:*vita-why* 9)
                 (= (aref gxmpair:*vita-why-count* 9) 2))
      (host-write-string "FAIL: the refusal did not count with reason 9") (host-newline)
      (return-from main 1)))
  0)
