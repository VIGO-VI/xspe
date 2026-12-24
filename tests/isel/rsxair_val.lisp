;;;; rsxair_val.lisp - RSX test programs translated to AIR MTLB (isel_rsxair_val).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Every program the RSX AIR translator covers is built here from the ISA's
;;;; assembler and written as an MTLB library for the common offline and
;;;; device validation script (airval.cmake).

(in-package :isel)

(defvar *air-val-out-dir* nil "When bound to a directory path, write MTLB libraries there.")

(defun airval-save (name sh n)
  (declare (type isa.air:air-shader sh) (type u32 n))
  (unless (and *air-val-out-dir* (> n 0) (= (isa.air::ais-failed sh) 0))
    (error "rsxair_val: ~A did not finish" name))
  (let ((buf (isa.air::air-mtlb-bytes (isa.air::ash-mtlb sh))))
    (with-open-file (f (concatenate 'string *air-val-out-dir* "/" name ".metallib")
                       :direction :output :if-exists :supersede
                       :element-type '(unsigned-byte 8))
      (dotimes (i n) (write-byte (aref buf i) f))))
  (format t "rsxair_val: ~A ~D bytes~%" name n))

(defun rsxval-vp-program (insns)
  (let ((prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0)))
    (declare (type (simple-array (unsigned-byte 32) (2176)) prog))
    (loop for insn in insns for base from 0 by 4 do
      (dotimes (k 4)
        (setf (aref prog (+ base k)) (ldb (byte 32 (* 32 (- 3 k))) insn))))
    prog))

(defun rsxval-vp-save (name insns mask &key (vtex 0))
  (declare (type u32 mask vtex))
  (let* ((rs (make-rsx-air-shade))
         (prog (rsxval-vp-program insns))
         (n 0))
    (declare (type rsx-air-shade rs)
             (type (simple-array (unsigned-byte 32) (2176)) prog))
    (setf (rsr-harness rs) 1
          (rsk-output-mask (rsr-key rs)) mask)
    (when (= vtex 1) (setf (aref (rsk-vtex-kind (rsr-key rs)) 0) 1))
    (setq n (rsx-air-vp-translate rs prog 0))
    (unless (and (> n 0) (= (rsr-failures rs) 0)
                 (= (isa.air::ais-failed (rsr-sh rs)) 0))
      (error "rsxair_val: vertex ~A did not translate" name))
    (airval-save name (rsr-sh rs) n)))

(defun rsxval-fp-save (name address words &key (targets 1) (control #x40)
                                            (tex-kind 0) (tex-control 0)
                                            (tex-size 0) (tex-depth 0))
  (declare (type u32 address targets control tex-kind tex-control tex-size tex-depth))
  (let ((rs (make-rsx-air-shade)))
    (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
    (setf (rsr-harness rs) 1
          (rsk-targets (rsr-key rs)) targets
          (rsk-shader-control (rsr-key rs)) control
          (aref (rsk-tex-kind (rsr-key rs)) 0) tex-kind
          (aref (rsk-tex-control (rsr-key rs)) 0) tex-control
          (aref (rsk-tex-size (rsr-key rs)) 0) tex-size
          (aref (rsk-tex-depth (rsr-key rs)) 0) tex-depth)
    (let ((n (rsx-air-fp-translate rs address)))
      (unless (and (> n 0) (= (rsr-failures rs) 0)
                   (= (isa.air::ais-failed (rsr-sh rs)) 0))
        (error "rsxair_val: fragment ~A did not translate" name))
      (airval-save name (rsr-sh rs) n))))

;;; ---- vertex programs ------------------------------------------------------------------------

(rsxval-vp-save
 "vs"
 (list (isa.rsx::vp-assemble :vec 'isa.rsx::vadd :vres t :dst 0
                             :src0 (isa.rsx::vp-src-bits :input 0)
                             :src1 (isa.rsx::vp-src-bits :input 1) :end t))
 #xFFFFFFFF)

(rsxval-vp-save
 "vsmods"
 (list (isa.rsx::vp-assemble :vec 'isa.rsx::vmul :vres t :dst 0
                             :src0 (isa.rsx::vp-src-bits :input 0 :swz "wzyx" :neg t)
                             :src1 (isa.rsx::vp-src-bits :temp 0)
                             :abs0 t :cct t :cond 1 :end t))
 #xFFFFFFFF)

(rsxval-vp-save
 "vstex"
 (list (isa.rsx::vp-assemble :vec 'isa.rsx::vmov :vres t :dst 0 :isrc 0
                             :src0 (isa.rsx::vp-src-bits :input 0))
       (isa.rsx::vp-assemble :vec 'isa.rsx::vtxl :vres t :dst 1 :isrc 3
                             :src0 (isa.rsx::vp-src-bits :input 0) :end t))
 3 :vtex 1)

;;; ---- fragment programs: modifiers, inputs and textures --------------------------------------

(rsxval-fp-save
 "fsmods" #x1000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 0 :mask "xy"
                              :src0 (isa.rsx::fp-src-bits :input 1 :swz "wzyx" :neg t)
                              :src1 (isa.rsx::fp-src-bits :input 0)
                              :abs0 t :p0 2 :scale 1 :prec 2 :sat t
                              :setcc t :ccm 0 :cond "eq" :end t))))

(rsxval-fp-save
 "fshalf" #x2000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 2 :half t :mask "xy"
                              :src0 (isa.rsx::fp-src-bits :temp 2 :half t)
                              :src1 (isa.rsx::fp-src-bits :temp 4)
                              :end t))))

