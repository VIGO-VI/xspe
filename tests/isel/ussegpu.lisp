;;;; ussegpu.lisp - differential GPU tests: USSE programs through the interpreter and through SPIR-V or AIR.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Writes into *RSXGPU-DIR* (tests/isel/rsxgpu.cmake's runner, shared with
;;;; the RSX) programs of our own, each translated in the harness mode (a
;;;; compute shader on a storage buffer: src/isel/ussespvt.lisp, or
;;;; src/isel/guest-usse.lisp with *GPU-AIR*), with 64 invocations' inputs (PA
;;;; words 0-63 in slots 0-15, SA words 0-63 in 16-31) and what the
;;;; interpreter (USSE-RUN) leaves in O 0-31, the temporaries 0-63, the
;;;; internal registers and P0-P3 (slots 32-60), or a kill (slot 63).
;;;; *GPU-AIR* nil runs the SPIR-V pair with gpurun.c (isel_ussespv_gpu);
;;;; t runs the AIR pair with airgpurun.m (isel_ussair_gpu), whose slice
;;;; compares copy, literal, float arithmetic, VCOMP, VBW, integer MAD,
;;;; VMOVC, VTST and VTSTMSK against the interpreter, with a tolerance only
;;;; for VCOMP.

(in-package :isel)

;; *SEED* is tile.lisp's (isel, loaded first: a DEFVAR here never set it), so these samples continue its sequence
;; RND is tile.lisp's
(defun rfloat (lo hi) (+ lo (/ (float (mod (rnd 16) (round (* 64 (- hi lo))))) 64.0)))

(defconstant +n+ 64)
(defvar *x* nil)
(defvar *cpu* (isa.usse:make-usse))
(defvar *cases* nil)

