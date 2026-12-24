;;;; rsxairmods.lisp - the RSX AIR translator applies source and result modifiers (isel_rsxairmods).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isel)

(defun rsxmods-calls (sh ext)
  "the number of AIR call instructions of extern EXT in SH"
  (let ((n 0))
    (declare (type u32 n ext))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) ext))
        (setq n (+ n 1))))
    n))

(let* ((rs (make-rsx-air-shade))
       (prog (make-array 2176 :element-type '(unsigned-byte 32) :initial-element 0))
       (insn (isa.rsx::vp-assemble :vec 'isa.rsx::vmul :vres t :dst 0
                                   :src0 (isa.rsx::vp-src-bits :input 0 :swz "wzyx" :neg t)
                                   :src1 (isa.rsx::vp-src-bits :temp 0)
                                   :abs0 t :cct t :cond 1 :end t)))
  (dotimes (k 4)
    (setf (aref prog k) (ldb (byte 32 (* 32 (- 3 k))) insn)))
  (setf (rsr-harness rs) 1 (rsk-output-mask (rsr-key rs)) #xFFFFFFFF)
  (let* ((n (rsx-air-vp-translate rs prog 0))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: vertex module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the modified vertex program did not translate"))))

(let* ((rs (make-rsx-air-shade))
       (address #x1000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 0 :mask "xy"
                                           :src0 (isa.rsx::fp-src-bits :input 1 :swz "wzyx" :neg t)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :abs0 t :p0 2 :scale 1 :prec 2 :sat t
                                           :setcc t :ccm 0 :cond "eq" :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: fragment module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the modified fragment program did not translate"))))

;; H2 is R1, which the 32-bit colour epilogue does not read, and R4 is used only as R: no
;; register is both R and H, so the half source and destination lower without a mixed refusal
(let* ((rs (make-rsx-air-shade))
       (address #x2000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mul :dst 2 :half t :mask "xy"
                                           :src0 (isa.rsx::fp-src-bits :temp 2 :half t)
                                           :src1 (isa.rsx::fp-src-bits :temp 4)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed (rsr-sh rs))))
    (format t "rsxairmods: fragment half module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the half source or destination did not translate"))))

;; TEX1 (location 5) selected by IDX with AREG = 1, then scaled by WPOS.w because PERSP is set
(let* ((rs (make-rsx-air-shade))
       (address #x3000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :mask "xyzw"
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :attr 4 :idx t :areg 1 :persp t :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (mul 0))
    (declare (type u32 mul))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-binop+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+binop-mul+)
                 (= (aref (isa.air::ash-inst-ty sh) j) isa.air::+aty-v4f32+))
        (setq mul (+ mul 1))))
    (format t "rsxairmods: fragment indexed module ~D bytes, failures ~D, failed ~D, mul ~D~%"
            n (rsr-failures rs) failed mul)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0)
              (= (isa.air::ais-in sh 3) 0) (/= (isa.air::ais-in sh 16) 0) (/= mul 1))
      (error "rsxairmods: the indexed perspective input did not translate"))))

;; COL0 (input 1) is saturated to [0, 1] as fp-input does; the AIR plan clamps with fmax then fmin
(let* ((rs (make-rsx-air-shade))
       (address #x4000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :mask "xyzw"
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :attr 1 :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (calls 0))
    (declare (type u32 calls))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
        (setq calls (+ calls 1))))
    (format t "rsxairmods: fragment col module ~D bytes, failures ~D, failed ~D, calls ~D~%"
            n (rsr-failures rs) failed calls)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 2))
      (error "rsxairmods: the COL0 saturation did not translate"))))

