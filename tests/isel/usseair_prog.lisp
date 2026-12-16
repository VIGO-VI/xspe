;;;; usseair_prog.lisp - a USSE program's copies into an AIR module, and its clip position exported.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The four words are the vertex program of tests/sys/vita/gxm.s, which the ISA's interpreter
;;;; writes to out words 0..3 as (0, 0, 0, 1): O0 = x, O1 = y, O2 = z, O3 = w, one word each. This
;;;; checks the translator's own bookkeeping (four instructions, no refusal, the module finished,
;;;; the position exported). The position's value is proved where it is drawn, by a pixel.

(in-package :isel)

(defun usseair-put (at w)
  (declare (type u32 at) (type (unsigned-byte 64) w))
  (mem-write 64 at w :le)
  nil)

(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x100)
       (len 0))
  (declare (type u32 at len))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at #x3800052183000000)          ; vmov.f32 o0.xy, pa0.xy
  (usseair-put (+ at 8) #x3802052181040000)    ; vmov.f32 o2.x, #0
  (usseair-put (+ at 16) #x3802052182040040)   ; vmov.f32 o3.x, #1
  (usseair-put (+ at 24) #x3800052183080080)   ; vmov.f32 o4.xy, pa4.xy
  (setq len (usseair-program sh at 4 0 0))
  (format t "usseairt: steps ~d refused ~d why ~d module ~d~%"
          *usseair-steps* *usseair-refused* *usseair-why* len)
  ;; the ids themselves shift with any emission change, so the golden records that four words and
  ;; the exported position were set, not their numbers
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (c 4)
      (when (/= (aref *usseair-bank* (+ (* 2 256) c)) 0) (setq n (+ n 1))))
    (format t "out words set ~d exported ~d~%" n (if (= *usseair-out* 0) 0 1))
    (unless (and (= n 4) (/= *usseair-out* 0))
      (error "usseairt: the position's words were not all written")))
  (when (or (/= *usseair-steps* 4) (/= *usseair-refused* 0) (/= *usseair-why* 0)
            (= len 0) (= *usseair-out* 0))
    (error "usseairt: the program did not translate")))

