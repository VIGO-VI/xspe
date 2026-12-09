;;;; show.lisp - the 6612 console's two screens through the presenter.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded by the binary only (XSPE_MACHINE_MAIN), after the presenter. The
;;;; screens (console.lisp's *SCR*, 1040 by 512: the left screen, a gap, the
;;;; right) as a picture: a lit point green, the rest black. With --no-gpu
;;;; the presenter takes nothing; --dump-frames writes each frame as a PPM.

(in-package :sys.cyber)

(define-picture-show dsp-show (+ +scr-w+ (* 65536 +scr-h+)) (x y)
  (let ((v (aref *scr* (+ (* y +scr-w+) x))))
    (cond ((= v 2) #x60FF80FF)
          ((= v 1) #x30A040FF)
          (t #x000000FF))))