;; an unnormalised cube divides x and y by width and height with depth 1 for z
(let* ((rs (make-rsx-air-shade))
       (address #x10000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 3
        (aref (rsk-tex-control (rsr-key rs)) 0) (ash 1 12)
        (aref (rsk-tex-size (rsr-key rs)) 0) (logior 16 (ash 8 16))
        (aref (rsk-tex-depth (rsr-key rs)) 0) 1)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-cube+))
         (divs 0))
    (declare (type u32 divs))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-binop+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+binop-sdiv+)
                 (= (aref (isa.air::ash-inst-ty sh) j) isa.air::+aty-v3f32+))
        (setq divs (+ divs 1))))
    (format t "rsxairmods: fragment cube-un module ~D bytes, failures ~D, failed ~D, calls ~D, divs ~D~%"
            n (rsr-failures rs) failed calls divs)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1) (/= divs 1))
      (error "rsxairmods: the unnormalised cube sample did not translate"))))

;; a cube unit samples through air.sample_texture_cube with a texturecube parameter
(let* ((rs (make-rsx-air-shade))
       (address #x5000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 3
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (calls (rsxmods-calls sh isa.air::+ax-sample-cube+)))
    (format t "rsxairmods: fragment cube module ~D bytes, failures ~D, failed ~D, calls ~D, tex ~D~%"
            n (rsr-failures rs) failed calls (if (/= (isa.air::ais-tex sh 0) 0) 1 0))
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1)
              (= (isa.air::ais-tex sh 0) 0))
      (error "rsxairmods: the cube sample did not translate"))))

;; a 3D unit samples through air.sample_texture_3d with a texture3d parameter
(let* ((rs (make-rsx-air-shade))
       (address #x6000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 2
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (calls (rsxmods-calls sh isa.air::+ax-sample3d+)))
    (format t "rsxairmods: fragment 3d module ~D bytes, failures ~D, failed ~D, calls ~D, tex ~D~%"
            n (rsr-failures rs) failed calls (if (/= (isa.air::ais-tex sh 0) 0) 1 0))
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1)
              (= (isa.air::ais-tex sh 0) 0))
      (error "rsxairmods: the 3D sample did not translate"))))

;; txp divides the 2D coordinates by w before the sample
(let* ((rs (make-rsx-air-shade))
       (address #x7000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txp :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 1
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample2d-v4f32+))
         (divs 0))
    (declare (type u32 divs))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-binop+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+binop-sdiv+)
                 (= (aref (isa.air::ash-inst-ty sh) j) isa.air::+aty-v2f32+))
        (setq divs (+ divs 1))))
    (format t "rsxairmods: fragment txp module ~D bytes, failures ~D, failed ~D, calls ~D, divs ~D~%"
            n (rsr-failures rs) failed calls divs)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1) (/= divs 1))
      (error "rsxairmods: the txp sample did not translate"))))

;; txd samples a 2D unit with explicit gradients from sources 1 and 2
(let* ((rs (make-rsx-air-shade))
       (address #x8000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txd :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :src2 (isa.rsx::fp-src-bits :input 0)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 1
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample2d-grad+)))
    (format t "rsxairmods: fragment txd module ~D bytes, failures ~D, failed ~D, calls ~D~%"
            n (rsr-failures rs) failed calls)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1))
      (error "rsxairmods: the txd sample did not translate"))))

;; txb and txl sample a 2D unit with the level or bias from source 1's x
(let* ((rs (make-rsx-air-shade))
       (address #x9000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txb :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 1
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (calls 0) (lod 0))
    (declare (type u32 calls lod))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+ax-sample2d-v4f32+))
        (setq calls (+ calls 1) lod (aref (isa.air::ash-inst-a7 sh) j))))
    (format t "rsxairmods: fragment txb module ~D bytes, failures ~D, failed ~D, calls ~D, lod ~D~%"
            n (rsr-failures rs) failed calls (if (>= lod 1000) 1 0))
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1)
              (< lod 1000))
      (error "rsxairmods: the txb sample did not translate"))))

