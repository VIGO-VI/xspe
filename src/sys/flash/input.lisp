;;;; input.lisp - the host's keyboard and mouse as the player's, one time in each frame.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A key has the Windows virtual key as its code. The mouse is host-pointer: panel 0 is its left button, and
;;;; panel 5 its place with no button. A press and a release inside one frame are one state, so a click takes
;;;; two frames.

(in-package :sys.flash)

(defun input-place (at size)
  "the host's place AT, 0 to 65535, as a pixel of SIZE"
  (declare (type u32 at size))
  (floor (* at size) 65536))

(defun input-frame ()
  "give the movie the keys and the mouse of this frame"
  (loop
    (let ((e (host-key-event)))
      (declare (type u32 e))
      (when (= e 0) (return))
      (let ((code (hid-vk e)))
        (declare (type u32 code))
        (when (/= code 0)
          (setq *key-char* (hid-us-char e))
          (if (logbitp 16 e) (flash-key-down code) (flash-key-up code))))))
  (let* ((left (host-pointer 0)) (down (b2i (logbitp 32 left))) (p (if (= down 1) left (host-pointer 5))))
    (declare (type u64 left p) (type u32 down))
    (when (logbitp 32 p)
      (let ((x (input-place (wrap 32 (logand (ash p -16) #xffff)) *fb-w*))
            (y (input-place (wrap 32 (logand p #xffff)) *fb-h*)))
        (declare (type u32 x y))
        (cond ((or (/= x *ptr-x*) (/= y *ptr-y*) (= *ptr-seen* 0))
               (setq *ptr-seen* 1)
               (flash-pointer-move x y))
              ;; what is under a mouse at rest can change
              (t (hle-avm2-input-pointer 3 x y)))))
    (when (/= down *ptr-down*)
      (if (= down 1) (flash-pointer-down) (flash-pointer-up))))
  nil)
