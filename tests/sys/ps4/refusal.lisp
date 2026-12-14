;;;; refusal.lisp - a host with no PM4 pair says so, once, and counts it (ps4_refusal).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A build whose GPU host has no PM4 pair still loads (src/isel/files.cmake), and it must not draw
;;;; nothing in silence (src/isel/pm4pair.lisp): each draw is counted as skipped with reason 8, and
;;;; the first of each kind says so once. The counters are set only while the presenter is open, so
;;;; this runs live on the Metal device.

(in-package :present)

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    ;; two draws and one dispatch: each kind says its line once, and every one is counted
    (pm4pair:present-ps4-draw nil)
    (pm4pair:present-ps4-draw nil)
    (pm4pair:present-ps4-dispatch nil)
    (host-write-string "draws ") (host-write-udec pm4pair:*ps4-draws*)
    (host-write-string " skips ") (host-write-udec pm4pair:*ps4-skips*)
    (host-write-string " why ") (host-write-udec pm4pair:*ps4-why*)
    (host-write-string " dskips ") (host-write-udec pm4pair:*ps4-dispatch-skips*)
    (host-write-string " dwhy ") (host-write-udec pm4pair:*ps4-dispatch-why*)
    (host-newline)
    (present-close)
    (unless (and (= pm4pair:*ps4-skips* 2) (= pm4pair:*ps4-why* 8)
                 (= pm4pair:*ps4-dispatch-skips* 1) (= pm4pair:*ps4-dispatch-why* 8))
      (host-write-string "FAIL: the refusal did not count with reason 8") (host-newline)
      (return-from main 1)))
  0)