(rsxval-fp-save
 "fsidx" #x3000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :mask "xyzw"
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :attr 4 :idx t :areg 1 :persp t :end t))))

(rsxval-fp-save
 "fscol" #x4000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :mask "xyzw"
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :attr 1 :end t))))

(rsxval-fp-save
 "fstex2d" #x5000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                              :src0 (isa.rsx::fp-src-bits :input 0) :end t)))
 :tex-kind 1)

(rsxval-fp-save
 "fstexcube" #x6000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                              :src0 (isa.rsx::fp-src-bits :input 0) :end t)))
 :tex-kind 3)

(rsxval-fp-save
 "fstex3d" #x7000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                              :src0 (isa.rsx::fp-src-bits :input 0) :end t)))
 :tex-kind 2)

(rsxval-fp-save
 "fstexp" #x8000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::txp :dst 0 :tex 0 :attr 0
                              :src0 (isa.rsx::fp-src-bits :input 0) :end t)))
 :tex-kind 1)

(rsxval-fp-save
 "fstexd" #x9000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::txd :dst 0 :tex 0 :attr 0
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :src1 (isa.rsx::fp-src-bits :input 0)
                              :src2 (isa.rsx::fp-src-bits :input 0)
                              :end t)))
 :tex-kind 1)

;;; ---- fragment flow control ------------------------------------------------------------------

(rsxval-fp-save
 "fsife" #xA000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::add :dst 1
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :src1 (isa.rsx::fp-src-bits :const 0 :neg t)
                              :setcc t :ccm 0)
        (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
        (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else 5 :endo 7)
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 1))
        (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 2))
        (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

(rsxval-fp-save
 "fskil" #xB000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::add :dst 1
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :src1 (isa.rsx::fp-src-bits :const 0 :neg t)
                              :setcc t :ccm 0)
        (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
        (isa.rsx::fp-assemble 'isa.rsx::kil :cond "gt" :csw "x")
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 1))
        (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

(rsxval-fp-save
 "fsloop" #xC000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 0))
        (isa.rsx::fp-constant 0.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::loop :count 3 :start 0 :step 0 :endo 5
                              :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :temp 0)
                              :src1 (isa.rsx::fp-src-bits :const 1))
        (isa.rsx::fp-constant 0.25 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

(rsxval-fp-save
 "fsbrk" #xD000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 0))
        (isa.rsx::fp-constant 0.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 1))
        (isa.rsx::fp-constant -1.0 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::loop :count 4 :start 0 :step 0 :endo 11
                              :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :temp 0)
                              :src1 (isa.rsx::fp-src-bits :const 2))
        (isa.rsx::fp-constant 0.25 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :attr 1 :setcc t :ccm 0
                              :src0 (isa.rsx::fp-src-bits :temp 1)
                              :src1 (isa.rsx::fp-src-bits :const 3))
        (isa.rsx::fp-constant 0.5 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::brk :cond "gt" :csw "x")
        (isa.rsx::fp-assemble 'isa.rsx::nop)
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

(rsxval-fp-save
 "fsret" #xE000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 0))
        (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :setcc t :ccm 0
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :src1 (isa.rsx::fp-src-bits :const 1 :neg t))
        (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
        (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else 6 :endo 8)
        (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 2))
        (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

(rsxval-fp-save
 "fscal" #xF000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 0))
        (isa.rsx::fp-constant 0.0 1.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :setcc t :ccm 0
                              :src0 (isa.rsx::fp-src-bits :input 0)
                              :src1 (isa.rsx::fp-src-bits :const 1 :neg t))
        (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
        (isa.rsx::fp-assemble 'isa.rsx::cal :cond "gt" :csw "x" :else 8)
        (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::nop)
        (isa.rsx::fp-assemble 'isa.rsx::nop)
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                              :src0 (isa.rsx::fp-src-bits :const 2))
        (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))

;; a subroutine that decrements R1 and calls itself while R1 > 0, adding 1 to R0 on each return
(rsxval-fp-save
 "fscalrec" #x15000
 (isa.rsx::fp-memory-words
  (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0
                              :src0 (isa.rsx::fp-src-bits :const 0))
        (isa.rsx::fp-constant 0.0 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1
                              :src0 (isa.rsx::fp-src-bits :const 1))
        (isa.rsx::fp-constant 3.0 3.0 3.0 3.0)
        (isa.rsx::fp-assemble 'isa.rsx::cal :cond "lt eq gt" :else 6)
        (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 1
                              :src0 (isa.rsx::fp-src-bits :temp 1)
                              :src1 (isa.rsx::fp-src-bits :const 2))
        (isa.rsx::fp-constant -1.0 -1.0 -1.0 -1.0)
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 0 :mask "x" :nodst t :setcc t :ccm 0
                              :cond "lt eq gt" :csw "x"
                              :src0 (isa.rsx::fp-src-bits :temp 1)
                              :src1 (isa.rsx::fp-src-bits :const 3))
        (isa.rsx::fp-constant 0.0 0.0 0.0 0.0)
        (isa.rsx::fp-assemble 'isa.rsx::cal :cond "gt" :csw "x" :else 6)
        (isa.rsx::fp-assemble 'isa.rsx::add :dst 0
                              :src0 (isa.rsx::fp-src-bits :temp 0)
                              :src1 (isa.rsx::fp-src-bits :const 4))
        (isa.rsx::fp-constant 1.0 1.0 1.0 1.0)
        (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
        (isa.rsx::fp-assemble 'isa.rsx::nop :end t))))