(defun write-words (name ext words)
  (with-open-file (f (format nil "~A/~A.~A" *rsxgpu-dir* name ext) :direction :output
                                                                    :element-type '(unsigned-byte 8) :if-exists :supersede)
    (map nil (lambda (w) (dotimes (b 4) (write-byte (ldb (byte 8 (* 8 b)) w) f))) words)))

(defun asm (name &rest fields) (apply #'isa.usse:usse-assemble (intern (symbol-name name) :isa.usse) fields))
(defun nmad (name &rest fields)
  (apply #'asm name (append fields '(:mask 15 :src1-bank 2 :src1-n 0 :src2-bank 2 :src2-n 2 :src2-swiz 4)
                    (isa.usse::nmad-swizzle (or (getf fields :swz) "xyzw")))))

(defun run-case (name words fragment inputs &optional air-tol)
  "translate WORDS in the harness, run them on the interpreter for each of INPUTS (64 lists of 128 words: PA
   then SA), write the case; AIR-TOL overrides the AIR comparison tolerance when given"
  (loop for w in words for i from 0 do (mem-write 64 (+ #x10000 (* 8 i)) w :le))
  (if *gpu-air*
      (gpu-air-usse-translate name words fragment)
      (let ((n (progn (unless *x* (setq *x* (make-usse-xl)))
                      (ussespv-translate-code *x* #x10000 (length words) fragment))))
        (when (= n 0) (error "~A: not translated: why ~D at ~D (op ~D)" name (ux-why *x*) (ux-fail-pc *x*) (ux-fail-op *x*)))
        (write-words name "spv" (loop for i below n collect (aref (ux-words *x*) i)))))
  (write-words name "u0" (make-list 64 :initial-element 0))
  (write-words name "u1" (make-list 64 :initial-element 0))
  (let ((in nil) (want nil) (skips nil))
    (dolist (inv inputs)
      (isa.usse:usse-reset *cpu* fragment)
      (dotimes (i 64) (setf (aref (isa.usse:usse-pa *cpu*) i) (nth i inv) (aref (isa.usse:usse-sa *cpu*) i) (nth (+ 64 i) inv)))
      (isa.usse:usse-run *cpu* #x10000 (length words) 10000)
      (unless (= (isa.usse:usse-exc *cpu*) 0) (error "~A: the interpreter raised ~D" name (isa.usse:usse-exc *cpu*)))
      (let* ((killed (= (isa.usse:usse-killed *cpu*) 1))
             (outs (append (loop for i below 32 collect (aref (isa.usse:usse-out *cpu*) i))
                           (loop for i below 64 collect (aref (isa.usse:usse-temp *cpu*) i))
                           (loop for i below 16 collect (aref (isa.usse:usse-fpi *cpu*) i))
                           (loop for p below 4 collect (if (logbitp p (isa.usse:usse-pred *cpu*)) (f32-bits 1.0) 0))))
             (outs (if killed (make-list (length outs) :initial-element 0) outs))
             ;; slots 32-60 the state, 61 and 62 nothing, 63 the kill
             (tail (append outs (make-list 8 :initial-element 0) (make-list 4 :initial-element (if killed (f32-bits 1.0) 0)))))
        (setq in (append in inv (make-list 128 :initial-element 0))
              want (append want inv tail))
        (when *gpu-air*
          (push (loop for s below 64
                      collect (if (>= s 32)
                                  (let ((k (- s 32)) (m 0))
                                    (declare (type u32 k m))
                                    (dotimes (c 4 m)
                                      (when (= (logand (nth (+ (* 4 k) c) tail) #x7F800000) #x7F800000)
                                        (setq m (logior m (ash 1 c))))))
                                  0))
                skips))))
    (write-words name "in" in)
    (write-words name "want" want)
    (when *gpu-air* (write-words name "skip" (apply #'append (reverse skips))))
    ;; AIR compares finite lanes exactly unless a case gives its own tolerance (VCOMP's device
    ;; intrinsics are approximate)
    (push (format nil "~A ~D ~8,'0X ~A" name +n+ #xBFFFFFFF
                  (if *gpu-air* (if air-tol air-tol "-1 0") "1e-4 2e-3")) *cases*)))

(unless *gpu-air*

(defun float-inputs ()
  (loop repeat +n+ collect (append (loop for i below 64 collect (f32-bits (rfloat -4.0 4.0)))
                                   (loop for i below 64 collect (f32-bits (rfloat -4.0 4.0))))))

;;; the float operations: each into its own temporaries (the numbers doubled), and O
(run-case "float"
          (list (nmad 'v32nmad-add :dest-n 2)
                (nmad 'v32nmad-mul :dest-n 4 :src1-mod 1 :swz "wzyx")
                (nmad 'v32nmad-frc :dest-n 6)
                (nmad 'v32nmad-min :dest-n 8)
                (nmad 'v32nmad-max :dest-n 10)
                (nmad 'v32nmad-dot :dest-n 12)
                (nmad 'v32nmad-add :dest-n 0 :dest-bank 1)
                (asm 'vmad2 :mask 15 :dest-n 14 :src0-bank 1 :src0-n 0 :src0-swiz2 1 :src1-bank 2 :src1-n 2 :src1-swiz2 1
                     :src2-bank 2 :src2-n 4 :src2-swiz 4)
                (asm 'vcomp-rcp :mask 15 :dest-n 16 :src1-bank 2 :src-comp 1)
                (asm 'vcomp-rsq :mask 3 :dest-n 18 :src1-bank 2 :src1-n 2 :src1-mod 2 :src-comp 0)
                (asm 'vcomp-log :mask 3 :dest-n 20 :src1-bank 2 :src1-n 2 :src1-mod 2 :src-comp 1)
                (asm 'vcomp-exp :mask 15 :dest-n 22 :src1-bank 2 :src-comp 2)
                (asm 'vmov :data-type 5 :dest-n 24 :src1-bank 2 :src1-n 6 :src0-swiz 4 :mask 15)
                (asm 'vmovc :data-type 5 :move-type 1 :test2 1 :comp-sel 1 :src0-bank 1 :src0-n 0 :dest-n 25 :src1-bank 2
                     :src1-n 2 :src0-swiz 4 :src2-bank 2 :src2-n 4 :mask 15)
                ;; the internal registers 0 and 1 from pa0-3 and pa8-11, then VDP and VMAD on them
                (asm 'vmov :data-type 5 :dest-n 60 :src1-bank 2 :src1-n 0 :src0-swiz 4 :mask 15)
                (asm 'vmov :data-type 5 :dest-n 61 :src1-bank 2 :src1-n 4 :src0-swiz 4 :mask 15)
                (asm 'vdp :mask 1 :dest-n 26 :src1-bank 2 :src1-n 4 :src1-swiz-x 0 :src1-swiz-y 1 :src1-swiz-z 2
                     :src1-swiz-w 3 :gpi0-swiz 4 :opcode2 1)
                (asm 'vmad :opcode2 1 :mask 15 :dest-n 28 :src1-bank 2 :src1-n 6 :src1-swiz 4 :gpi0-n 0 :gpi0-swiz 4
                     :gpi1-n 1 :gpi1-swiz 4)
                ;; packs: F32 -> U8 scaled into t62, and back into O4-7
                (asm 'vpck :src-fmt 6 :dest-fmt 0 :scale 1 :mask 15 :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 2 :sel1 1
                     :sel2 2 :sel3 3 :dest-n 62)
                (asm 'vpck :src-fmt 0 :dest-fmt 6 :scale 1 :mask 15 :src1-bank 0 :src1-n 31 :sel0-bit1 1 :sel1 1 :sel2 2
                     :sel3 3 :dest-bank 1 :dest-n 4))
          0 (float-inputs))

;;; integers on float bits (their results normal floats), a loop of tests and a branch, predicates
(run-case "int"
          (list (asm 'vbw-xor :src1-bank 2 :src1-n 0 :src2-ext 1 :src2-bank 2 :src2-n 0 :rot 31 :invert 0 :exth 2
                     :dest-n 0)                                   ; sign flipped: #x80000000 = 2 << 30... rol 31
                (asm 'vbw-and :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2 :src2-sel 127 :src2-n 127 :exth 3
                     :invert 1 :dest-n 1)                         ; ~#xFFFF: the high half
                (asm 'vbw-or :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 3 :dest-n 2)
                (asm 'vbw-shl :src1-bank 2 :src1-n 4 :src2-ext 1 :src2-bank 2 :src2-n 33 :dest-n 3)
                (asm 'vbw-shr :src1-bank 2 :src1-n 5 :src2-ext 1 :src2-bank 2 :src2-n 1 :dest-n 4)
                (asm 'vbw-asr :src1-bank 2 :src1-n 6 :src2-ext 1 :src2-bank 2 :src2-n 2 :dest-n 5)
                (asm 'vbw-rol :src1-bank 2 :src1-n 7 :src2-ext 1 :src2-bank 2 :src2-n 8 :dest-n 6)
                ;; t10 = 3, t11 = 0; do { t11 += 10; t10 -= 1 } while (t10 > 0); t12 = t11 as a float
                (apply #'asm 'limm :dest-n 10 (isa.usse::limm-fields 3))
                (apply #'asm 'limm :dest-n 11 (isa.usse::limm-fields 0))
                (asm 'i32mad2 :is-signed 1 :src0-n 11 :src1-ext 1 :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2 :src2-n 10
                     :dest-n 11)
                (asm 'i32mad2 :is-signed 1 :neg2 1 :src0-n 10 :src1-ext 1 :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2
                     :src2-n 1 :dest-n 10)
                (asm 'vtst :alu-sel 1 :alu-op 12 :src1-n 10 :src2-ext 1 :src2-bank 2 :src2-n 0 :sign-test 2 :pdst-n 0)
                (asm 'br :pred 1 :br-type 1 :offset (ldb (byte 20 0) -3))
                (asm 'vpck :src-fmt 4 :dest-fmt 6 :mask 1 :src1-bank 0 :src1-n 5 :sel0-bit1 1 :dest-n 12)
                ;; P1 = pa8 < pa9 (a float compare), then a masked compare of four, and a guarded move
                (asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 4 :src2-bank 2 :src2-n 4 :chan 1
                     :sign-test 1 :pdst-n 1 :vscomp 0)
                (asm 'vtstmsk :alu-sel 0 :alu-op 14 :prec 1 :mask-type 2 :sign-test 1 :wben 1 :src1-bank 2 :src1-n 6
                     :src2-bank 2 :src2-n 8 :dest-n 8)
                (nmad 'v32nmad-add :dest-n 10 :pred 2))           ; P1
          0 (float-inputs))

;;; VDUAL (an add into the unified store, an RCP into an internal register; a MAD into the internal register, a
;;; reciprocal into the unified store) and SOP2 on colour bytes
(run-case "dual"
          (list (asm 'vmov :data-type 5 :dest-n 60 :src1-bank 2 :src1-n 0 :src0-swiz 4 :mask 15)
                (asm 'vmov :data-type 5 :dest-n 61 :src1-bank 2 :src1-n 4 :src0-swiz 4 :mask 15)
                (asm 'vdual :comp-count-type 1 :op1 4 :op1-ext 1 :op2 7 :prim-ustore 1 :src-config 2 :gpi0-slot-num 0
                     :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4 :unified-store-slot-bank 2 :unified-store-swiz 4
                     :prim-dest-num-gpi 2 :write-mask-non-gpi 7 :prim-dest-num 2)
                (asm 'vdual :comp-count-type 1 :op1 0 :op2 7 :prim-ustore 0 :src-config 0 :gpi1-slot-num 1 :gpi1-swiz 4
                     :gpi2-slot-num-bit-1 1 :unified-store-slot-bank 2 :unified-store-slot-num 8 :unified-store-swiz 4
                     :prim-dest-num-gpi 3 :write-mask-non-gpi 7 :prim-dest-num 4)
                (asm 'sop2 :src1-bank 2 :src1-n 16 :src2-bank 2 :src2-n 17 :dest-n 20 :cmod1 1 :csel1 0 :csel2 2 :amod1 1
                     :asel1 0 :asel2 2 :cop 0 :aop 3)
                (asm 'sop2 :src1-bank 2 :src1-n 18 :src2-bank 2 :src2-n 19 :dest-n 21 :csel1 3 :csel2 4 :cop 1 :aop 2
                     :mod1 1 :amod2 1))
          0 (mapcar (lambda (inv) (append (subseq inv 0 16) (loop for i below 4 collect (logior #x3F000000 (rnd 23)))
                                          (subseq inv 20)))
                    (float-inputs)))

;;; a fragment program: P0 = pa0 < 0, a kill under it, then a sum
(run-case "kill"
          (list (asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 0 :src2-ext 1 :src2-bank 1 :src2-n 0
                     :chan 0 :sign-test 1 :pdst-n 0)
                (asm 'kill :pred 3)
                (nmad 'v32nmad-add :dest-n 2))
          1 (float-inputs))

;;; VPCK's split F32 layout (src1's x y, then src2's: pa2 pa3 pa6 pa7 into t40-43), and a repeat whose source
;;; increment is negative (SMLSI src1 -2: the second VMOV reads two registers below the first, pa8 then pa4)
(run-case "repeat"
          (list (asm 'vpck :src-fmt 6 :dest-fmt 6 :mask 15 :src1-bank 2 :src1-n 1 :src2-bank 2 :src2-n 3 :sel1 1 :sel2 2
                     :sel3 3 :dest-n 40)
                (asm 'smlsi :dest-inc 1 :src0-inc 1 :src1-inc #xFE :src2-inc 1)
                (asm 'vmov :data-type 5 :repeat-count 1 :dest-n 22 :src1-bank 2 :src1-n 4 :src0-swiz 4 :mask 3))
          0 (float-inputs))

)

(when *gpu-air*
  (defparameter *air-specials*
    (list #x00000000 #x80000000 #x7F800000 #xFF800000 #x7FC00000 #x7FA00000 #x3F800000 #xBF800000 #x3EAAAAAB))
  (defun air-word ()
    (if (< (mod (rnd 16) 100) 20)
        (nth (mod (rnd 16) (length *air-specials*)) *air-specials*)
        (f32-bits (rfloat -4.0 4.0))))
  (defun air-inputs ()
    (loop repeat +n+ collect (append (loop for i below 64 collect (air-word))
                                     (loop for i below 64 collect (air-word)))))
  ;; a move's operands: destination bank 0 temp (dest-n 60..63 selects internal registers),
  ;; 1 out, 2 PA; source bank 0 temp (src1-n 60..63 internal), 1 out, 2 PA, 3 SA, or the
  ;; immediate with src1-ext 1 and bank code 2; src0-swiz chooses the lane permutation or the
  ;; constant 1.0 at swizzle 15
  (defun air-vmov (db dn sb sn mask swz ext)
    (asm 'vmov :data-type 5 :dest-bank db :dest-n dn :src1-bank sb :src1-n sn
         :src1-ext ext :src0-swiz swz :mask mask))
  (defun air-limm (db dn bits)
    (apply #'asm 'limm :dest-bank db :dest-n dn (isa.usse::limm-fields bits)))
  (defun air-nmad (op db dn sb1 sn1 ext1 sb2 sn2 ext2 mask swz mod1 mod2 swz2)
    (apply #'asm op
           (append (list :mask mask :dest-bank db :dest-n dn
                         :src1-bank sb1 :src1-n sn1 :src1-ext ext1
                         :src2-bank sb2 :src2-n sn2 :src2-ext ext2
                         :src1-mod mod1 :src2-mod mod2 :src2-swiz swz2)
                   (isa.usse::nmad-swizzle swz))))
  (defun air-nmad-dest ()
    (case (mod (rnd 16) 3)
      (0 (list 0 (mod (rnd 16) 31)))        ; temp words 0..63
      (1 (list 1 (mod (rnd 16) 15)))        ; O words 0..31
      (otherwise (list 0 (+ 60 (mod (rnd 16) 4)))))) ; internal registers 0..3
  (defun air-nmad-swizzle ()
    (coerce (loop repeat 4 collect (char "xyzw012h" (mod (rnd 16) 8))) 'string))
  (defun air-nmad-instruction ()
    (let ((d (air-nmad-dest)) (s1 (air-random-src)) (s2 (air-random-src)))
      (air-nmad (nth (mod (rnd 16) 5) '(v32nmad-add v32nmad-mul v32nmad-frc v32nmad-min v32nmad-max))
                (first d) (second d)
                (first s1) (second s1) (third s1)
                (first s2) (second s2) (third s2)
                (1+ (mod (rnd 16) 15)) (air-nmad-swizzle)
                (mod (rnd 16) 4) (mod (rnd 16) 2) (mod (rnd 16) 16))))
  (defun air-random-dest ()
    (case (mod (rnd 16) 3)
      (0 (list 0 (mod (rnd 16) 32)))        ; temp words 0..63
      (1 (list 1 (mod (rnd 16) 16)))        ; O words 0..31
      (otherwise (list 0 (+ 60 (mod (rnd 16) 4)))))) ; internal registers 0..3
  (defun air-random-src ()
    (case (mod (rnd 16) 6)
      (0 (list 2 (mod (rnd 16) 31) 0))      ; PA words 0..63
      (1 (list 3 (mod (rnd 16) 31) 0))      ; SA words 0..63
      (2 (list 0 (mod (rnd 16) 32) 0))      ; temp words 0..63
      (3 (list 1 (mod (rnd 16) 16) 0))      ; O words 0..31
      (4 (list 0 (+ 60 (mod (rnd 16) 4)) 0)) ; internal registers 0..3
      (otherwise (list 2 (mod (rnd 16) 64) 1)))) ; immediate 0..63
  (defun air-random-instruction ()
    (let ((r (mod (rnd 16) 100)))
      (cond
        ((< r 45)
         (let ((d (air-random-dest)) (s (air-random-src)))
           (air-vmov (first d) (second d) (first s) (second s) (1+ (mod (rnd 16) 15))
                     (mod (rnd 16) 16) (third s))))
        ((< r 80)
         (air-nmad-instruction))
        (t
         (case (mod (rnd 16) 3)
           (0 (air-limm 0 (mod (rnd 16) 61) (air-word)))
           (1 (air-limm 1 (mod (rnd 16) 31) (air-word)))
           (otherwise (air-limm 0 (+ 124 (mod (rnd 16) 4)) (air-word))))))))
  (defun air-random-program ()
    (loop repeat 12 collect (air-random-instruction)))
  ;; copies through every bank, swizzles, swizzle constants, the immediate and literals
  (run-case "air0"
            (list (air-vmov 0 0 2 0 15 4 0)      ; temp from PA, identity, masked to two words
                  (air-vmov 0 4 3 2 15 15 0)     ; temp from SA, swizzle 15 (constant 1.0 in w)
                  (air-vmov 0 60 2 4 15 4 0)     ; internal register 0 from PA
                  (air-vmov 0 61 0 60 15 4 0)    ; internal register 1 from internal register 0
                  (air-vmov 0 62 3 2 15 15 0)    ; internal register 2, swizzle 15 (w = 1.0)
                  (air-vmov 0 6 0 62 15 4 0)     ; temp from internal register 2
                  (air-vmov 0 8 2 10 15 4 1)     ; temp from immediate 10
                  (air-vmov 2 4 3 8 3 4 0)       ; PA from SA
                  (air-vmov 0 10 2 4 15 4 0)     ; temp from the PA just written
                  (air-vmov 1 0 3 0 15 4 0)      ; O from SA
                  (air-vmov 1 4 0 61 15 4 0)     ; O from internal register 1
                  (air-limm 0 20 #x40400000)     ; temp literal
                  (air-limm 1 8 #x3F800000)      ; O literal
                  (air-limm 0 127 #x41200000))   ; internal register 3 literal
            0 (air-inputs))
  ;; V16NMAD: the same five lane operations on packed f16 operands and results, two halves a
  ;; 32-bit word; every input half is finite and in [-4, 4], so no lane skips comparison
  (defun air-half-word ()
    (let ((a (f32-bits (rfloat -4.0 4.0)))
          (b (f32-bits (rfloat -4.0 4.0))))
      (logior (fcvt :f16 :f32 :rne a) (ash (fcvt :f16 :f32 :rne b) 16))))
  (defun air-f16-inputs ()
    (loop repeat +n+ collect (append (loop for i below 64 collect (air-half-word))
                                     (loop for i below 64 collect (air-half-word)))))
  (run-case "airf16"
            (list (air-nmad 'v16nmad-add 0 0 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v16nmad-mul 0 4 2 2 0 3 2 0 15 "wzyx" 1 0 4)
                  (air-nmad 'v16nmad-frc 0 8 2 4 0 3 4 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v16nmad-min 1 0 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v16nmad-max 1 2 2 2 0 3 2 0 15 "yzwx" 0 0 15))
            0 (air-f16-inputs))
  (run-case "airf16dot"
            (list (air-nmad 'v16nmad-dot 0 12 2 0 0 3 0 0 15 "xyzw" 0 0 4))
            0 (air-f16-inputs))
  ;; V32NMAD-DOT and VDP: cross-lane sums, with VDP's GPI0 internal register loaded from SA
  (run-case "airdot"
            (list (air-nmad 'v32nmad-dot 0 0 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-vmov 0 60 3 0 15 4 0)
                  (asm 'vdp :mask 1 :dest-n 4 :src1-bank 2 :src1-n 4 :src1-swiz-x 0 :src1-swiz-y 1
                       :src1-swiz-z 2 :src1-swiz-w 3 :gpi0-swiz 4 :opcode2 1))
            0 (air-inputs))
  ;; VDUAL: two operations from shared internal sources, one to the unified store and one
  ;; internal, including add, multiply, fraction, dot, reciprocal, rsqrt, exp and log
  (run-case "airdual"
            (list (air-vmov 0 60 2 0 15 4 0)
                  (air-vmov 0 61 2 4 15 4 0)
                  (asm 'vdual :comp-count-type 1 :op1 4 :op1-ext 1 :op2 7 :prim-ustore 1 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 2
                       :write-mask-non-gpi 7 :prim-dest-num 2)
                  (asm 'vdual :comp-count-type 1 :op1 0 :op2 7 :prim-ustore 0 :src-config 0
                       :gpi1-slot-num 1 :gpi1-swiz 4 :gpi2-slot-num-bit-1 1
                       :unified-store-slot-bank 2 :unified-store-slot-num 8 :unified-store-swiz 4
                       :prim-dest-num-gpi 3 :write-mask-non-gpi 7 :prim-dest-num 4))
            0 (air-inputs))
  (run-case "airdual2"
            (list (air-vmov 0 60 2 0 15 4 0)
                  (air-vmov 0 61 2 4 15 4 0)
                  (asm 'vdual :comp-count-type 1 :op1 3 :op2 12 :prim-ustore 1 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 2
                       :write-mask-non-gpi 7 :prim-dest-num 4)
                  (asm 'vdual :comp-count-type 1 :op1 11 :op2 13 :prim-ustore 1 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 3
                       :write-mask-non-gpi 7 :prim-dest-num 8)
                  (asm 'vdual :comp-count-type 1 :op1 1 :op2 6 :prim-ustore 0 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 2
                       :write-mask-non-gpi 7 :prim-dest-num 12))
            0 (air-inputs))
  (run-case "airdual3"
            (list (air-vmov 0 60 2 0 15 4 0)
                  (air-vmov 0 61 2 4 15 4 0)
                  (asm 'vdual :comp-count-type 1 :op1 5 :op2 5 :prim-ustore 1 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 2
                       :write-mask-non-gpi 7 :prim-dest-num 6)
                  (asm 'vdual :comp-count-type 1 :op1 4 :op2 2 :prim-ustore 1 :src-config 2
                       :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1 :gpi1-swiz 4
                       :unified-store-slot-bank 2 :unified-store-swiz 4 :prim-dest-num-gpi 3
                       :write-mask-non-gpi 7 :prim-dest-num 10))
            0 (air-inputs))
  ;; VPCK: f32 to u8 and i16 packed, u8 back to f32 with scaling, and the split f32 layout
  (run-case "airvpck"
            (list (asm 'vpck :src-fmt 6 :dest-fmt 0 :scale 1 :mask 15 :src1-bank 2 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 0)
                  (asm 'vpck :src-fmt 0 :dest-fmt 6 :scale 1 :mask 15 :src1-bank 0 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 4)
                  (asm 'vpck :src-fmt 6 :dest-fmt 4 :scale 1 :mask 15 :src1-bank 2 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 8)
                  (asm 'vpck :src-fmt 6 :dest-fmt 6 :mask 15 :src1-bank 2 :src1-n 0
                       :src2-bank 3 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 12)
                  (asm 'vpck :src-fmt 6 :dest-fmt 7 :mask 15 :src1-bank 2 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 16)
                  (asm 'vpck :src-fmt 7 :dest-fmt 6 :mask 15 :src1-bank 0 :src1-n 8
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 20))
            0 (air-inputs))
  ;; VPCK f16 widening and narrowing through the f32 layout
  (run-case "airvpck16"
            (list (asm 'vpck :src-fmt 5 :dest-fmt 6 :mask 15 :src1-bank 2 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 0)
                  (asm 'vpck :src-fmt 6 :dest-fmt 5 :mask 15 :src1-bank 0 :src1-n 0
                       :src2-bank 2 :src2-n 0 :sel1 1 :sel2 2 :sel3 3 :dest-n 4))
            0 (air-f16-inputs))
  ;; SOP2: two colours' bytes scaled and combined with add, subtract, min and max
  (run-case "airsop2"
            (list (asm 'sop2 :src1-bank 2 :src1-n 16 :src2-bank 2 :src2-n 17 :dest-n 20 :cmod1 1
                       :csel1 0 :csel2 2 :amod1 1 :asel1 0 :asel2 2 :cop 0 :aop 3)
                  (asm 'sop2 :src1-bank 2 :src1-n 18 :src2-bank 2 :src2-n 19 :dest-n 21 :csel1 3
                       :csel2 4 :cop 1 :aop 2 :mod1 1 :amod2 1))
            0 (air-inputs))
  ;; SOP2M: SOP2's operations on the bytes the rotated write mask enables
  (run-case "airsop2m"
            (list (asm 'sop2m :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 3 :dest-n 24
                       :mod1 1 :mod2 0 :cop 0 :aop 1 :wmask 15 :sel1 2 :sel2 6)
                  (asm 'sop2m :src1-bank 2 :src1-n 4 :src2-bank 2 :src2-n 5 :dest-n 25
                       :mod1 0 :mod2 1 :cop 3 :aop 0 :wmask 5 :sel1 7 :sel2 3))
            0 (air-inputs))
  ;; SOP3: three colours and their alpha factors with add and subtract
  (run-case "airsop3"
            (list (asm 'sop3 :src0-bank 1 :src0-n 8 :src1-bank 2 :src1-n 9 :src2-bank 2 :src2-n 10
                       :dest-n 26 :cop 0 :aop 1 :cmod1 1 :cmod2 0 :amod1 1 :asel1 2 :csel1 2
                       :csel2 4 :dmod 0))
            0 (air-inputs))
  (run-case "airsop3b"
            (list (asm 'sop3 :src0-bank 1 :src0-n 11 :src1-bank 2 :src1-n 12 :src2-bank 2 :src2-n 13
                       :dest-n 27 :cop 1 :aop 0 :cmod1 0 :cmod2 1 :amod1 0 :asel1 3 :csel1 5
                       :csel2 7 :dmod 0))
            0 (air-inputs))
  ;; I8MAD and I8MAD2: 8-bit integer and normalized fixed-point multiply-add of three colours and
  ;; their alphas, with selectors, complements, source negation and saturation
  (run-case "airi8mad0"
            (list (asm 'i8mad :src0-bank 1 :src0-n 16 :src1-bank 2 :src1-n 17 :src2-bank 2 :src2-n 18
                       :dest-n 12 :csel0 2 :csel1 1 :csel2 1 :asel0 1 :src0-neg 1
                       :cmod0 1 :cmod1 0 :cmod2 1 :amod0 1 :amod1 0 :amod2 1 :saturated 0))
            0 (air-inputs))
  (run-case "airi8mad1"
            (list (asm 'i8mad :src0-bank 1 :src0-n 19 :src1-bank 2 :src1-n 20 :src2-bank 2 :src2-n 21
                       :dest-n 13 :csel0 3 :csel1 0 :csel2 0 :asel0 0 :src0-neg 1
                       :cmod0 0 :cmod1 0 :cmod2 0 :amod0 0 :amod1 0 :amod2 0 :saturated 1))
            0 (air-inputs))
  (run-case "airi8mad20"
            (list (asm 'i8mad2 :src0-bank 1 :src0-n 22 :src1-bank 2 :src1-n 23 :src2-bank 2 :src2-n 24
                       :dest-n 14 :csel0 2 :csel1 1 :csel2 1 :asel0 1 :src0-neg 1
                       :cmod0 1 :cmod1 0 :cmod2 1 :amod0 1 :amod1 0 :amod2 1 :saturated 0))
            0 (air-inputs))
  (run-case "airi8mad21"
            (list (asm 'i8mad2 :src0-bank 1 :src0-n 25 :src1-bank 2 :src1-n 26 :src2-bank 2 :src2-n 27
                       :dest-n 15 :csel0 3 :csel1 0 :csel2 0 :asel0 0 :src0-neg 0
                       :cmod0 0 :cmod1 1 :cmod2 1 :amod0 0 :amod1 1 :amod2 0 :saturated 1))
            0 (air-inputs))
  ;; PHAS, NOP and SPEC do nothing to one invocation
  (run-case "airnoop"
            (list (asm 'nop)
                  (asm 'phas)
                  (asm 'spec :category 1)
                  (air-vmov 0 10 2 0 15 4 0))
            0 (air-inputs))
  ;; SMLSI and SMBO set the repeat increments a following VMOV reads at repeat 0
  (run-case "airsmbo"
            (list (asm 'smbo :src1-offset 1 :dest-offset 2)
                  (asm 'vmov :data-type 5 :dest-bank 0 :dest-n 10 :src1-bank 2 :src1-n 0
                       :src1-ext 0 :src0-swiz 4 :mask 15))
            0 (air-inputs))
  (run-case "airsmlsi"
            (list (asm 'smlsi :src1-mode 1 :src1-inc 1)
                  (asm 'vmov :data-type 5 :dest-bank 0 :dest-n 10 :src1-bank 2 :src1-n 0
                       :src1-ext 0 :src0-swiz 4 :mask 15))
            0 (air-inputs))
  (run-case "airsmbo2"
            (list (asm 'smbo :src1-offset 1 :src2-offset 2 :dest-offset 1)
                  (asm 'sop2 :src1-bank 2 :src1-n 16 :src2-bank 2 :src2-n 17 :dest-n 20
                       :cmod1 1 :csel1 2 :csel2 3 :cop 0 :aop 1))
            0 (air-inputs))
  (run-case "airrepeat"
            (list (asm 'smbo :dest-offset 1 :src1-offset 1)
                  (asm 'vmov :data-type 5 :repeat-count 1 :dest-n 20 :src1-bank 2 :src1-n 4
                       :src0-swiz 4 :mask 3))
            0 (air-inputs))
  (run-case "airrepeat2"
            (list (asm 'smbo :src1-offset 1 :src2-offset 1 :dest-offset 1)
                  (asm 'sop2 :src1-bank 2 :src1-n 16 :src2-bank 2 :src2-n 17 :dest-n 20
                       :count 1 :cmod1 1 :csel1 2 :csel2 3 :cop 0 :aop 1))
            0 (air-inputs))
  (run-case "airkill"
            (list (air-vmov 0 10 2 0 15 4 0)
                  (asm 'kill)
                  (air-vmov 0 11 2 4 15 4 0))
            1 (air-inputs))
  (run-case "airbr"
            (list (air-vmov 0 10 2 0 15 4 0)
                  (asm 'br :offset 2)
                  (air-vmov 0 11 2 1 15 4 0)
                  (air-vmov 0 12 2 2 15 4 0))
            0 (air-inputs))
  (run-case "airarith"
            (list (air-nmad 'v32nmad-add 0 0 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v32nmad-mul 0 4 2 2 0 3 2 0 15 "wzyx" 1 0 4)
                  (air-nmad 'v32nmad-frc 0 8 2 4 0 3 4 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v32nmad-min 1 0 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v32nmad-max 1 2 2 2 0 3 2 0 15 "yzwx" 0 0 4)
                  (air-nmad 'v32nmad-mul 0 12 2 6 0 3 6 0 15 "xyzw" 2 1 4)
                  (air-nmad 'v32nmad-add 0 60 2 0 0 3 0 0 15 "xyzw" 0 0 4)
                  (air-nmad 'v32nmad-mul 0 16 2 3 1 3 4 0 15 "xyzw" 0 0 15)
                  (asm 'vmad2 :mask 15 :dest-n 14 :src0-bank 1 :src0-n 0 :src0-swiz2 1
                       :src1-bank 2 :src1-n 2 :src1-swiz2 1 :src2-bank 2 :src2-n 4 :src2-swiz 4)
                  (air-vmov 0 61 3 0 15 4 0)
                  (asm 'vmad :opcode2 1 :mask 15 :dest-n 28 :src1-bank 2 :src1-n 6 :src1-swiz 4
                       :gpi0-n 0 :gpi0-swiz 4 :gpi1-n 1 :gpi1-swiz 4))
            0 (air-inputs))
  ;; VCOMP's rcp, rsq, log and exp: the device intrinsics are approximate, so compare with the
  ;; SPIR-V pair's tolerance; NaN and infinite reference lanes are skipped by the runner
  (run-case "airvcomp"
            (list (asm 'vcomp-rcp :mask 15 :dest-n 16 :src1-bank 2 :src-comp 1)
                  (asm 'vcomp-rsq :mask 3 :dest-n 18 :src1-bank 2 :src1-n 2 :src1-mod 2 :src-comp 0)
                  (asm 'vcomp-log :mask 3 :dest-n 20 :src1-bank 2 :src1-n 2 :src1-mod 2 :src-comp 1)
                  (asm 'vcomp-exp :mask 15 :dest-n 22 :src1-bank 2 :src-comp 2))
            0 (air-inputs) "1e-4 2e-3")
  ;; VBW shifts and rotates, immediate and register forms
  (run-case "airvbw"
            (list (asm 'vbw-xor :src1-bank 2 :src1-n 0 :src2-ext 1 :src2-bank 2 :src2-n 0 :rot 31 :invert 0 :exth 2
                       :dest-n 0)
                  (asm 'vbw-and :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2 :src2-sel 127 :src2-n 127 :exth 3
                       :invert 1 :dest-n 1)
                  (asm 'vbw-or :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 3 :dest-n 2)
                  (asm 'vbw-shl :src1-bank 2 :src1-n 4 :src2-ext 1 :src2-bank 2 :src2-n 33 :dest-n 3)
                  (asm 'vbw-shr :src1-bank 2 :src1-n 5 :src2-ext 1 :src2-bank 2 :src2-n 1 :dest-n 4)
                  (asm 'vbw-asr :src1-bank 2 :src1-n 6 :src2-ext 1 :src2-bank 2 :src2-n 2 :dest-n 5)
                  (asm 'vbw-rol :src1-bank 2 :src1-n 7 :src2-ext 1 :src2-bank 2 :src2-n 8 :dest-n 6)
                  (asm 'vbw-rol16 :src1-bank 2 :src1-n 0 :src2-ext 1 :src2-bank 2 :src2-n 4 :dest-n 7))
            0 (air-inputs))
  ;; the integer multiply-adds, narrowing and packing
  (run-case "airimad"
            (list (apply #'asm 'limm :dest-n 10 (isa.usse::limm-fields 3))
                  (apply #'asm 'limm :dest-n 11 (isa.usse::limm-fields 0))
                  (asm 'i32mad2 :is-signed 1 :src0-n 11 :src1-ext 1 :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2
                       :src2-n 10 :dest-n 11)
                  (asm 'i32mad2 :is-signed 1 :neg2 1 :src0-n 10 :src1-ext 1 :src1-bank 2 :src1-n 1 :src2-ext 1
                       :src2-bank 2 :src2-n 1 :dest-n 10)
                  (asm 'i32mad2-sn :sn 1 :src0-n 11 :src1-ext 1 :src1-bank 2 :src1-n 1 :src2-ext 1 :src2-bank 2
                       :src2-n 10 :dest-n 12)
                  (asm 'i16mad :mode 2 :src1-format 1 :src2-format 1 :sel1h 1 :sel2h 1 :src0-bank 1 :src0-n 0
                       :src1-bank 2 :src1-n 1 :src2-bank 2 :src2-n 2 :dest-n 13)
                  (asm 'i32mad :is-signed 1 :src0-high 1 :src1-high 1 :src2-type 2 :src0-bank 1 :src0-n 0
                       :src1-bank 2 :src1-n 1 :src2-bank 2 :src2-n 2 :dest-n 14))
            0 (air-inputs))
  ;; the conditional move whose zero test is chosen from the word at translation time
  (run-case "airmovc"
            (list (asm 'vmovc :data-type 5 :move-type 1 :test2 1 :comp-sel 1 :src0-bank 1 :src0-n 0 :dest-n 25
                       :src1-bank 2 :src1-n 2 :src0-swiz 4 :src2-bank 2 :src2-n 4 :mask 15))
            0 (air-inputs))
  ;; the tests: VTST writes a predicate bit from one lane of the comparison, and VTSTMSK
  ;; writes all-ones/zero lanes into a register; both select their operation statically
  (run-case "airpred"
            (list (apply #'asm 'limm :dest-n 10 (isa.usse::limm-fields 3))
                  (asm 'vtst :alu-sel 1 :alu-op 12 :src1-n 10 :src2-ext 1 :src2-bank 2 :src2-n 0 :sign-test 2
                       :pdst-n 0 :chan 0)
                  (asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 0 :src2-bank 2 :src2-n 2 :chan 1
                       :sign-test 1 :pdst-n 1)
                  (asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 0 :chan 2
                       :sign-test 0 :zero-test 1 :pdst-n 2)
                  (asm 'vtst :alu-sel 0 :alu-op 14 :prec 1 :src1-bank 2 :src1-n 4 :src2-bank 2 :src2-n 6 :chan 3
                       :sign-test 2 :pdst-n 3)
                  (asm 'vtstmsk :alu-sel 0 :alu-op 14 :prec 1 :mask-type 2 :sign-test 1 :wben 1 :src1-bank 2
                       :src1-n 6 :src2-bank 2 :src2-n 8 :dest-n 8))
            0 (air-inputs))
  (dotimes (i 8)
    (run-case (format nil "air~D" (+ i 1)) (air-random-program) 0 (air-inputs))))

(with-open-file (f (format nil "~A/cases" *rsxgpu-dir*) :direction :output :if-exists :supersede)
  (dolist (c (reverse *cases*)) (format f "~A~%" c)))
(format t "~D cases written~%" (length *cases*))