(let* ((rs (make-rsx-air-shade))
       (address #xA000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txl :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 1
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (calls 0) (lod 0))
    (declare (type u32 calls lod))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+ax-sample2d-v4f32+))
        (setq calls (+ calls 1) lod (aref (isa.air::ash-inst-a7 sh) j))))
    (format t "rsxairmods: fragment txl module ~D bytes, failures ~D, failed ~D, calls ~D, lod ~D~%"
            n (rsr-failures rs) failed calls (if (>= lod 1000) 1 0))
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1)
              (< lod 1000))
      (error "rsxairmods: the txl sample did not translate"))))

;; unnormalised 3D coordinates divide by width, height and depth
(let* ((rs (make-rsx-air-shade))
       (address #xB000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 2
        (aref (rsk-tex-control (rsr-key rs)) 0) (ash 1 12)
        (aref (rsk-tex-size (rsr-key rs)) 0) (logior 16 (ash 8 16))
        (aref (rsk-tex-depth (rsr-key rs)) 0) 4)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample3d+))
         (divs 0))
    (declare (type u32 divs))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-binop+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+binop-sdiv+)
                 (= (aref (isa.air::ash-inst-ty sh) j) isa.air::+aty-v3f32+))
        (setq divs (+ divs 1))))
    (format t "rsxairmods: fragment 3d-un module ~D bytes, failures ~D, failed ~D, calls ~D, divs ~D~%"
            n (rsr-failures rs) failed calls divs)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1) (/= divs 1))
      (error "rsxairmods: the unnormalised 3D sample did not translate"))))

;; a 2D shadow unit samples through air.sample_compare_depth_2d with the coordinate z as reference
(let* ((rs (make-rsx-air-shade))
       (address #xC000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 4
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-compare2d+)))
    (format t "rsxairmods: fragment shadow2d module ~D bytes, failures ~D, failed ~D, calls ~D~%"
            n (rsr-failures rs) failed calls)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1))
      (error "rsxairmods: the 2D shadow sample did not translate"))))

;; a cube shadow unit samples through air.sample_compare_depth_cube with coordinate w as reference
(let* ((rs (make-rsx-air-shade))
       (address #xD000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::tex :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 5
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-compare-cube+)))
    (format t "rsxairmods: fragment cubeshadow module ~D bytes, failures ~D, failed ~D, calls ~D~%"
            n (rsr-failures rs) failed calls)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 1))
      (error "rsxairmods: the cube shadow sample did not translate"))))

;; 2D shadow txp, txd, txb and txl use the compare and gradient compare intrinsics
(let* ((rs (make-rsx-air-shade))
       (address #xE000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txp :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txd :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :src2 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txb :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txl :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 4
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-compare2d+))
         (grads (rsxmods-calls sh isa.air::+ax-sample-compare-2d-grad+))
         (bias 0) (level 0))
    (declare (type u32 bias level))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+ax-sample-compare2d+))
        (let ((flag (aref (isa.air::ash-inst-a8 sh) j))
              (lod (aref (isa.air::ash-inst-a9 sh) j)))
          (declare (type u32 flag lod))
          (when (and (>= flag 100) (< flag 356) (>= lod 1000))
            (if (= (aref (isa.air::ash-const-w0 sh) (- flag 100)) 1)
                (setq level (+ level 1))
                (setq bias (+ bias 1)))))))
    (format t "rsxairmods: fragment shadow2d forms module ~D bytes, failures ~D, failed ~D, calls ~D, grads ~D, bias ~D, level ~D~%"
            n (rsr-failures rs) failed calls grads bias level)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 3) (/= grads 1)
              (/= bias 1) (/= level 1))
      (error "rsxairmods: the 2D shadow sample forms did not translate"))))