;; The fragment program of tests/sys/vita/gxm.s (gxp_fc): its GXP flags read the pixel's colour
;; (bit 7), so the translator preloads the OUT bank's four words from the AIR colour input; the
;; four VMOVs then write PA0..PA3 with red and blue swapped, and the export reads the parameter bank.
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x300)
       (len 0)
       (n 0)
       (m 0))
  (declare (type u32 at len n m))
  (setf (sif-out-used iface) 1
        (sif-reads-color iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseair-put at #x3800052241000040)          ; vmov.f32 pa0.x, o2.x
  (usseair-put (+ at 8) #x3800052242000000)    ; vmov.f32 pa0.y, o0.y (pa1 := o1)
  (usseair-put (+ at 16) #x3800052241040000)   ; vmov.f32 pa2.x, o0.x
  (usseair-put (+ at 24) #x3800052242040040)   ; vmov.f32 pa2.y, o2.y (pa3 := o3)
  (setq len (usseair-program sh at 4 1 0))
  (let ((w0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (w1 (aref *usseair-bank* (+ (* 2 256) 1)))
        (w2 (aref *usseair-bank* (+ (* 2 256) 2)))
        (w3 (aref *usseair-bank* (+ (* 2 256) 3))))
    (declare (type u32 w0 w1 w2 w3))
    (dotimes (c 4)
      (when (/= (aref *usseair-bank* (+ (* 2 256) c)) 0) (setq n (+ n 1)))
      (when (/= (aref *usseair-bank* (+ (* 1 256) c)) 0) (setq m (+ m 1))))
    (format t "usseairt fragment colour: steps ~d refused ~d module ~d out words ~d pa words ~d~%"
            *usseair-steps* *usseair-refused* len n m)
    ;; each word is an extract of the colour input parameter: without the preload the VMOVs
    ;; read casts of a zero constant instead
    (let ((col (isa.air::ash-color-in-handle sh)) (ok 1))
      (declare (type u32 col ok))
      (dolist (w (list w0 w1 w2 w3))
        (declare (type u32 w))
        (when (or (< w 1000)
                  (/= (aref (isa.air::ash-inst-op sh) (- w 1000)) isa.air::+ai-extractelt+)
                  (/= (aref (isa.air::ash-inst-a0 sh) (- w 1000)) col))
          (setq ok 0)))
      (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= n 4) (= m 4) (/= len 0)
                   (= ok 1))
        (error "usseairt: the colour-reading fragment did not translate")))))

;; The fragment program of tests/sys/vita/gxm.s (gxp_fa): four literal writes to PA0..PA3, whose
;; export reads the parameter bank at the header's output register (0 here). The literal's three
;; fields must come out as the words the program means.
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x200)
       (len 0)
       (n 0))
  (declare (type u32 at len n))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseair-put at #xFC20F1C200000000)          ; limm pa0, #0x3F800000
  (usseair-put (+ at 8) #xFC20F18200208081)    ; limm pa1, #0x3F008081
  (usseair-put (+ at 16) #xFC20F14200408081)   ; limm pa2, #0x3E808081
  (usseair-put (+ at 24) #xFC20F1C200600000)   ; limm pa3, #0x3F800000
  (setq len (usseair-program sh at 4 1 0))
  (dotimes (c 4)
    (when (/= (aref *usseair-bank* (+ (* 1 256) c)) 0) (setq n (+ n 1))))
  (let ((bits (logior (ash (ldb (byte 6 44) #xFC20F1C200000000) 26)
                      (ash (ldb (byte 5 36) #xFC20F1C200000000) 21)
                      (ldb (byte 21 0) #xFC20F1C200000000))))
    (format t "usseairt fragment: steps ~d refused ~d module ~d pa words set ~d literal #x~8,'0x~%"
            *usseair-steps* *usseair-refused* len n bits)
    (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= n 4) (/= len 0)
                 (= bits #x3F800000))
      (error "usseairt: the fragment program did not translate")))
)

;; a V16NMAD instruction: its f16 sources are widened and the f32 result narrowed and packed
;; two halves per bank word
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x500)
       (len 0)
       (w (apply #'isa.usse:usse-assemble 'isa.usse::v16nmad-mul
                 (append (list :mask 15 :dest-bank 1 :dest-n 0
                               :src1-bank 2 :src1-n 0 :src1-ext 0
                               :src2-bank 2 :src2-n 2 :src2-ext 0
                               :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                         (isa.usse::nmad-swizzle "xyzw")))))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w)
  (setq len (usseair-program sh at 1 0 0))
  (let ((w0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (w1 (aref *usseair-bank* (+ (* 2 256) 1))))
    (declare (type u32 w0 w1))
    (format t "usseairt v16nmad: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= w0 0) (/= w1 0))
      (error "usseairt: the V16NMAD instruction did not translate"))))

;; the cross-lane dot operations: V32NMAD-DOT and V16NMAD-DOT sum the four source lanes in
;; order, and VDP sums the three or four components the mask names into each destination lane
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x600)
       (len 0)
       (w0 (apply #'isa.usse:usse-assemble 'isa.usse::v32nmad-dot
                  (append (list :mask 15 :dest-bank 1 :dest-n 0
                                :src1-bank 2 :src1-n 0 :src1-ext 0
                                :src2-bank 2 :src2-n 2 :src2-ext 0
                                :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                          (isa.usse::nmad-swizzle "xyzw"))))
       (w1 (apply #'isa.usse:usse-assemble 'isa.usse::v16nmad-dot
                  (append (list :mask 15 :dest-bank 1 :dest-n 4
                                :src1-bank 2 :src1-n 0 :src1-ext 0
                                :src2-bank 2 :src2-n 2 :src2-ext 0
                                :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                          (isa.usse::nmad-swizzle "xyzw"))))
       (w2 (isa.usse:usse-assemble 'isa.usse::vdp
                                   :mask 1 :dest-bank 1 :dest-n 2 :src1-bank 2 :src1-n 4
                                   :src1-swiz-x 0 :src1-swiz-y 1 :src1-swiz-z 2 :src1-swiz-w 3
                                   :gpi0-swiz 4 :opcode2 1)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1 w2))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (usseair-put (+ at 16) w2)
  (setq len (usseair-program sh at 3 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (d1 (aref *usseair-bank* (+ (* 2 256) 8)))
        (d2 (aref *usseair-bank* (+ (* 2 256) 4))))
    (declare (type u32 d0 d1 d2))
    (format t "usseairt dot: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 3) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0) (/= d1 0) (/= d2 0))
      (error "usseairt: the dot instructions did not translate"))))

;; VDUAL: an add into the unified out bank and a reciprocal into an internal register
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x700)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::vdual
                                  :comp-count-type 1 :op1 4 :op1-ext 1 :op2 7 :prim-ustore 1
                                  :src-config 2 :gpi0-slot-num 0 :gpi0-swiz 4 :gpi1-slot-num 1
                                  :gpi1-swiz 4 :unified-store-slot-bank 2 :unified-store-swiz 4
                                  :prim-dest-bank 1 :prim-dest-num 0 :prim-dest-num-gpi 2
                                  :write-mask-non-gpi 7)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w)
  (setq len (usseair-program sh at 1 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 1 256) 0))))
    (declare (type u32 d0))
    (format t "usseairt vdual: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0))
      (error "usseairt: the VDUAL instruction did not translate"))))

