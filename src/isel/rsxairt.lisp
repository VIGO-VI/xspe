;;;; rsxairt.lisp - RSX programs -> AIR at run time: the vertex path's sources, banks and epilogue.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The run-time translator of the RSX/AIR pair. For each instruction of a
;;;; vertex program it reads the sources (registers, inputs, constants), writes
;;;; the operation through the plan the cover proved (rsxairemit.lisp:
;;;; RSXAIR-PLAN) and writes the result back (masks, saturation). The banks are
;;;; SSA value ids in this file's record, not the builder's memory: AIR's
;;;; builder has 64 temps and the RSX has four banks of 128 registers.
;;;;
;;;; This first slice is the straight-line vertex path: no branches, no
;;;; conditional writes, no half registers, no texture samples, no viewport
;;;; transform. Each of those is counted in RSS-FAILURES, so a program that
;;;; needs one is refused by name rather than translated wrongly.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(rsx-air-shade make-rsx-air-shade rsr-sh rsr-key rsr-count rsr-failures rsr-harness
            rsx-air-vp-translate))

  (defstruct (rsx-air-shade (:conc-name rsr-))
    (sh (isa.air:make-air-shader) :type isa.air:air-shader)
    (key (make-rsx-shade-key) :type rsx-shade-key)
    (count 0 :type u32)
    (failures 0 :type u32)
    (harness 0 :type u1)
    (r (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (128)))
    (h (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (128)))
    (o (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0)
     :type (simple-array (unsigned-byte 32) (16)))
    (a 0 :type u32) (cc 0 :type u32) (v 0 :type u32))

  (defun rsx-air-op-name (isa index)
    "the name of instruction INDEX of ISA, or nil"
    (let ((i (nth index (isa-insn-list isa))))
      (and i (insn-name i))))

  (defun rsx-air-flow-p (name)
    "NAME is a vertex program's control flow"
    (member name '(isa.rsx::sbra isa.rsx::sbri isa.rsx::scal isa.rsx::scli isa.rsx::sret
                   isa.rsx::sbrb isa.rsx::sclb)
            :test #'eq))

  (defun rsx-air-leaf (s0 s1 s2)
    "the plan's leaf resolver: a guest source form -> the AIR id of the source"
    (lambda (x)
      (if (and (consp x) (string= (symbol-name (car x)) "vp-src"))
          (case (second x) (0 s0) (1 s1) (2 s2) (otherwise 0))
          0)))

  (defun rsx-air-vp-src (rs insn k)
    "source K of the VP instruction INSN as a v4 id"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type (unsigned-byte 2) k))
    (let* ((sh (rsr-sh rs))
           (operand (ldb (byte 17 (case k (0 55) (1 38) (otherwise 21))) insn))
           (csrc (ldb (byte 10 76) insn)))
      (unless (and (= (isa.rsx:vp-swizzle-sel operand) #xE4)
                   (= (ldb (byte 1 (+ 117 k)) insn) 0)
                   (= (ldb (byte 1 16) operand) 0))
        (incf (rsr-failures rs)))
      (case (ldb (byte 2 0) operand)
        (1 (aref (rsr-r rs) (ldb (byte 6 2) operand)))
        (2 (isa.air::ais-in sh (ldb (byte 4 72) insn)))
        (3 (if (< csrc 468)
               (isa.air::ais-buffer-load sh (aref (isa.air::ash-bank-handle sh) 0)
                                          isa.air::+aty-v4f32+ isa.air::+aty-ptr-v4f32-const+
                                          (isa.air::ais-const-i32 sh csrc) 0)
               (isa.air::ais-const-v4f32 sh 0 0 0 0)))
        (otherwise (isa.air::ais-const-v4f32 sh 0 0 0 0)))))

  (defun rsx-air-store (rs bank i v mask)
    "register I of BANK := V in the lanes of MASK"
    (let* ((sh (rsr-sh rs))
           (arr (case bank (0 (rsr-r rs)) (1 (rsr-h rs)) (2 (rsr-o rs)) (otherwise (rsr-r rs))))
           (old (aref arr i))
           (new (if (= mask #xF) v (isa.air::ais-merge sh old v mask))))
      (setf (aref arr i) new)))

  (defun rsx-air-sat (rs v)
    "V saturated to [0, 1]"
    (let ((sh (rsr-sh rs)))
      (isa.air::ais-call sh isa.air::+ax-fmin-f32+ isa.air::+aty-v4f32+ 2
                         (isa.air::ais-call sh isa.air::+ax-fmax-f32+ isa.air::+aty-v4f32+ 2 v
                                            (isa.air::ais-const-v4f32 sh 0 0 0 0))
                         (isa.air::ais-const-v4f32 sh #x3F800000 #x3F800000 #x3F800000 #x3F800000))))

  (defun rsx-air-vp-write (rs insn v sca)
    "VP-WRITE-VEC (SCA 0) or VP-WRITE-SCA (SCA 1) of the value id V"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn) (type u32 v) (type u1 sca))
    (let* ((v (if (= (ldb (byte 1 122) insn) 1) (rsx-air-sat rs v) v))
           (at (if (= sca 1) 17 13))
           (mask (logior (ldb (byte 1 (+ at 3)) insn) (ash (ldb (byte 1 (+ at 2)) insn) 1)
                         (ash (ldb (byte 1 (+ at 1)) insn) 2) (ash (ldb (byte 1 at)) insn) 3)))
      (let ((c (ldb (byte 3 106) insn)))
        (when (and (= (ldb (byte 1 109) insn) 1)
                   (/= (+ (ldb (byte 1 0) c) (ldb (byte 1 1) c) (ldb (byte 1 2) c)) 3))
          (incf (rsr-failures rs))
          (return-from rsx-air-vp-write nil)))
      (if (= sca 0)
          (let ((dtmp (ldb (byte 6 111) insn)))
            (unless (= dtmp 63) (rsx-air-store rs 0 dtmp v mask))
            (when (and (= (ldb (byte 1 126) insn) 1) (< (ldb (byte 5 2) insn) 16))
              (rsx-air-store rs 2 (ldb (byte 5 2) insn) v mask)))
          (let ((stmp (ldb (byte 6 7) insn)))
            (cond ((/= stmp 63) (rsx-air-store rs 0 stmp v mask))
                  ((= (ldb (byte 1 126) insn) 0)
                   (when (< (ldb (byte 5 2) insn) 16) (rsx-air-store rs 2 (ldb (byte 5 2) insn) v mask))))))
      nil))

  (defun rsx-air-vp-insn (rs insn)
    "one VP instruction's vector and scalar operations"
    (declare (type rsx-air-shade rs) (type (unsigned-byte 128) insn))
    (unless (and (= (ldb (byte 1 109) insn) 1) (= (ldb (byte 3 106) insn) 0))
      (let ((vi (isa.rsx:vp-decode-vec insn)) (si (isa.rsx:vp-decode-sca insn)))
        (cond ((< vi 0) (incf (rsr-failures rs)))
              ((eq (rsx-air-op-name 'isa.rsx::rsx-vpv vi) 'isa.rsx::vnop) nil)
              ((eq (rsx-air-op-name 'isa.rsx::rsx-vpv vi) 'isa.rsx::varl) (incf (rsr-failures rs)))
              (t (let* ((s0 (rsx-air-vp-src rs insn 0)) (s1 (rsx-air-vp-src rs insn 1)) (s2 (rsx-air-vp-src rs insn 2))
                        (op (rsx-air-op-name 'isa.rsx::rsx-vpv vi))
                        (v (if op (rsxair-plan (rsr-sh rs) op (rsx-air-leaf s0 s1 s2)) 0)))
                   (if (= v 0) (incf (rsr-failures rs)) (rsx-air-vp-write rs insn v 0)))))
        (cond ((< si 0) (incf (rsr-failures rs)))
              ((or (eq (rsx-air-op-name 'isa.rsx::rsx-vps si) 'isa.rsx::snop)
                   (rsx-air-flow-p (rsx-air-op-name 'isa.rsx::rsx-vps si))) nil)
              (t (let* ((s2 (rsx-air-vp-src rs insn 2))
                        (op (rsx-air-op-name 'isa.rsx::rsx-vps si))
                        (v (if op (rsxair-plan (rsr-sh rs) op (rsx-air-leaf 0 0 s2)) 0)))
                   (if (= v 0) (incf (rsr-failures rs)) (rsx-air-vp-write rs insn v 1)))))))
    nil)

  (defun rsx-air-vp-init (rs)
    "the banks start as the zero vector"
    (let ((z (isa.air::ais-const-v4f32 (rsr-sh rs) 0 0 0 0)))
      (dotimes (i 128) (setf (aref (rsr-r rs) i) z (aref (rsr-h rs) i) z))
      (dotimes (i 16) (setf (aref (rsr-o rs) i) z))
      (setf (rsr-a rs) z (rsr-cc rs) z (rsr-v rs) z)))

  (defun rsx-air-vp-window (rs pos)
    "POS through the viewport transform; the harness reads it as it is"
    (if (= (rsr-harness rs) 1) pos (progn (incf (rsr-failures rs)) pos)))

  (defun rsx-air-vp-epilogue (rs)
    "o[] to the stage outputs: position, varyings, point size, clip distances"
    (let* ((sh (rsr-sh rs)) (mask (rsk-output-mask (rsr-key rs)))
           (default (isa.air::ais-const-v4f32 sh 0 0 0 #x3F800000))
           (zero (isa.air::ais-const-v4f32 sh 0 0 0 0)))
      (isa.air::ais-out sh 0 (rsx-air-vp-window rs (aref (rsr-o rs) 0)))
      (dotimes (k 15)
        (let* ((o (+ k 1)) (bit (case o (1 0) (2 1) (3 2) (4 3) (5 4) (6 13) (15 12) (otherwise (+ o 7)))))
          (isa.air::ais-out sh o (if (logbitp bit mask) (aref (rsr-o rs) o) default))))
      (isa.air::ais-out sh 16 (if (logbitp 5 mask) (aref (rsr-o rs) 6) zero))
      (dotimes (i 6) (isa.air::ais-out sh (+ 17 i) zero))
      nil))

  (defun rsx-air-vp-translate (rs program start)
    "the vertex program of PROGRAM from slot START, under the key, as an AIR module -> its byte count"
    (declare (type rsx-air-shade rs) (type (simple-array (unsigned-byte 32) (2176)) program) (type u32 start))
    (let* ((sh (rsr-sh rs)) (iface (isa.air::ash-iface sh)))
      (setf (rsr-failures rs) 0)
      (shade-iface-reset iface (gfx-code shade-stage vertex))
      (dotimes (i 16) (shade-iface-input iface i (gfx-code shade-slot attribute) i 0))
      (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
      (dotimes (k 15) (shade-iface-output iface (+ k 1) (gfx-code shade-slot varying) (+ k 1)))
      (shade-iface-output iface 16 (gfx-code shade-slot point-size) 0)
      (dotimes (i 6) (shade-iface-output iface (+ 17 i) (gfx-code shade-slot clip-distance) i))
      (setf (sif-in-used iface) #xFFFF (sif-out-used iface) #x7FFFFF)
      (setf (aref (sif-bank-size iface) 0) (+ +rsx-vp-params+ 4))
      (isa.air::ais-begin-vertex sh iface)
      (rsx-air-vp-init rs)
      (let ((s (min start 543)))
        (loop
          (let ((insn (isa.rsx:vp-word program s)))
            (rsx-air-vp-insn rs insn)
            (when (or (= (ldb (byte 1 0) insn) 1) (>= (+ s 1) 544)) (return)))
          (setq s (+ s 1))))
      (rsx-air-vp-epilogue rs)
      (setf (rsr-count rs) (isa.air::ais-finish sh))
      (rsr-count rs))))
