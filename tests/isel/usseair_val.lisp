;;;; usseair_val.lisp - USSE test programs translated to AIR MTLB (isel_ussair_val).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The vertex and two fragment programs of tests/sys/vita/gxm.s, as
;;;; tests/isel/usseair_prog.lisp encodes them, written as MTLB libraries for
;;;; the common offline and device validation script (airval.cmake).

(in-package :isel)

(defvar *air-val-out-dir* nil "When bound to a directory path, write MTLB libraries there.")

(defun airval-save (name sh n)
  (declare (type isa.air:air-shader sh) (type u32 n))
  (unless (and *air-val-out-dir* (> n 0) (= (isa.air::ais-failed sh) 0))
    (error "usseair_val: ~A did not finish" name))
  (let ((buf (isa.air::air-mtlb-bytes (isa.air::ash-mtlb sh))))
    (with-open-file (f (concatenate 'string *air-val-out-dir* "/" name ".metallib")
                       :direction :output :if-exists :supersede
                       :element-type '(unsigned-byte 8))
      (dotimes (i n) (write-byte (aref buf i) f))))
  (format t "usseair_val: ~A ~D bytes~%" name n))

(defun usseval-put (at w)
  (declare (type u32 at) (type (unsigned-byte 64) w))
  (core:mem-write 64 at w :le)
  nil)

;;; vertex program: O0 = x, O1 = y, O2 = z, O3 = w, one word each
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x100)
       (len 0))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot position) 0)
  (isa.air::ais-begin-vertex sh iface)
  (usseval-put at #x3800052183000000)
  (usseval-put (+ at 8) #x3802052181040000)
  (usseval-put (+ at 16) #x3802052182040040)
  (usseval-put (+ at 24) #x3800052183080080)
  (setq len (usseair-program sh at 4 0 0))
  (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the vertex program did not translate"))
  (airval-save "vs" sh len))

;;; fragment program that reads the pixel colour and writes the parameter bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x300)
       (len 0))
  (setf (sif-out-used iface) 1
        (sif-reads-color iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at #x3800052241000040)
  (usseval-put (+ at 8) #x3800052242000000)
  (usseval-put (+ at 16) #x3800052241040000)
  (usseval-put (+ at 24) #x3800052242040040)
  (setq len (usseair-program sh at 4 1 0))
  (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the colour fragment did not translate"))
  (airval-save "fs" sh len))

;;; fragment program with four literal writes
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x200)
       (len 0))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at #xFC20F1C200000000)
  (usseval-put (+ at 8) #xFC20F18200208081)
  (usseval-put (+ at 16) #xFC20F14200408081)
  (usseval-put (+ at 24) #xFC20F1C200600000)
  (setq len (usseair-program sh at 4 1 0))
  (unless (and (= *usseair-steps* 4) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the literal fragment did not translate"))
  (airval-save "fslit" sh len))

;;; fragment program with a V16NMAD instruction: packed f16 bank reads widened and the result
;;; narrowed and packed back into two words of the output bank
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x400)
       (len 0)
       (w (apply #'isa.usse:usse-assemble 'isa.usse::v16nmad-add
                 (append (list :mask 15 :dest-bank 1 :dest-n 0
                               :src1-bank 2 :src1-n 0 :src1-ext 0
                               :src2-bank 2 :src2-n 2 :src2-ext 0
                               :src1-mod 0 :src2-mod 0 :src2-swiz 4)
                         (isa.usse::nmad-swizzle "xyzw")))))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the V16NMAD fragment did not translate"))
  (airval-save "fs16" sh len))

;;; fragment program with the V32NMAD-DSX and V16NMAD-DSY derivatives
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x480)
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
  (usseval-put at w0)
  (usseval-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 1 0))
  (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the derivative fragment did not translate"))
  (airval-save "fsdv" sh len))

;;; fragment program with I8MAD and I8MAD2
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x500)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::i8mad
                                   :src0-bank 1 :src0-n 0 :src1-bank 2 :src1-n 1
                                   :src2-bank 2 :src2-n 2 :dest-bank 1 :dest-n 0
                                   :csel0 2 :csel1 1 :csel2 0 :asel0 1 :src0-neg 1
                                   :saturated 1))
       (w1 (isa.usse:usse-assemble 'isa.usse::i8mad2
                                   :src0-bank 1 :src0-n 3 :src1-bank 2 :src1-n 4
                                   :src2-bank 2 :src2-n 5 :dest-bank 1 :dest-n 1
                                   :csel0 1 :csel1 0 :csel2 1 :asel0 0 :src0-neg 1
                                   :cmod1 1 :saturated 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w0)
  (usseval-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 1 0))
  (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the I8MAD fragment did not translate"))
  (airval-save "fsimad" sh len))

;;; fragment program that discards the invocation
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x580)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::kill)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the KILL fragment did not translate"))
  (airval-save "fskill" sh len))

