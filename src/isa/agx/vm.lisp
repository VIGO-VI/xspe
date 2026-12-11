;;;; vm.lisp - the AGX guest's memory: buffer objects the host keeps, and the GPU's virtual address space over them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A program's buffer (DRM_IOCTL_ASAHI_GEM_CREATE) is the host's memory, so that the program's own map of it
;;;; (GEM_MMAP_OFFSET, then mmap on the node) and the GPU see the same bytes: the guest reaches it only
;;;; through these host functions, by the buffer's handle and a byte offset.
;;;;
;;;;   (host-agx-bo-new size)          a new buffer of SIZE zero bytes: its handle (from 1), 0 when none is left
;;;;   (host-agx-bo-free handle)
;;;;   (host-agx-bo-size handle)       its size in bytes, 0 for no buffer
;;;;   (host-agx-bo-read32 handle off) (host-agx-bo-write32 handle off v)   a little-endian word at OFF (4-aligned)
;;;;   (host-agx-bo-mmap-offset handle)    the offset a program gives mmap for it
;;;;   (host-agx-user-read32 addr) (host-agx-user-write32 addr v)   the calling program's memory (an ioctl's
;;;;                                   struct and what its pointers point to), 4-aligned
;;;;
;;;; Evaluated, a buffer is a byte array of *AGX-BOS*, the program's memory core's reference argument block
;;;; (*DEV-ARG* at +DEV-ARG-BASE+, src/core/kmd.lisp), and a buffer's mmap offset its handle shifted left by 32:
;;;; DEV-REF-MAP gives that buffer's own array, so the raw host's map (drm.lisp) and the guest share bytes.
;;;; Lowered, the resolute owns them (tests/isa/agx/agxshim.c: drm-shim's buffers).
;;;;
;;;; The VMs (DRM_IOCTL_ASAHI_VM_BIND, [MESAAGX] asahi_drm.h): ranges of a buffer at a GPU address, each of a VM
;;;; (its id), in one table of +AGX-VM-MAX+ ranges searched from the last range hit; the reads, writes and binds
;;;; are those of the VM *AGX-VM-CUR* (the request's, or the queue's at a submit). A read or a write where no range is bound is a
;;;; fault: the read gives 0, the write is dropped, and the first fault's address is kept (*AGX-FAULT-VA*,
;;;; counted in *AGX-FAULTS*). UNVERIFIED: no run on Apple hardware.

(in-package :isa.agx)

;;; ---- the host's buffers (evaluated: byte arrays)

(defvar *agx-bos* nil "evaluated: ((handle . bytes) ...)")
(defvar *agx-bo-next* 0)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun agx-ref-bo (h) (or (cdr (assoc h *agx-bos*)) (error "the AGX guest has no buffer ~D" h)))
  (defun agx-ref-user-bytes (addr)
    (let ((off (- addr +dev-arg-base+)))
      (unless (<= 0 off (- (length *dev-arg*) 4))
        (error "the program's address #x~X is outside the reference argument block" addr))
      off)))