;; the derivative NMADs in a fragment shader emit the screen-space derivative of their source
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x800)
       (len 0)
       (w0 (apply #'isa.usse:usse-assemble 'isa.usse::v32nmad-dsx
                  (append (list :mask 15 :dest-bank 1 :dest-n 0
                                :src1-bank 2 :src1-n 0 :src1-ext 0
                                :src2-bank 2 :src2-n 2 :src2-ext 0
                                :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                          (isa.usse::nmad-swizzle "xyzw"))))
       (w1 (apply #'isa.usse:usse-assemble 'isa.usse::v16nmad-dsy
                  (append (list :mask 15 :dest-bank 1 :dest-n 4
                                :src1-bank 2 :src1-n 0 :src1-ext 0
                                :src2-bank 2 :src2-n 2 :src2-ext 0
                                :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                          (isa.usse::nmad-swizzle "xyzw")))))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 1 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (d1 (aref *usseair-bank* (+ (* 2 256) 8))))
    (declare (type u32 d0 d1))
    (format t "usseairt derivative: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0) (/= d1 0))
      (error "usseairt: the derivative instructions did not translate"))))

;; VPCK: f32 source components packed into u8 bytes in the out bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x900)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::vpck
                                  :src-fmt 6 :dest-fmt 0 :scale 1 :mask 15
                                  :src1-bank 2 :src1-n 0 :src2-bank 2 :src2-n 0
                                  :sel1 1 :sel2 2 :sel3 3 :dest-bank 1 :dest-n 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w)
  (setq len (usseair-program sh at 1 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0))))
    (declare (type u32 d0))
    (format t "usseairt vpck: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0))
      (error "usseairt: the VPCK instruction did not translate"))))

;; SOP2: two u8 colours combined into four bytes of the out bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xA00)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::sop2
                                  :src1-bank 2 :src1-n 16 :src2-bank 2 :src2-n 17
                                  :dest-bank 1 :dest-n 0 :cmod1 1 :csel1 0 :csel2 2
                                  :amod1 1 :asel1 0 :asel2 2 :cop 0 :aop 3)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w)
  (setq len (usseair-program sh at 1 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0))))
    (declare (type u32 d0))
    (format t "usseairt sop2: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0))
      (error "usseairt: the SOP2 instruction did not translate"))))

;; SOP2M and SOP3 into the out bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xB00)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::sop2m
                                   :src1-bank 2 :src1-n 2 :src2-bank 2 :src2-n 3
                                   :dest-bank 1 :dest-n 0 :mod1 1 :mod2 0 :cop 0 :aop 1
                                   :wmask 15 :sel1 2 :sel2 6))
       (w1 (isa.usse:usse-assemble 'isa.usse::sop3
                                   :src0-bank 1 :src0-n 8 :src1-bank 2 :src1-n 9
                                   :src2-bank 2 :src2-n 10 :dest-bank 1 :dest-n 1 :cop 0
                                   :aop 1 :cmod1 1 :cmod2 0 :amod1 1 :asel1 2 :csel1 2
                                   :csel2 4 :dmod 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (d1 (aref *usseair-bank* (+ (* 2 256) 1))))
    (declare (type u32 d0 d1))
    (format t "usseairt sop2m-sop3: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0) (/= d1 0))
      (error "usseairt: the SOP2M and SOP3 instructions did not translate"))))

