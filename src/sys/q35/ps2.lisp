;;;; ps2.lisp - a stub of the i8042 keyboard controller at 60h and 64h: the controller's commands, no keyboard or mouse.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A placeholder until the i8042 with its devices is written (README.md,
;;;; "Legacy I/O ports": its glue replaces this file). The controller's
;;;; commands of [I8042] (the IBM PC AT's 8042 interface as OSDev's
;;;; "8042 PS/2 Controller" page lists it *unverified*): 20h read and 60h
;;;; write the configuration byte, AAh self test (55h), ABh and A9h test the
;;;; ports (00h), A7h/A8h and ADh/AEh disable and enable them, D0h and D1h
;;;; read and write the output port (bit 1 A20, bit 0 0 resets), FEh
;;;; pulses the reset line. A byte for a device (60h, D2h-D4h) gets no
;;;; answer: no device is attached.

(in-package :sys.q35)

(declaim (type u32 *kbc-out* *kbc-full* *kbc-config* *kbc-next*))
(defparameter *kbc-out* 0)       ; the output buffer
(defparameter *kbc-full* 0)      ; 1: OBF
(defparameter *kbc-config* #x45) ; the configuration byte at reset *unverified*
(defparameter *kbc-next* 0)      ; the command whose data byte the next 60h write is (60h, D1h, ...), 0 none

(define-q35-ports i8042 (#x60 #x60) (#x64 #x64))
(define-q35-reset i8042)

(defun kbc-put (v) (declare (type u32 v)) (setq *kbc-out* (logand v #xFF) *kbc-full* 1) nil)

(defun i8042-port-read (port size)
  (declare (type u32 port size) (ignorable size))
  (if (= port #x60)
      (prog1 *kbc-out* (setq *kbc-full* 0))
      ;; status: OBF, the system flag (set: the self test passed), command/data
      (logior *kbc-full* 4 (if (/= *kbc-next* 0) 8 0))))

(defun i8042-port-write (port size v)
  (declare (type u32 port size v) (ignorable size))
  (let ((b (logand v #xFF)))
    (declare (type u32 b))
    (if (= port #x64)
        (case b
          (#x20 (kbc-put *kbc-config*))
          (#xAA (kbc-put #x55))
          ((#xAB #xA9) (kbc-put 0))
          (#xD0 (kbc-put (if (= *a20-mask* #xFFFFFFFF) 3 1)))
          ((#x60 #xD1 #xD2 #xD3 #xD4) (setq *kbc-next* b))
          (#xFE (setq *reset-req* 1))
          (otherwise nil))
        (progn
          (case *kbc-next*
            (#x60 (setq *kbc-config* b))
            (#xD1 (let ((m (if (logbitp 1 b) #xFFFFFFFF #xFFEFFFFF)))
                    (declare (type u32 m))
                    (unless (= m *a20-mask*) (setq *a20-mask* m) (map-changed))
                    (unless (logbitp 0 b) (setq *reset-req* 1))))
            (#xD2 (kbc-put b))
            (otherwise nil))
          (setq *kbc-next* 0))))
  nil)

(defun i8042-reset ()
  (setq *kbc-out* 0 *kbc-full* 0 *kbc-config* #x45 *kbc-next* 0)
  nil)
