;;;; swfavm1.lisp - isolated AVM1 VMs for nested SWFs loaded by an AVM2 Loader.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

;; active nested SWF timelines, at most one per loaded content wrapper
(defconstant +hle-swf-max+ 64)
;; Four nested AVM1 VMs, each with its own 64 MiB guest heap arena.  The single
;; guest AVM1 CPU struct and the AVM1 HLE globals, key/timer tables and
;; text-field flags are snapshotted before a nested render and restored after.
(defconstant +hle-swf-avm1-vm-max+ 4)
(defconstant +hle-swf-avm1-sv-slots+ 5)
(defconstant +hle-swf-avm1-root-sv+ 4)
(defconstant +hle-swf-avm1-arena+ #x30000000)
(defconstant +hle-swf-avm1-stride+ #x04000000)

(defparameter *hle-swf-avm1-used*
  (make-array +hle-swf-avm1-vm-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-avm1-vm-slot*
  (make-array +hle-swf-max+ :element-type '(unsigned-byte 8) :initial-element +hle-swf-avm1-vm-max+))
(defparameter *hle-swf-avm1-root*
  (make-array +hle-swf-avm1-vm-max+ :element-type '(unsigned-byte 32) :initial-element 0))

(defparameter *hle-swf-avm1-sv-glob*
  (make-array (* +hle-swf-avm1-sv-slots+ 43) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tf-flag*
  (make-array (* +hle-swf-avm1-sv-slots+ +mv-max+) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tf-path*
  (make-array (* +hle-swf-avm1-sv-slots+ +mv-max+) :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *hle-swf-avm1-sv-keys*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tmu*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tmf*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tmi*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-swf-avm1-sv-tmd*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 32) :initial-element 0))

(defparameter *hle-swf-avm1-sv-tags*
  (make-array (* +hle-swf-avm1-sv-slots+ 65536) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-avm1-sv-vals*
  (make-array (* +hle-swf-avm1-sv-slots+ 65536) :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *hle-swf-avm1-sv-rtags*
  (make-array (* +hle-swf-avm1-sv-slots+ 65536) :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *hle-swf-avm1-sv-rvals*
  (make-array (* +hle-swf-avm1-sv-slots+ 65536) :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *hle-swf-avm1-sv-scalar*
  (make-array (* +hle-swf-avm1-sv-slots+ 32) :element-type '(unsigned-byte 64) :initial-element 0))

(defun hle-swf-avm1-clear-slot (sv)
  "clear the saved HLE globals of snapshot slot SV"
  (declare (type u32 sv))
  (let ((o (* sv 43))
        (oa (* sv +mv-max+))
        (k (* sv 32))
        (i 0))
    (declare (type u32 o oa k i))
    (loop while (< i 43) do
      (setf (aref *hle-swf-avm1-sv-glob* (+ o i)) 0)
      (setq i (+ i 1)))
    (setq i 0)
    (loop while (< i +mv-max+) do
      (setf (aref *hle-swf-avm1-sv-tf-flag* (+ oa i)) 0
            (aref *hle-swf-avm1-sv-tf-path* (+ oa i)) 0)
      (setq i (+ i 1)))
    (setq i 0)
    (loop while (< i 32) do
      (setf (aref *hle-swf-avm1-sv-keys* (+ k i)) 0
            (aref *hle-swf-avm1-sv-tmu* (+ k i)) 0
            (aref *hle-swf-avm1-sv-tmf* (+ k i)) 0
            (aref *hle-swf-avm1-sv-tmi* (+ k i)) 0
            (aref *hle-swf-avm1-sv-tmd* (+ k i)) 0)
      (setq i (+ i 1))))
  nil)

(defun hle-swf-avm1-store-globals (sv)
  "save the current AVM1 HLE globals and per-movie tables into snapshot slot SV"
  (declare (type u32 sv))
  (let ((o (* sv 43))
        (oa (* sv +mv-max+))
        (k (* sv 32))
        (i 0))
    (declare (type u32 o oa k i))
    (setf (aref *hle-swf-avm1-sv-glob* (+ o 0)) (wrap 32 *avm1-math-obj*)
          (aref *hle-swf-avm1-sv-glob* (+ o 1)) (wrap 32 *avm1-shared-obj*)
          (aref *hle-swf-avm1-sv-glob* (+ o 2)) (wrap 32 *avm1-movieclip-proto*)
          (aref *hle-swf-avm1-sv-glob* (+ o 3)) (wrap 32 *avm1-object-proto*)
          (aref *hle-swf-avm1-sv-glob* (+ o 4)) (wrap 32 *hle-onenter-str*)
          (aref *hle-swf-avm1-sv-glob* (+ o 5)) (wrap 32 *avm1-key-text*)
          (aref *hle-swf-avm1-sv-glob* (+ o 6)) (wrap 32 *avm1-key-textcolor*)
          (aref *hle-swf-avm1-sv-glob* (+ o 7)) (wrap 32 *avm1-key-visible*)
          (aref *hle-swf-avm1-sv-glob* (+ o 8)) (wrap 32 *avm1-key-x*)
          (aref *hle-swf-avm1-sv-glob* (+ o 9)) (wrap 32 *avm1-key-y*)
          (aref *hle-swf-avm1-sv-glob* (+ o 10)) (wrap 32 *avm1-key-xscale*)
          (aref *hle-swf-avm1-sv-glob* (+ o 11)) (wrap 32 *avm1-key-yscale*)
          (aref *hle-swf-avm1-sv-glob* (+ o 12)) (wrap 32 *avm1-key-fontsize*)
          (aref *hle-swf-avm1-sv-glob* (+ o 13)) (wrap 32 *avm1-key-variable*)
          (aref *hle-swf-avm1-sv-glob* (+ o 14)) (wrap 32 *avm1-key-position*)
          (aref *hle-swf-avm1-sv-glob* (+ o 15)) (wrap 32 *avm1-key-duration*)
          (aref *hle-swf-avm1-sv-glob* (+ o 16)) (wrap 32 *avm1-key-onsoundcomplete*)
          (aref *hle-swf-avm1-sv-glob* (+ o 17)) (wrap 32 *key-obj*)
          (aref *hle-swf-avm1-sv-glob* (+ o 18)) (wrap 32 *key-str-down*)
          (aref *hle-swf-avm1-sv-glob* (+ o 19)) (wrap 32 *key-str-up*)
          (aref *hle-swf-avm1-sv-glob* (+ o 20)) (wrap 32 *key-block-down*)
          (aref *hle-swf-avm1-sv-glob* (+ o 21)) (wrap 32 *key-block-up*)
          (aref *hle-swf-avm1-sv-glob* (+ o 22)) (wrap 32 *key-n*)
          (aref *hle-swf-avm1-sv-glob* (+ o 23)) (wrap 32 *hle-tf-wx*)
          (aref *hle-swf-avm1-sv-glob* (+ o 24)) (wrap 32 *hle-tf-wy*)
          (aref *hle-swf-avm1-sv-glob* (+ o 25)) (wrap 32 *hle-tf-sx*)
          (aref *hle-swf-avm1-sv-glob* (+ o 26)) (wrap 32 *hle-tf-sy*)
          (aref *hle-swf-avm1-sv-glob* (+ o 27)) (wrap 32 *hle-tf-vis*)
          (aref *hle-swf-avm1-sv-glob* (+ o 28)) (wrap 32 *hle-edit-text-ea*)
          (aref *hle-swf-avm1-sv-glob* (+ o 29)) (wrap 32 *hle-edit-text-len*)
          (aref *hle-swf-avm1-sv-glob* (+ o 30)) (wrap 32 *timer-clock*)
          (aref *hle-swf-avm1-sv-glob* (+ o 31)) (wrap 32 *rt-stop*)
          (aref *hle-swf-avm1-sv-glob* (+ o 32)) (wrap 32 *rt-arg*)
          (aref *hle-swf-avm1-sv-glob* (+ o 33)) (wrap 32 *rt-name-ea*)
          (aref *hle-swf-avm1-sv-glob* (+ o 34)) (wrap 32 *rt-name-len*)
          (aref *hle-swf-avm1-sv-glob* (+ o 35)) (wrap 32 *math-rand*)
          (aref *hle-swf-avm1-sv-glob* (+ o 36)) (wrap 32 *avm1-key-background*)
          (aref *hle-swf-avm1-sv-glob* (+ o 37)) (wrap 32 *avm1-key-border*)
          (aref *hle-swf-avm1-sv-glob* (+ o 38)) (wrap 32 *avm1-key-bgcolor*)
          (aref *hle-swf-avm1-sv-glob* (+ o 39)) (wrap 32 *avm1-key-bordercolor*)
          (aref *hle-swf-avm1-sv-glob* (+ o 40)) (wrap 32 *avm1-key-wordwrap*)
          (aref *hle-swf-avm1-sv-glob* (+ o 41)) (wrap 32 *avm1-key-alpha*)
          (aref *hle-swf-avm1-sv-glob* (+ o 42)) (wrap 32 *hle-tf-alpha*))
    (loop while (< i +mv-max+) do
      (setf (aref *hle-swf-avm1-sv-tf-flag* (+ oa i)) (aref *avm1-tf-flag* i)
            (aref *hle-swf-avm1-sv-tf-path* (+ oa i)) (aref *hle-tf-path* i))
      (setq i (+ i 1)))
    (setq i 0)
    (loop while (< i 32) do
      (setf (aref *hle-swf-avm1-sv-keys* (+ k i)) (aref *key-listeners* i)
            (aref *hle-swf-avm1-sv-tmu* (+ k i)) (aref *timer-used* i)
            (aref *hle-swf-avm1-sv-tmf* (+ k i)) (aref *timer-fn* i)
            (aref *hle-swf-avm1-sv-tmi* (+ k i)) (aref *timer-int* i)
            (aref *hle-swf-avm1-sv-tmd* (+ k i)) (aref *timer-due* i))
      (setq i (+ i 1))))
  nil)

(defun hle-swf-avm1-load-globals (sv)
  "restore the AVM1 HLE globals and per-movie tables from snapshot slot SV"
  (declare (type u32 sv))
  (let ((o (* sv 43))
        (oa (* sv +mv-max+))
        (k (* sv 32))
        (i 0))
    (declare (type u32 o oa k i))
    (setq *avm1-math-obj* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 0)))
          *avm1-shared-obj* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 1)))
          *avm1-movieclip-proto* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 2)))
          *avm1-object-proto* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 3)))
          *hle-onenter-str* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 4)))
          *avm1-key-text* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 5)))
          *avm1-key-textcolor* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 6)))
          *avm1-key-visible* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 7)))
          *avm1-key-x* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 8)))
          *avm1-key-y* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 9)))
          *avm1-key-xscale* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 10)))
          *avm1-key-yscale* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 11)))
          *avm1-key-fontsize* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 12)))
          *avm1-key-variable* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 13)))
          *avm1-key-position* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 14)))
          *avm1-key-duration* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 15)))
          *avm1-key-onsoundcomplete* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 16)))
          *key-obj* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 17)))
          *key-str-down* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 18)))
          *key-str-up* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 19)))
          *key-block-down* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 20)))
          *key-block-up* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 21)))
          *key-n* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 22)))
          *hle-tf-wx* (sext 32 (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 23))))
          *hle-tf-wy* (sext 32 (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 24))))
          *hle-tf-sx* (sext 32 (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 25))))
          *hle-tf-sy* (sext 32 (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 26))))
          *hle-tf-vis* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 27)))
          *hle-edit-text-ea* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 28)))
          *hle-edit-text-len* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 29)))
          *timer-clock* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 30)))
          *rt-stop* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 31)))
          *rt-arg* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 32)))
          *rt-name-ea* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 33)))
          *rt-name-len* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 34)))
          *math-rand* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 35)))
          *avm1-key-background* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 36)))
          *avm1-key-border* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 37)))
          *avm1-key-bgcolor* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 38)))
          *avm1-key-bordercolor* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 39)))
          *avm1-key-wordwrap* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 40)))
          *avm1-key-alpha* (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 41)))
          *hle-tf-alpha* (sext 32 (wrap 32 (aref *hle-swf-avm1-sv-glob* (+ o 42)))))
    (loop while (< i +mv-max+) do
      (setf (aref *avm1-tf-flag* i) (aref *hle-swf-avm1-sv-tf-flag* (+ oa i))
            (aref *hle-tf-path* i) (aref *hle-swf-avm1-sv-tf-path* (+ oa i)))
      (setq i (+ i 1)))
    (setq i 0)
    (loop while (< i 32) do
      (setf (aref *key-listeners* i) (aref *hle-swf-avm1-sv-keys* (+ k i))
            (aref *timer-used* i) (aref *hle-swf-avm1-sv-tmu* (+ k i))
            (aref *timer-fn* i) (aref *hle-swf-avm1-sv-tmf* (+ k i))
            (aref *timer-int* i) (aref *hle-swf-avm1-sv-tmi* (+ k i))
            (aref *timer-due* i) (aref *hle-swf-avm1-sv-tmd* (+ k i)))
      (setq i (+ i 1))))
  nil)