;; cube shadow txp, txd, txb and txl use the cube compare and gradient intrinsics
(let* ((rs (make-rsx-air-shade))
       (address #xF000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txp :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txd :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :src2 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txb :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txl :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 5
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-compare-cube+))
         (grads (rsxmods-calls sh isa.air::+ax-sample-compare-cube-grad+))
         (bias 0) (level 0))
    (declare (type u32 bias level))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+ax-sample-compare-cube+))
        (let ((flag (aref (isa.air::ash-inst-a6 sh) j))
              (lod (aref (isa.air::ash-inst-a7 sh) j)))
          (declare (type u32 flag lod))
          (when (and (>= flag 100) (< flag 356) (>= lod 1000))
            (if (= (aref (isa.air::ash-const-w0 sh) (- flag 100)) 1)
                (setq level (+ level 1))
                (setq bias (+ bias 1)))))))
    (format t "rsxairmods: fragment cubeshadow forms module ~D bytes, failures ~D, failed ~D, calls ~D, grads ~D, bias ~D, level ~D~%"
            n (rsr-failures rs) failed calls grads bias level)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 3) (/= grads 1)
              (/= bias 1) (/= level 1))
      (error "rsxairmods: the cube shadow sample forms did not translate"))))

;; normal cube txd, txb and txl use the cube sample and cube gradient intrinsics
(let* ((rs (make-rsx-air-shade))
       (address #x11000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::txd :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0)
                                           :src2 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txb :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::txl :dst 0 :tex 0 :attr 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :input 0) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40
        (aref (rsk-tex-kind (rsr-key rs)) 0) 3
        (aref (rsk-tex-control (rsr-key rs)) 0) 0)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh))
         (calls (rsxmods-calls sh isa.air::+ax-sample-cube+))
         (grads (rsxmods-calls sh isa.air::+ax-sample-cube-grad+))
         (bias 0) (level 0))
    (declare (type u32 bias level))
    (dotimes (j (isa.air::ash-inst-n sh))
      (when (and (= (aref (isa.air::ash-inst-op sh) j) isa.air::+ai-call+)
                 (= (aref (isa.air::ash-inst-sub sh) j) isa.air::+ax-sample-cube+))
        (let ((flag (aref (isa.air::ash-inst-a4 sh) j))
              (lod (aref (isa.air::ash-inst-a5 sh) j)))
          (declare (type u32 flag lod))
          (when (and (>= flag 100) (< flag 356) (>= lod 1000))
            (if (= (aref (isa.air::ash-const-w0 sh) (- flag 100)) 1)
                (setq level (+ level 1))
                (setq bias (+ bias 1)))))))
    (format t "rsxairmods: fragment cube forms module ~D bytes, failures ~D, failed ~D, calls ~D, grads ~D, bias ~D, level ~D~%"
            n (rsr-failures rs) failed calls grads bias level)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= calls 2) (/= grads 1)
              (/= bias 1) (/= level 1))
      (error "rsxairmods: the cube sample forms did not translate"))))

;; an IFE merges its two arms into a phi at the join block
(let* ((rs (make-rsx-air-shade))
       (address #x12000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "y" :else 3 :endo 4)
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "yyyy"))
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "xxxx"))
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment ife module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 2) (< phis 1))
      (error "rsxairmods: the IFE did not translate"))))

;; a nested IFE saves and restores each arm's state at its own depth
(let* ((rs (make-rsx-air-shade))
       (address #x13000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "y" :else 6 :endo 8)
                     (isa.rsx::fp-assemble 'isa.rsx::ife :cond "lt" :csw "x" :else 4 :endo 5)
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "zzzz"))
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "wwww"))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "yyyy"))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment nested ife module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 2)
              (/= brs 4) (/= phis 2))
      (error "rsxairmods: the nested IFE did not translate"))))