;;; fragment program with a VLDST load and store through the data buffer
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x700)
       (len 0)
       (w0 (isa.usse:usse-assemble 'isa.usse::vldst
                                   :op 1 :data-type 0 :mask-count 1 :moe-expand 0
                                   :primattr 0 :src0-bank 0 :src0-n 0
                                   :src1-bank 2 :src1-ext 1 :src1-n 0
                                   :src2-bank 0 :src2-n 0 :dest-n 0))
       (w1 (isa.usse:usse-assemble 'isa.usse::vldst
                                   :op 2 :data-type 0 :mask-count 0 :moe-expand 0
                                   :primattr 0 :src0-bank 0 :src0-n 0
                                   :src1-bank 2 :src1-ext 1 :src1-n 0
                                   :src2-bank 0 :src2-n 0 :dest-n 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w0 w1))
  (setf (sif-out-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w0)
  (usseval-put (+ at 8) w1)
  (setq len (usseair-program sh at 2 1 0))
  (unless (and (= *usseair-steps* 2) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0) (> (isa.air::ash-param-n sh) 0)
               (= (aref (isa.air::ash-param-kind sh) 0) isa.air::+ap-buf-dev-rw+)
               (= (aref (isa.air::ash-param-slot sh) 0) isa.air::+air-data-buffer-slot+))
    (error "usseair_val: the VLDST fragment did not translate"))
  (airval-save "fsvld" sh len))

;;; fragment program with a 2D texture sample
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x640)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::smp
                                  :dim 1 :fconv 3 :src0-bank 1 :src0-n 0
                                  :src1-bank 3 :src1-n 2 :dest-bank 0 :dest-n 8)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (usseair-clear-textures)
  (usseair-bind-texture 4 0 #x0C000000)
  (setf (sif-out-used iface) 1
        (sif-sampler-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (setf (aref (sif-sampler-dim iface) 0) (gfx-code shade-dim dim-2d))
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0)
               (> (aref (isa.air::ash-ext-used sh)
                        isa.air::+ax-sample2d-v4f32+) 0))
    (error "usseair_val: the SMP fragment did not translate"))
  (airval-save "fssmp" sh len))

;;; fragment program with a 2D texture gather
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x680)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::smp
                                  :dim 1 :sb-mode 1 :fconv 3 :src0-bank 1 :src0-n 0
                                  :src1-bank 3 :src1-n 2 :dest-bank 0 :dest-n 8)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (usseair-clear-textures)
  (usseair-bind-texture 4 0 #x0C000000)
  (setf (sif-out-used iface) 1
        (sif-sampler-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (setf (aref (sif-sampler-dim iface) 0) (gfx-code shade-dim dim-2d))
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0)
               (> (aref (isa.air::ash-ext-used sh)
                        isa.air::+ax-gather-tex2d+) 0))
    (error "usseair_val: the SMP gather fragment did not translate"))
  (airval-save "fssgth" sh len))

;;; fragment program with a cube texture sample and bias
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x6c0)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::smp
                                  :dim 2 :lod-mode 1 :fconv 3 :src0-bank 1 :src0-n 0
                                  :src1-bank 3 :src1-n 2 :src2-bank 0 :src2-n 0
                                  :dest-bank 0 :dest-n 8)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (usseair-clear-textures)
  (usseair-bind-texture 4 0 #x0C000000)
  (setf (sif-out-used iface) 1
        (sif-sampler-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (setf (aref (sif-sampler-dim iface) 0) (gfx-code shade-dim dim-cube))
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0)
               (> (aref (isa.air::ash-ext-used sh)
                        isa.air::+ax-sample-cube+) 0))
    (error "usseair_val: the cube bias fragment did not translate"))
  (airval-save "fsscb" sh len))

;;; fragment program with a cube texture gradient
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x6e0)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::smp
                                  :dim 2 :lod-mode 3 :fconv 3 :src0-bank 1 :src0-n 0
                                  :src1-bank 3 :src1-n 2 :src2-bank 0 :src2-n 0
                                  :dest-bank 0 :dest-n 8)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (usseair-clear-textures)
  (usseair-bind-texture 4 0 #x0C000000)
  (setf (sif-out-used iface) 1
        (sif-sampler-used iface) 1)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (setf (aref (sif-sampler-dim iface) 0) (gfx-code shade-dim dim-cube))
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0)
               (> (aref (isa.air::ash-ext-used sh)
                        isa.air::+ax-sample-cube-grad+) 0))
    (error "usseair_val: the cube gradient fragment did not translate"))
  (airval-save "fsscg" sh len))

;;; fragment program that writes the depth output
(let* ((sh (isa.air:make-air-shader))
       (iface (isa.air::ash-iface sh))
       (at #x600)
       (len 0)
       (w (isa.usse:usse-assemble 'isa.usse::depthf :src0-bank 1 :src0-n 0)))
  (declare (type u32 at len) (type (unsigned-byte 64) w))
  (setf (sif-out-used iface) 3)
  (shade-iface-output iface 0 (gfx-code shade-slot color) 0)
  (shade-iface-output iface 1 (gfx-code shade-slot depth) 0)
  (isa.air::ais-begin-fragment sh iface)
  (usseval-put at w)
  (setq len (usseair-program sh at 1 1 0))
  (unless (and (= *usseair-steps* 1) (= *usseair-refused* 0) (= *usseair-why* 0)
               (> len 0))
    (error "usseair_val: the DEPTHF fragment did not translate"))
  (airval-save "fsdepth" sh len))