(defun hle-swf-avm1-store-cpu (sv)
  "snapshot the guest AVM1 CPU state into snapshot slot SV"
  (declare (type u32 sv))
  (let ((cpu *rt-avm1*)
        (o6 (* sv 65536))
        (os (* sv 32))
        (i 0))
    (declare (type isa.avm1:avm1 cpu) (type u32 o6 os i))
    (let ((sp (wrap 32 (isa.avm1:avm1-sp cpu)))
          (dep (wrap 32 (isa.avm1:avm1-depth cpu))))
      (declare (type u32 sp dep))
      (setf (aref *hle-swf-avm1-sv-scalar* (+ os 0)) (wrap 64 (isa.avm1:avm1-sp cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 1)) (wrap 64 (isa.avm1:avm1-depth cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 2)) (wrap 64 (isa.avm1:avm1-pc cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 3)) (wrap 64 (isa.avm1:avm1-npc cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 4)) (wrap 64 (isa.avm1:avm1-cb cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 5)) (wrap 64 (isa.avm1:avm1-cend cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 6)) (wrap 64 (isa.avm1:avm1-cp cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 7)) (wrap 64 (isa.avm1:avm1-cplen cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 8)) (wrap 64 (isa.avm1:avm1-globals cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 9)) (wrap 64 (isa.avm1:avm1-swfver cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 10)) (wrap 64 (isa.avm1:avm1-exc cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 11)) (wrap 64 (isa.avm1:avm1-xarg cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 12)) (wrap 64 (isa.avm1:avm1-halt cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 13)) (wrap 64 (isa.avm1:avm1-wdepth cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 14)) (wrap 64 (isa.avm1:avm1-tdepth cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 15)) (wrap 64 (isa.avm1:avm1-xtag cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 16)) (wrap 64 (isa.avm1:avm1-xval cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 17)) (wrap 64 (isa.avm1:avm1-heap cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 18)) (wrap 64 (isa.avm1:avm1-hend cpu))
            (aref *hle-swf-avm1-sv-scalar* (+ os 19)) (wrap 64 (isa.avm1:avm1-scope cpu)))
      (loop while (< i sp) do
        (setf (aref *hle-swf-avm1-sv-tags* (+ o6 i)) (aref (isa.avm1:avm1-tags cpu) i)
              (aref *hle-swf-avm1-sv-vals* (+ o6 i)) (aref (isa.avm1:avm1-vals cpu) i))
        (setq i (+ i 1)))
      (let ((rn (if (>= dep 256) 65536 (* (+ dep 1) 256))))
        (declare (type u32 rn))
        (setq i 0)
        (loop while (< i rn) do
          (setf (aref *hle-swf-avm1-sv-rtags* (+ o6 i)) (aref (isa.avm1:avm1-rtags cpu) i)
                (aref *hle-swf-avm1-sv-rvals* (+ o6 i)) (aref (isa.avm1:avm1-rvals cpu) i))
          (setq i (+ i 1))))))
  nil)