;; I8MAD and I8MAD2 into the out bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xC00)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::i8mad
                                   :src0-bank 1 :src0-n 0 :src1-bank 2 :src1-n 1
                                   :src2-bank 2 :src2-n 2 :dest-bank 1 :dest-n 0 :csel0 2
                                   :csel1 1 :csel2 0 :asel0 1 :src0-neg 1 :saturated 1))
       (w1 (isa.usse:usse-assemble 'isa.usse::i8mad2
                                   :src0-bank 1 :src0-n 3 :src1-bank 2 :src1-n 4
                                   :src2-bank 2 :src2-n 5 :dest-bank 1 :dest-n 1 :csel0 1
                                   :csel1 0 :csel2 1 :asel0 0 :src0-neg 1 :saturated 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0)))
        (d1 (aref *usseair-bank* (+ (* 2 256) 1))))
    (declare (type u32 d0 d1))
    (format t "usseairt i8mad: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0) (/= d1 0))
      (error "usseairt: the I8MAD and I8MAD2 instructions did not translate"))))

;; PHAS, NOP and SPEC do nothing to one invocation and are counted as steps
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xD00)
       (len 0))
  (declare (type u32 at len))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at #x3800052183000000)
  (usseair-put (+ at 8) (isa.usse:usse-assemble 'isa.usse::nop))
  (usseair-put (+ at 16) (isa.usse:usse-assemble 'isa.usse::phas))
  (usseair-put (+ at 24) (isa.usse:usse-assemble 'isa.usse::spec :category 1))
  (setq len (usseair-program sh at 4 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0))))
    (declare (type u32 d0))
    (format t "usseairt noop: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0))
      (error "usseairt: the PHAS, NOP and SPEC instructions did not translate"))))

;; SMLSI and SMBO set the increments a following copy reads
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xE00)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::smlsi :src1-mode 1 :src1-inc 1))
       (w1 (isa.usse:usse-assemble 'isa.usse::smbo :src1-offset 1))
       (w2 (isa.usse:usse-assemble 'isa.usse::vmov
                                   :data-type 5 :dest-bank 1 :dest-n 0 :src1-bank 2
                                   :src1-n 0 :src1-ext 0 :src0-swiz 4 :mask 15)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1 w2))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (usseair-put (+ at 16) w2)
  (setq len (usseair-program sh at 3 0 0))
  (let ((d0 (aref *usseair-bank* (+ (* 2 256) 0))))
    (declare (type u32 d0))
    (format t "usseairt smlsi: steps ~d refused ~d why ~d module ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len)
    (unless (and (= *usseair-steps* 3) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (/= d0 0))
      (error "usseairt: the SMLSI and SMBO instructions did not translate"))))

;; a repeated copy writes every repeat
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #xF00)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::smbo :dest-offset 1 :src1-offset 1))
       (w1 (isa.usse:usse-assemble 'isa.usse::vmov
                                   :data-type 5 :repeat-count 1 :dest-bank 1 :dest-n 4
                                   :src1-bank 2 :src1-n 4 :src0-swiz 4 :mask 3)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseair-put at w0)
  (usseair-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 0 0))
  (let ((n 0))
    (declare (type u32 n))
    (dotimes (c 32)
      (when (/= (aref *usseair-bank* (+ (* 2 256) c)) 0) (setq n (+ n 1))))
    (format t "usseairt repeat: steps ~d refused ~d why ~d module ~d out words ~d~%"
            *usseair-steps* *usseair-refused* *usseair-why* len n)
    (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
                 (/= len 0) (> n 0))
      (error "usseairt: the repeated copy did not translate"))))

;; unsupported opcodes and a guard predicate are refused, counted, and stop the program
(let ((cases (list (cons "unused" (ash #b10110 59))
                   (cons "pred" #x3900052183000000))))
  (dolist (c cases)
    (let* ((sh (isa.air:make-air-shader))
           (iface (isa.air::ash-iface sh))
           (at #x400)
           (len 0)
           (n 0))
      (declare (type u32 at len n))
      (setf (sif-out-used iface) 1)
      (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
      (isa.air::ais-begin-vertex sh iface)
      (usseair-put at (cdr c))
      (setq len (usseair-program sh at 1 0 0))
      (format t "usseairt refusal ~A: steps ~d refused ~d why ~d module ~d~%"
              (car c) *usseair-steps* *usseair-refused* *usseair-why* len)
      (unless (and (= *usseair-steps* 0) (= *usseair-refused* 1) (= *usseair-why* 2) (= len 0))
        (error "usseairt: ~A was not refused by name" (car c))))))
