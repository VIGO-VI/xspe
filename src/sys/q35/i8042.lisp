;;;; i8042.lisp - the glue of the i8042 with its PS/2 keyboard and mouse (src/dev/ps2): ports 60h, 64h, IRQ 1 and 12.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Replaces the stub ps2.lisp (README.md, "Legacy I/O ports"). After each
;;;; access the controller's lines go to ISA IRQ 1 and 12, its output port's
;;;; A20 to the memory map, its reset request to the CPU. Once a frame
;;;; (I8042-FRAME, from main.lisp) the host's pad 0 and pointer feed the
;;;; keyboard and mouse (src/dev/ps2's KBC-PAD: cross is Enter, the D-pad
;;;; the arrows, ...), the pointer over the picture's size.

(in-package :sys.q35)

(declaim (type dev.ps2:kbc *kbc*) (type u32 *kbc-lines*))
(defparameter *kbc* (dev.ps2:make-kbc))
(defparameter *kbc-lines* 0)

(define-q35-ports i8042 (#x60 #x60) (#x64 #x64))
(define-q35-reset i8042)

(defun i8042-sync ()
  "the lines, A20 and the reset request after the controller changed"
  (let ((l (dev.ps2:kbc-lines *kbc*)))
    (declare (type u32 l))
    (unless (= l *kbc-lines*)
      (unless (= (logand (logxor l *kbc-lines*) 1) 0) (q35-isa-irq 1 (logand l 1)))
      (unless (= (logand (logxor l *kbc-lines*) 2) 0) (q35-isa-irq 12 (ash l -1)))
      (setq *kbc-lines* l)))
  (let ((m (if (= (dev.ps2:kbc-a20 *kbc*) 1) #xFFFFFFFF #xFFEFFFFF)))
    (declare (type u32 m))
    (unless (= m *a20-mask*) (setq *a20-mask* m) (map-changed)))
  (when (= (dev.ps2:kbc-reset-request *kbc*) 1)
    (dev.ps2:kbc-reset-taken *kbc*)
    (setq *reset-req* 1))
  nil)

(defun i8042-port-read (port size)
  (declare (type u32 port size) (ignorable size))
  (prog1 (dev.ps2:kbc-read *kbc* port) (i8042-sync)))

(defun i8042-port-write (port size v)
  (declare (type u32 port size v) (ignorable size))
  (dev.ps2:kbc-write *kbc* port (logand v #xFF))
  (i8042-sync)
  nil)

(defun i8042-reset ()
  (dev.ps2:kbc-reset *kbc*)
  (setq *kbc-lines* 0)
  nil)

(defun i8042-frame ()
  "the host's pad 0 and pointer to the keyboard and mouse"
  (let ((s (q35-picture-size)))
    (declare (type u32 s))
    (dev.ps2:kbc-pad *kbc* (wrap 32 (logand (host-pad-state 0) #xFFFF)) (host-pointer 0)
                     (max 1 (logand s #xFFFF)) (max 1 (ash s -16))))
  (i8042-sync)
  nil)