(defun hle-swf-avm1-load-cpu (sv)
  "restore the guest AVM1 CPU state from snapshot slot SV"
  (declare (type u32 sv))
  (let ((cpu *rt-avm1*)
        (o6 (* sv 65536))
        (os (* sv 32))
        (i 0))
    (declare (type isa.avm1:avm1 cpu) (type u32 o6 os i))
    (let ((sp (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 0))))
          (dep (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 1)))))
      (declare (type u32 sp dep))
      (loop while (< i sp) do
        (setf (aref (isa.avm1:avm1-tags cpu) i) (aref *hle-swf-avm1-sv-tags* (+ o6 i))
              (aref (isa.avm1:avm1-vals cpu) i) (aref *hle-swf-avm1-sv-vals* (+ o6 i)))
        (setq i (+ i 1)))
      (let ((rn (if (>= dep 256) 65536 (* (+ dep 1) 256))))
        (declare (type u32 rn))
        (setq i 0)
        (loop while (< i rn) do
          (setf (aref (isa.avm1:avm1-rtags cpu) i) (aref *hle-swf-avm1-sv-rtags* (+ o6 i))
                (aref (isa.avm1:avm1-rvals cpu) i) (aref *hle-swf-avm1-sv-rvals* (+ o6 i)))
          (setq i (+ i 1))))
      (setf (isa.avm1:avm1-sp cpu) (wrap 16 (aref *hle-swf-avm1-sv-scalar* (+ os 0)))
            (isa.avm1:avm1-depth cpu) (wrap 16 (aref *hle-swf-avm1-sv-scalar* (+ os 1)))
            (isa.avm1:avm1-pc cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 2)))
            (isa.avm1:avm1-npc cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 3)))
            (isa.avm1:avm1-cb cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 4)))
            (isa.avm1:avm1-cend cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 5)))
            (isa.avm1:avm1-cp cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 6)))
            (isa.avm1:avm1-cplen cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 7)))
            (isa.avm1:avm1-globals cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 8)))
            (isa.avm1:avm1-swfver cpu) (wrap 8 (aref *hle-swf-avm1-sv-scalar* (+ os 9)))
            (isa.avm1:avm1-exc cpu) (wrap 8 (aref *hle-swf-avm1-sv-scalar* (+ os 10)))
            (isa.avm1:avm1-xarg cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 11)))
            (isa.avm1:avm1-halt cpu) (wrap 8 (aref *hle-swf-avm1-sv-scalar* (+ os 12)))
            (isa.avm1:avm1-wdepth cpu) (wrap 16 (aref *hle-swf-avm1-sv-scalar* (+ os 13)))
            (isa.avm1:avm1-tdepth cpu) (wrap 16 (aref *hle-swf-avm1-sv-scalar* (+ os 14)))
            (isa.avm1:avm1-xtag cpu) (wrap 8 (aref *hle-swf-avm1-sv-scalar* (+ os 15)))
            (isa.avm1:avm1-xval cpu) (wrap 64 (aref *hle-swf-avm1-sv-scalar* (+ os 16)))
            (isa.avm1:avm1-heap cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 17)))
            (isa.avm1:avm1-hend cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 18)))
            (isa.avm1:avm1-scope cpu) (wrap 32 (aref *hle-swf-avm1-sv-scalar* (+ os 19))))))
  nil)

