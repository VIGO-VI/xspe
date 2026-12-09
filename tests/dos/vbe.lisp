;;;; vbe.lisp - the dos resolute's screen (dosscr.c): a picture stored straight into the VBE linear framebuffer.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tests/dos/tests.cmake runs it in 86Box with the Bochs VBE card, built with CTIL_DOS_VBE: once with one screen
;;;; (a picture of 200 x 150), once as a machine of two (the DS's 256 x 192 over 256 x 192, CTIL_SCREEN_RECTS) whose
;;;; picture the resolute arranges in one framebuffer. Each pixel (X, Y) of the picture is X in red, Y in green and
;;;; X + 2Y in blue (the low 8 bits each). It says the picture is shown, waits 3 s (86Box writes its display then,
;;;; tests/dos/vbeshot.py compares it with the picture at the places the resolute said) and ends.
(defpackage :dosvbe (:use :cl :core :lib :run))
(in-package :dosvbe)

;; the screen resolute's primitives (src/present/vdhosts.lisp's, declared here without the presenter)
(defhost host-scr-open ((width u32) (height u32) (mode u32)) s32 (if (= mode 1) -2 0))
(defhost host-scr-begin ((width u32) (height u32)) nil nil)
(defhost host-scr-put ((i u32) (rgba u32)) nil nil)
(storeless-hosts host-scr-put)
(defhost host-scr-show ((width u32) (height u32)) s32 0)

(defun picture (w h)
  (declare (type u32 w h))
  (host-scr-begin w h)
  (dotimes (y h)
    (dotimes (x w)
      (host-scr-put (+ x (* y w))
                    (logior #xFF000000 (logand x #xFF) (ash (logand y #xFF) 8)
                            (ash (logand (+ x (* 2 y)) #xFF) 16)))))
  (host-scr-show w h))

(define-entry main "main" ()
  ;; an argument: the DS's picture, else the single screen's
  (let* ((two (if (= (host-arg-byte 0 0) -2) 0 1)) (w (if (= two 1) 256 200)) (h (if (= two 1) 384 150)))
    (declare (type u32 two w h))
    (unless (= (host-scr-open w h 1) 0)
      (host-write-string "vbe: no screen") (host-newline)
      (return-from main 1))
    (picture w h)
    (host-write-string "vbe: shown") (host-newline)
    (let ((t0 (host-real-usec)))
      (declare (type u64 t0))
      (loop while (< (- (host-real-usec) t0) 3000000)))
    (host-write-string "vbe: done") (host-newline)
    0))