(defhost host-agx-bo-new ((size u64)) u32
  (let ((h (incf *agx-bo-next*)))
    (push (cons h (make-array size :element-type '(unsigned-byte 8) :initial-element 0)) *agx-bos*)
    h))
(defhost host-agx-bo-free ((h u32)) nil (setq *agx-bos* (remove h *agx-bos* :key #'car)) nil)
(defhost host-agx-bo-size ((h u32)) u64 (let ((b (cdr (assoc h *agx-bos*)))) (if b (length b) 0)))
(defhost host-agx-bo-read32 ((h u32) (off u64)) u32
  (let ((b (agx-ref-bo h)) (v 0)) (dotimes (i 4 v) (setq v (logior v (ash (aref b (+ off i)) (* 8 i)))))))
(defhost host-agx-bo-write32 ((h u32) (off u64) (v u32)) nil
  (let ((b (agx-ref-bo h))) (dotimes (i 4) (setf (aref b (+ off i)) (ldb (byte 8 (* 8 i)) v)))) nil)
(defhost host-agx-bo-mmap-offset ((h u32)) u64 (ash h 32))
(defhost host-agx-user-read32 ((addr u64)) u32 (dev-ref-get (agx-ref-user-bytes addr) 4))
(defhost host-agx-user-write32 ((addr u64) (v u32)) nil (dev-ref-set (agx-ref-user-bytes addr) 4 v) nil)

(defun agx-user-read64 (addr)
  (declare (type (unsigned-byte 64) addr))
  (logior (host-agx-user-read32 addr) (ash (the (unsigned-byte 64) (host-agx-user-read32 (wrap 64 (+ addr 4)))) 32)))

(defun agx-user-write64 (addr v)
  (declare (type (unsigned-byte 64) addr v))
  (host-agx-user-write32 addr (ldb (byte 32 0) v))
  (host-agx-user-write32 (wrap 64 (+ addr 4)) (ldb (byte 32 32) v)))

;;; ---- the VM

(defconstant +agx-vm-max+ 4096)
(declaim (type (simple-array (unsigned-byte 64) (4096)) *agx-vm-va* *agx-vm-end* *agx-vm-off*)
         (type (simple-array (unsigned-byte 32) (4096)) *agx-vm-bo* *agx-vm-of*)
         (type (unsigned-byte 32) *agx-vm-n* *agx-vm-last* *agx-faults* *agx-vm-cur*)
         (type (unsigned-byte 64) *agx-fault-va*))
(defvar *agx-vm-va* (make-array 4096 :element-type '(unsigned-byte 64) :initial-element 0))
(defvar *agx-vm-end* (make-array 4096 :element-type '(unsigned-byte 64) :initial-element 0))
(defvar *agx-vm-off* (make-array 4096 :element-type '(unsigned-byte 64) :initial-element 0))
(defvar *agx-vm-bo* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *agx-vm-of* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *agx-vm-cur* 0)
(defvar *agx-vm-n* 0)
(defvar *agx-vm-last* 0)
(defvar *agx-faults* 0)
(defvar *agx-fault-va* 0)

(defun agx-vm-reset ()
  (setq *agx-vm-n* 0 *agx-vm-last* 0 *agx-faults* 0 *agx-fault-va* 0 *agx-vm-cur* 0))

(defun agx-vm-take (i)
  "range I out of the table (the last range in its place)"
  (declare (type (unsigned-byte 32) i))
  (decf *agx-vm-n*)
  (setf (aref *agx-vm-va* i) (aref *agx-vm-va* *agx-vm-n*)
        (aref *agx-vm-end* i) (aref *agx-vm-end* *agx-vm-n*)
        (aref *agx-vm-off* i) (aref *agx-vm-off* *agx-vm-n*)
        (aref *agx-vm-bo* i) (aref *agx-vm-bo* *agx-vm-n*)
        (aref *agx-vm-of* i) (aref *agx-vm-of* *agx-vm-n*))
  (setq *agx-vm-last* 0))

(defun agx-vm-drop (vm)
  "every range of VM out"
  (declare (type (unsigned-byte 32) vm))
  (let ((i 0))
    (loop while (< i *agx-vm-n*)
          do (if (= (aref *agx-vm-of* i) vm) (agx-vm-take i) (incf i)))))

(defun agx-vm-unbind (va size)
  "take every range of the VM inside [VA, VA + SIZE) out: 0, or 1 when a range is only partly inside (refused)"
  (declare (type (unsigned-byte 64) va size))
  (let ((end (wrap 64 (+ va size))) (i 0) (partial 0))
    (loop while (< i *agx-vm-n*)
          do (let ((a (aref *agx-vm-va* i)) (e (aref *agx-vm-end* i)))
               (cond ((/= (aref *agx-vm-of* i) *agx-vm-cur*) (incf i))
                     ((and (>= a va) (<= e end)) (agx-vm-take i))
                     ((and (< a end) (> e va)) (setq partial 1) (incf i))
                     (t (incf i)))))
    partial))

(defun agx-vm-bind (va size bo off)
  "map SIZE bytes of buffer BO from OFF at VA (what was there before taken out): 0, or 1 when the table is full"
  (declare (type (unsigned-byte 64) va size off) (type (unsigned-byte 32) bo))
  (agx-vm-unbind va size)
  (if (>= *agx-vm-n* +agx-vm-max+)
      1
      (progn (setf (aref *agx-vm-va* *agx-vm-n*) va
                   (aref *agx-vm-end* *agx-vm-n*) (wrap 64 (+ va size))
                   (aref *agx-vm-off* *agx-vm-n*) off
                   (aref *agx-vm-bo* *agx-vm-n*) bo
                   (aref *agx-vm-of* *agx-vm-n*) *agx-vm-cur*)
             (incf *agx-vm-n*)
             0)))

(defun agx-vm-find (va)
  "the index of the range VA is in, or -1"
  (declare (type (unsigned-byte 64) va))
  (let ((l *agx-vm-last*))
    (if (and (< l *agx-vm-n*) (= (aref *agx-vm-of* l) *agx-vm-cur*) (>= va (aref *agx-vm-va* l))
             (< va (aref *agx-vm-end* l)))
        l
        (let ((found -1))
          (dotimes (i *agx-vm-n*)
            (when (and (< found 0) (= (aref *agx-vm-of* i) *agx-vm-cur*) (>= va (aref *agx-vm-va* i))
                       (< va (aref *agx-vm-end* i)))
              (setq found i)))
          (when (>= found 0) (setq *agx-vm-last* found))
          found))))

(defun agx-vm-fault (va)
  (declare (type (unsigned-byte 64) va))
  (when (= *agx-faults* 0) (setq *agx-fault-va* va))
  (setq *agx-faults* (wrap 32 (1+ *agx-faults*))))

(defun agx-vm-read32 (va)
  "the aligned little-endian word at VA (the low 2 bits ignored)"
  (declare (type (unsigned-byte 64) va))
  (let* ((a (logand va (lognot 3))) (i (agx-vm-find a)))
    (if (< i 0)
        (progn (agx-vm-fault a) 0)
        (host-agx-bo-read32 (aref *agx-vm-bo* i) (wrap 64 (+ (aref *agx-vm-off* i) (- a (aref *agx-vm-va* i))))))))

(defun agx-vm-write32 (va v)
  (declare (type (unsigned-byte 64) va) (type (unsigned-byte 32) v))
  (let* ((a (logand va (lognot 3))) (i (agx-vm-find a)))
    (if (< i 0)
        (agx-vm-fault a)
        (host-agx-bo-write32 (aref *agx-vm-bo* i) (wrap 64 (+ (aref *agx-vm-off* i) (- a (aref *agx-vm-va* i)))) v))))

(defun agx-vm-read32u (va)
  "the little-endian word at VA, any alignment (the USC words are 2-aligned)"
  (declare (type (unsigned-byte 64) va))
  (let ((sh (* 8 (logand va 3))))
    (if (= sh 0)
        (agx-vm-read32 va)
        (ldb (byte 32 0) (ash (logior (agx-vm-read32 va) (ash (the (unsigned-byte 64) (agx-vm-read32 (wrap 64 (+ va 4)))) 32))
                              (- sh))))))

(defun agx-vm-read (va bytes)
  "the little-endian value of BYTES (1, 2, 4 or 8) at VA, aligned to BYTES"
  (declare (type (unsigned-byte 64) va) (type (unsigned-byte 32) bytes))
  (cond ((= bytes 8) (logior (agx-vm-read32 va) (ash (the (unsigned-byte 64) (agx-vm-read32 (wrap 64 (+ va 4)))) 32)))
        ((= bytes 4) (agx-vm-read32 va))
        (t (ldb (byte (* 8 bytes) 0) (ash (agx-vm-read32 va) (- (* 8 (logand va 3))))))))

(defun agx-vm-write (va bytes v)
  (declare (type (unsigned-byte 64) va v) (type (unsigned-byte 32) bytes))
  (cond ((= bytes 8) (agx-vm-write32 va (ldb (byte 32 0) v)) (agx-vm-write32 (wrap 64 (+ va 4)) (ldb (byte 32 32) v)))
        ((= bytes 4) (agx-vm-write32 va (ldb (byte 32 0) v)))
        (t (let* ((sh (* 8 (logand va 3))) (m (ash (1- (ash 1 (* 8 bytes))) sh)) (old (agx-vm-read32 va)))
             (agx-vm-write32 va (logior (logand old (logand #xFFFFFFFF (lognot m)))
                                        (logand m (ash (ldb (byte (* 8 bytes) 0) v) sh))))))))