(defun hle-swf-avm1-reset-cpu (vm ix)
  "initialize the guest AVM1 CPU struct as nested AVM1 VM VM for the SWF at IX"
  (declare (type u32 vm ix))
  (let ((cpu *rt-avm1*)
        (i 0))
    (declare (type isa.avm1:avm1 cpu) (type u32 i))
    (loop while (< i 256) do
      (setf (aref (isa.avm1:avm1-rtags cpu) i) 0
            (aref (isa.avm1:avm1-rvals cpu) i) 0)
      (setq i (+ i 1))))
  (let ((cpu *rt-avm1*)
        (base (wrap 32 (+ +hle-swf-avm1-arena+ (* vm +hle-swf-avm1-stride+)))))
    (declare (type isa.avm1:avm1 cpu) (type u32 base))
    (setf (isa.avm1:avm1-sp cpu) 0
          (isa.avm1:avm1-depth cpu) 0
          (isa.avm1:avm1-pc cpu) 0
          (isa.avm1:avm1-npc cpu) 0
          (isa.avm1:avm1-cb cpu) 0
          (isa.avm1:avm1-cend cpu) 0
          (isa.avm1:avm1-cp cpu) 0
          (isa.avm1:avm1-cplen cpu) 0
          (isa.avm1:avm1-globals cpu) 0
          (isa.avm1:avm1-scope cpu) 0
          (isa.avm1:avm1-swfver cpu) (wrap 8 (mem-read 32 (+ ix swf-ix-ver)))
          (isa.avm1:avm1-heap cpu) base
          (isa.avm1:avm1-hend cpu) (wrap 32 (+ base +hle-swf-avm1-stride+))
          (isa.avm1:avm1-exc cpu) 0
          (isa.avm1:avm1-xarg cpu) 0
          (isa.avm1:avm1-halt cpu) isa.avm1:+halt-run+
          (isa.avm1:avm1-wdepth cpu) 0
          (isa.avm1:avm1-tdepth cpu) 0
          (isa.avm1:avm1-xtag cpu) 0
          (isa.avm1:avm1-xval cpu) 0))
  nil)