;; the 43rd branch would need a 131st block: refused by name, not failed inside the builder
(let* ((rs (make-rsx-air-shade))
       (address #x14000)
       (slots nil))
  (dotimes (i 43)
    (let ((k (* i 3)))
      (push (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else (+ k 2) :endo (+ k 3)) slots)
      (push (isa.rsx::fp-assemble 'isa.rsx::nop) slots)
      (push (isa.rsx::fp-assemble 'isa.rsx::nop) slots)))
  (push (isa.rsx::fp-assemble 'isa.rsx::nop :end t) slots)
  (let ((words (isa.rsx::fp-memory-words (nreverse slots))))
    (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
    (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
          (rsk-shader-control (rsr-key rs)) #x40)
    (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
           (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0))
      (declare (type u32 condbrs brs))
      (dotimes (j (isa.air::ash-inst-n sh))
        (let ((op (aref (isa.air::ash-inst-op sh) j)))
          (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
          (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))))
      (format t "rsxairmods: fragment ife blocks module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D~%"
              n (rsr-failures rs) failed condbrs brs)
      (when (or (= n 0) (/= (rsr-failures rs) 1) (/= failed 0) (/= condbrs 42) (/= brs 84))
        (error "rsxairmods: the IFE block limit was not refused")))))

;; a conditional KIL discards through a branch and continues at its join
(let* ((rs (make-rsx-air-shade))
       (address #x15000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::add :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0)
                                           :src1 (isa.rsx::fp-src-bits :const 0 :neg t))
                     (isa.rsx::fp-constant 32.0 32.0 32.0 32.0)
                     (isa.rsx::fp-assemble 'isa.rsx::kil :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :const 1))
                     (isa.rsx::fp-constant 1.0 0.0 0.0 1.0)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0)
         (kills (rsxmods-calls sh isa.air::+ax-discard+)))
    (declare (type u32 condbrs brs phis kills))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment kil module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D, kills ~D~%"
            n (rsr-failures rs) failed condbrs brs phis kills)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 1) (/= phis 0) (/= kills 1))
      (error "rsxairmods: the conditional KIL did not translate"))))

;; an always KIL discards and stops the walk, so the saturating move after it is not emitted
(let* ((rs (make-rsx-air-shade))
       (address #x16000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::kil :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 1) :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (kills (rsxmods-calls sh isa.air::+ax-discard+))
         (sats (+ (rsxmods-calls sh isa.air::+ax-fmin-f32+)
                  (rsxmods-calls sh isa.air::+ax-fmax-f32+))))
    (declare (type u32 kills sats))
    (format t "rsxairmods: fragment kil always module ~D bytes, failures ~D, failed ~D, kills ~D, sats ~D~%"
            n (rsr-failures rs) failed kills sats)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= kills 1) (/= sats 0))
      (error "rsxairmods: the always KIL did not stop the walk"))))

;; a LOOP carries the registers its body writes and its count and index in header phis
(let* ((rs (make-rsx-air-shade))
       (address #x17000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 4
                                           :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment loop module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 2)
              (/= brs 2) (/= phis 4))
      (error "rsxairmods: the LOOP did not translate"))))

;; an IDX source inside a loop selects among TEX0..9 with the loop index
(let* ((rs (make-rsx-air-shade))
       (address #x18000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::loop :count 4 :start 0 :step 1 :endo 3
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 4 :idx t :areg 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0) (sels 0))
    (declare (type u32 condbrs brs phis sels))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))
        (when (= op isa.air::+ai-select+) (setq sels (+ sels 1)))))
    (format t "rsxairmods: fragment loop index module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D, selects ~D~%"
            n (rsr-failures rs) failed condbrs brs phis sels)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 2) (/= phis 3) (/= sels 10))
      (error "rsxairmods: the loop-indexed input did not translate"))))

;; REP uses the same loop lowering
(let* ((rs (make-rsx-air-shade))
       (address #x19000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::rep :count 3 :start 0 :step 0 :endo 3
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment rep module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 2) (/= phis 3))
      (error "rsxairmods: the REP did not translate"))))

;; an IFE inside a loop saves its arm state in a slot above the outer IFE depth
(let* ((rs (make-rsx-air-shade))
       (address #x1A000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 6
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::ife :cond "gt" :csw "x" :else 4 :endo 5)
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "yyyy"))
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0 :swz "xxxx"))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment loop ife module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 2)
              (/= brs 4) (/= phis 4))
      (error "rsxairmods: the IFE inside the LOOP did not translate"))))