(defun hle-swf-avm1-vm-alloc ()
  "reserve a free nested AVM1 VM slot -> index, or +HLE-SWF-AVM1-VM-MAX+"
  (let ((k 0)
        (vm +hle-swf-avm1-vm-max+))
    (declare (type u32 k vm))
    (loop while (and (< k +hle-swf-avm1-vm-max+)
                     (= vm +hle-swf-avm1-vm-max+)) do
      (when (= (aref *hle-swf-avm1-used* k) 0) (setq vm k))
      (setq k (+ k 1)))
    (when (< vm +hle-swf-avm1-vm-max+)
      (setf (aref *hle-swf-avm1-used* vm) 1
            (aref *hle-swf-avm1-root* vm) 0))
    vm))

(defun hle-swf-avm1-swf-p (ix)
  "1 if the parsed nested SWF index IX has AVM1 action tags and no ABC code"
  (declare (type u32 ix))
  (if (or (> (mem-read 32 (+ ix swf-ix-abc-cnt)) 0)
          (= (mem-read 32 (+ ix swf-ix-avm1-cnt)) 0))
      0
      1))

(defun hle-swf-avm1-init-vm (vm ix)
  "create the globals, prototypes and root MovieClip of nested AVM1 VM VM"
  (declare (type u32 vm ix))
  (hle-swf-avm1-clear-slot vm)
  (hle-swf-avm1-load-globals vm)
  (dotimes (i 32) (setf (aref *timer-int* i) 1))
  (setq *hle-tf-sx* 100 *hle-tf-sy* 100 *hle-tf-vis* 1
        *rt-stop* +rt-ok+ *rt-arg* 0 *rt-name-ea* 0 *rt-name-len* 0
        *mv-cur-movie* 0 *math-rand* 305419896)
  (hle-swf-avm1-reset-cpu vm ix)
  (let ((cpu *rt-avm1*))
    (declare (type isa.avm1:avm1 cpu))
    (let ((g (isa.avm1:avm1-make-obj cpu 32)))
      (declare (type u32 g))
      (if (= g 0)
          (progn (stop +rt-no-heap+ 0) 0)
          (progn
            (setf (isa.avm1:avm1-globals cpu) g)
            (if (= (hle-avm1-start cpu) 1)
                (progn
                  (setf (aref *hle-swf-avm1-root* vm)
                        (wrap 32 (aref *mv-obj* 0)))
                  (hle-swf-avm1-store-cpu vm)
                  (hle-swf-avm1-store-globals vm)
                  1)
                0))))))

(defun hle-swf-avm1-render (slot vm ix target newframe)
  "run nested AVM1 VM VM for 1-based frame TARGET, render it and restore the root VM"
  (declare (type u32 slot vm ix target) (type u8 newframe))
  (hle-swf-avm1-store-cpu +hle-swf-avm1-root-sv+)
  (hle-swf-avm1-store-globals +hle-swf-avm1-root-sv+)
  (let ((old-vm *rt-vm*)
        (old-playing (if (= (aref *hle-swf-initdone* slot) 0)
                         1
                         (wrap 32 (aref *hle-swf-playing* slot))))
        (ok 0))
    (declare (type u32 old-vm old-playing ok))
    (setq *rt-vm* +vm-avm1+
          *mv-cur-movie* 0)
    (if (= (aref *hle-swf-initdone* slot) 0)
        (setq ok (wrap 32 (hle-swf-avm1-init-vm vm ix)))
        (progn
          (hle-swf-avm1-load-cpu vm)
          (hle-swf-avm1-load-globals vm)
          (setf (aref *mv-obj* 0) (wrap 32 (aref *hle-swf-avm1-root* vm)))
          (setq ok 1)))
    (when (and (= ok 1) (> target 0))
      (let ((f 1))
        (declare (type u32 f))
        (loop while (<= f target) do
          (setq *hle-swf-avm1-skip*
                (if (and (= f target) (= newframe 1)) 0 1))
          (movie-step 0 0)
          (setq f (+ f 1)))
        (setq *hle-swf-avm1-skip* 0)
        (when (and (= (aref *hle-swf-initdone* slot) 1)
                   (= newframe 0))
          (setf (aref *mv-playing* 0) (wrap 8 old-playing)))
        (hle-movie-tick *rt-avm1*)
        (let ((af (wrap 32 (aref *mv-frame* 0)))
              (pl (if (= (wrap 32 (aref *mv-playing* 0)) 1) 1 0)))
          (declare (type u32 af pl))
          (when (and (> af 0) (<= af (wrap 32 (aref *hle-swf-total* slot))))
            (setf (aref *hle-swf-frame* slot) af))
          (setf (aref *hle-swf-playing* slot) pl
                (aref *hle-swf-initdone* slot) 1))))
    (movie-render)
    (hle-swf-avm1-store-cpu vm)
    (hle-swf-avm1-store-globals vm)
    (setq *rt-vm* old-vm)
    (hle-swf-avm1-load-cpu +hle-swf-avm1-root-sv+)
    (hle-swf-avm1-load-globals +hle-swf-avm1-root-sv+))
  nil)