;; two loops keep their header phis at separate depths
(let* ((rs (make-rsx-air-shade))
       (address #x1B000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 5
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 4
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment nested loop module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 2)
              (/= brs 4) (/= phis 6))
      (error "rsxairmods: the nested LOOP did not translate"))))

;; a conditional BRK leaves with the register state at the break point
(let* ((rs (make-rsx-air-shade))
       (address #x1C000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 5
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::brk :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment loop brk module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 2)
              (/= brs 3) (/= phis 4))
      (error "rsxairmods: the BRK did not translate"))))

;; two BRKs chain their exit states before the loop's normal exit
(let* ((rs (make-rsx-air-shade))
       (address #x1D000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :attr 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 6
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::brk :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::brk :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment loop brk two module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 3)
              (/= brs 4) (/= phis 5))
      (error "rsxairmods: two BRKs did not translate"))))

;; a conditional RET joins the normal end at a function exit phi
(let* ((rs (make-rsx-air-shade))
       (address #x1E000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::ret :cond "gt" :csw "x")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment ret module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 2) (/= phis 1))
      (error "rsxairmods: the RET did not translate"))))

;; an unconditional RET in a loop body closes the loop path and returns from the function
(let* ((rs (make-rsx-air-shade))
       (address #x1F000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::loop :count 2 :start 0 :step 0 :endo 4
                                           :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment loop ret module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 0)
              (/= brs 3) (/= phis 2))
      (error "rsxairmods: the RET in a loop did not translate"))))

;; a CAL inlines a non-recursive subroutine whose RET joins after the call
(let* ((rs (make-rsx-air-shade))
       (address #x20000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :setcc t :ccm 0
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::cal :cond "gt" :csw "x" :else 5)
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::nop)
                     (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::mov :dst 0 :attr 1
                                           :src0 (isa.rsx::fp-src-bits :input 0))
                     (isa.rsx::fp-assemble 'isa.rsx::ret :cond "lt eq gt")
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)) (condbrs 0) (brs 0) (phis 0))
    (declare (type u32 condbrs brs phis))
    (dotimes (j (isa.air::ash-inst-n sh))
      (let ((op (aref (isa.air::ash-inst-op sh) j)))
        (when (= op isa.air::+ai-condbr+) (setq condbrs (+ condbrs 1)))
        (when (= op isa.air::+ai-br+) (setq brs (+ brs 1)))
        (when (= op isa.air::+ai-phi+) (setq phis (+ phis 1)))))
    (format t "rsxairmods: fragment cal module ~D bytes, failures ~D, failed ~D, condbrs ~D, brs ~D, phis ~D~%"
            n (rsr-failures rs) failed condbrs brs phis)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0) (/= condbrs 1)
              (/= brs 5) (/= phis 1))
      (error "rsxairmods: the CAL did not translate"))))

;; a recursive CAL inlines to the interpreter's stack depth of 16 and then ends the lane
(let* ((rs (make-rsx-air-shade))
       (address #x21000)
       (words (isa.rsx::fp-memory-words
               (list (isa.rsx::fp-assemble 'isa.rsx::cal :cond "lt eq gt" :else 0)
                     (isa.rsx::fp-assemble 'isa.rsx::nop :end t)))))
  (loop for w in words for a from address by 4 do (core:mem-write 32 a w))
  (setf (rsr-harness rs) 1 (rsk-targets (rsr-key rs)) 1
        (rsk-shader-control (rsr-key rs)) #x40)
  (let* ((sh (rsr-sh rs)) (n (rsx-air-fp-translate rs address))
         (failed (isa.air::ais-failed sh)))
    (format t "rsxairmods: fragment cal recursive module ~D bytes, failures ~D, failed ~D~%"
            n (rsr-failures rs) failed)
    (when (or (= n 0) (/= (rsr-failures rs) 0) (/= failed 0))
      (error "rsxairmods: the recursive CAL did not translate"))))
