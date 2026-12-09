;;;; hvxfp.lisp - HVX floating point: the IEEE single, half and bfloat16 elements (sf, hf, bf).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The semantics (gen/hvx.lisp, QEMU's ext.idef) call softfloat on
;;;; env->hvx_fp_status; here they are core's IEEE primitives (docs/float.md).
;;;; Facts from QEMU [QEMUHEX] target/hexagon/mmvec/hvx_ieee_fp.c and .h,
;;;; mmvec/macros.h and cpu.c, read and written again here:
;;;;
;;;;   rounding     to nearest, ties to even, always: hvx_fp_status is never
;;;;                given USR's mode; no flags reach USR, nothing traps
;;;;   NaNs         every NaN result is the default NaN, sign 0 and all the
;;;;                fraction ones: 0x7FFFFFFF, 0x7FFF (default_nan_mode,
;;;;                set_float_default_nan_pattern 0b01111111)
;;;;   min, max     IEEE 754-2019 minimum and maximum (a NaN gives the default
;;;;                NaN, -0 < +0)
;;;;   compares     cmpgt_sf/hf: a NaN orders by its sign beyond the infinities,
;;;;                a quiet NaN beyond a signaling one; bf compares as sf
;;;;   to integers  the conversions saturate; a NaN gives the largest value
;;;;                (vcvt), or the extreme of its sign (vconv_w_sf, vconv_h_hf)
;;;;   bf16         bfloat16_to_float32 is exact (a NaN: the default one);
;;;;                f32_to_bf16 rounds the word by hand, then once more by
;;;;                float32_to_bfloat16, as QEMU writes it
;;;;
;;;; What the hardware does where QEMU and the PRM say nothing more is *unverified*.

(in-package :isa.hexagon)

;; the default NaN of HVX for a NaN R of FMT (16 or 32 bits)
(defmacro hvx-dn (fmt r)
  (let ((v (gensym "R")))
    `(let ((,v ,r)) (if (fnan-p ,fmt ,v) ,(if (eq fmt :f32) #x7FFFFFFF #x7FFF) ,v))))

;; OP of the elements A and B of FMT: 0 add, 1 sub, 2 mul, 3 min, 4 max
(defmacro hvx-fop (fmt a b op)
  `(hvx-dn ,fmt (case ,op
                  (0 (fadd ,fmt 0 ,a ,b))
                  (1 (fsub ,fmt 0 ,a ,b))
                  (2 (fmul ,fmt 0 ,a ,b))
                  (3 (fmin ,fmt ,a ,b))
                  (t (fmax ,fmt ,a ,b)))))

(defhexfn hvx-sf-op ((a (unsigned-byte 32)) (b (unsigned-byte 32)) (op (unsigned-byte 8)))
  (hvx-fop :f32 a b op))
(defhexfn hvx-hf-op ((a (unsigned-byte 32)) (b (unsigned-byte 32)) (op (unsigned-byte 8)))
  (hvx-fop :f16 (wrap 16 a) (wrap 16 b) op))
(defhexfn hvx-sf-fma ((a (unsigned-byte 32)) (b (unsigned-byte 32)) (c (unsigned-byte 32)))
  (hvx-dn :f32 (ffma :f32 0 a b c)))
(defhexfn hvx-hf-fma ((a (unsigned-byte 32)) (b (unsigned-byte 32)) (c (unsigned-byte 32)))
  (hvx-dn :f16 (ffma :f16 0 (wrap 16 a) (wrap 16 b) (wrap 16 c))))

;; conversions between the formats
(defhexfn hvx-hf-to-sf ((a (unsigned-byte 32))) (hvx-dn :f32 (fcvt :f32 :f16 0 (wrap 16 a))))
(defhexfn hvx-sf-to-hf ((a (unsigned-byte 32))) (hvx-dn :f16 (fcvt :f16 :f32 0 a)))
(defhexfn hvx-bf-to-sf ((a (unsigned-byte 32)))
  (if (fnan-p :bf16 (wrap 16 a)) #x7FFFFFFF (ash (wrap 16 a) 16)))
(defhexfn hvx-sf-to-bf ((a (unsigned-byte 32)))
  (let ((r a))
    (declare (type (unsigned-byte 32) r))
    (cond ((= (logand r #x1FFFF) #x8000))
          ((/= (logand r #x8000) 0) (setq r (wrap 32 (+ r #x8000)))))
    (when (fnan-p :f32 a) (setq r #x7FFFFFFF))
    (hvx-dn :bf16 (fcvt :bf16 :f32 0 r))))

;; the integer I to FMT, to nearest even
(defhexfn hvx-int-to-sf ((i (signed-byte 32))) (int-to-f :f32 0 i))
(defhexfn hvx-int-to-hf ((i (signed-byte 32))) (int-to-f :f16 0 i))

;; the half A to an integer of [LO, HI] in RM (0 to nearest even, 2 toward zero); a NaN gives NAN
(defmacro hvx-hf-int (a rm lo hi nan)
  (let ((v (gensym "A")))
    `(let ((,v (wrap 16 ,a)))
       (if (fnan-p :f16 ,v) ,nan (fcvt-to-int :f16 ,rm ,v ,lo ,hi)))))
(defhexfn (hvx-hf-to-uh (unsigned-byte 32)) ((a (unsigned-byte 32))) (hvx-hf-int a 0 0 65535 65535))
(defhexfn (hvx-hf-to-h (signed-byte 32)) ((a (unsigned-byte 32))) (hvx-hf-int a 0 -32768 32767 32767))
(defhexfn (hvx-hf-to-ub (unsigned-byte 32)) ((a (unsigned-byte 32))) (hvx-hf-int a 0 0 255 255))
(defhexfn (hvx-hf-to-b (signed-byte 32)) ((a (unsigned-byte 32))) (hvx-hf-int a 0 -128 127 127))
;; vconv_h_hf, vconv_w_sf: toward zero, a NaN the extreme of its sign (conv_h_hf, conv_w_sf)
(defhexfn (hvx-conv-h-hf (signed-byte 32)) ((a (unsigned-byte 32)))
  (hvx-hf-int a 2 -32768 32767 (if (= (fsign :f16 (wrap 16 a)) 1) -32768 32767)))
(defhexfn (hvx-conv-w-sf (signed-byte 32)) ((a (unsigned-byte 32)))
  (if (fnan-p :f32 a)
      (if (= (fsign :f32 a) 1) -2147483648 2147483647)
      (fcvt-to-int :f32 2 a -2147483648 2147483647)))

;; cmpgt_sf, cmpgt_hf (hvx_ieee_fp.c with float32_nan_compare): 1 if A > B
(defmacro hvx-cmpgt (fmt a b)
  `(cond ((or (fnan-p ,fmt ,a) (fnan-p ,fmt ,b))
          (if (/= (fsign ,fmt ,a) (fsign ,fmt ,b))
              (- 1 (fsign ,fmt ,a))
              (let ((r (if (or (and (fnan-p ,fmt ,a) (not (fnan-p ,fmt ,b)))
                               (and (fnan-p ,fmt ,a) (not (fsnan-p ,fmt ,a))
                                    (not (and (fnan-p ,fmt ,b) (not (fsnan-p ,fmt ,b))))))
                           1 0)))
                (if (= (fsign ,fmt ,a) 1) (- 1 r) r))))
         ((= (flt ,fmt ,b ,a) 1) 1)
         (t 0)))
(defhexfn hvx-sf-gt ((a (unsigned-byte 32)) (b (unsigned-byte 32))) (hvx-cmpgt :f32 a b))
(defhexfn hvx-hf-gt ((a (unsigned-byte 32)) (b (unsigned-byte 32)))
  (let ((a (wrap 16 a)) (b (wrap 16 b))) (hvx-cmpgt :f16 a b)))

;;; ---- the semantics' functions ------------------------------------------------------------
;;; The last argument of each softfloat call, &env->hvx_fp_status, and the rounding mode
;;; (float_round_nearest_even) and scale (0) of the _scalbn conversions are not read.

(defmacro defhvxf (name fn type nargs &rest extra)
  (let ((args (loop for i below nargs collect (intern (format nil "A~D" i)))))
    `(defcprim ,name (,@args &rest ignore)
       (declare (ignore ignore))
       (values (list* 'mcall ',fn (append (mapcar (lambda (a) (list 'wrap 32 (cs-expr a))) (list ,@args)) ',extra))
               ,type))))

(defhvxf float32_add hvx-sf-op :u32 2 0)
(defhvxf float32_sub hvx-sf-op :u32 2 1)
(defhvxf float32_mul hvx-sf-op :u32 2 2)
(defhvxf float32_min hvx-sf-op :u32 2 3)
(defhvxf float32_max hvx-sf-op :u32 2 4)
(defhvxf float16_add hvx-hf-op :u16 2 0)
(defhvxf float16_sub hvx-hf-op :u16 2 1)
(defhvxf float16_mul hvx-hf-op :u16 2 2)
(defhvxf float16_min hvx-hf-op :u16 2 3)
(defhvxf float16_max hvx-hf-op :u16 2 4)
(defhvxf float32_muladd hvx-sf-fma :u32 3)
(defhvxf float16_muladd hvx-hf-fma :u16 3)
(defhvxf f16_to_f32 hvx-hf-to-sf :u32 1)
(defhvxf f32_to_f16 hvx-sf-to-hf :u16 1)
(defhvxf f32_to_bf16 hvx-sf-to-bf :u16 1)
(defhvxf conv_w_sf hvx-conv-w-sf :s32 1)
(defhvxf conv_h_hf hvx-conv-h-hf :s16 1)
(defhvxf float16_to_uint16_scalbn hvx-hf-to-uh :u16 1)
(defhvxf float16_to_int16_scalbn hvx-hf-to-h :s16 1)
(defhvxf float16_to_uint8_scalbn hvx-hf-to-ub :u8 1)
(defhvxf float16_to_int8_scalbn hvx-hf-to-b :s8 1)
(defhvxf fCMPGT_SF hvx-sf-gt :u32 2)
(defhvxf fCMPGT_HF hvx-hf-gt :u32 2)

;; the sign-bit operations: exact, NaNs too
(defcprim float32_chs (a &rest ignore) (declare (ignore ignore)) (values `(logxor (wrap 32 ,(cs-expr a)) #x80000000) :u32))
(defcprim float32_abs (a &rest ignore) (declare (ignore ignore)) (values `(logand (wrap 32 ,(cs-expr a)) #x7FFFFFFF) :u32))
(defcprim float16_chs (a &rest ignore) (declare (ignore ignore)) (values `(logxor (wrap 16 ,(cs-expr a)) #x8000) :u16))
(defcprim float16_abs (a &rest ignore) (declare (ignore ignore)) (values `(logand (wrap 16 ,(cs-expr a)) #x7FFF) :u16))
(defcprim float16_val (a) (values `(wrap 16 ,(cs-expr a)) :u16))

;; the integer conversions: the element as its signed or unsigned type
(defcprim int32_to_float32 (a &rest ignore) (declare (ignore ignore))
  (values `(mcall hvx-int-to-sf (sext 32 ,(cs-expr a))) :u32))
(defcprim int16_to_float16 (a &rest ignore) (declare (ignore ignore))
  (values `(mcall hvx-int-to-hf (sext 16 ,(cs-expr a))) :u16))
(defcprim int64_to_float16_scalbn (a &rest ignore) (declare (ignore ignore))
  (multiple-value-bind (f ft) (cs-expr a) (values `(mcall hvx-int-to-hf ,(ct-conv ft :s32 f)) :u16)))
(defcprim uint64_to_float16_scalbn (a &rest ignore) (declare (ignore ignore))
  (multiple-value-bind (f ft) (cs-expr a) (values `(mcall hvx-int-to-hf ,(ct-conv ft :s32 f)) :u16)))

;; fCMPGT_BF: the halves as the high halves of singles (macros.h)
(defcprim fCMPGT_BF (a b)
  (values `(mcall hvx-sf-gt (ash (wrap 16 ,(cs-expr a)) 16) (ash (wrap 16 ,(cs-expr b)) 16)) :u32))

;; the products and sums of halves in single precision (hvx_ieee_fp.c, .h)
(defcprim fp_mult_sf_hf (a b &rest ignore) (declare (ignore ignore))
  (values `(mcall hvx-sf-op (mcall hvx-hf-to-sf (wrap 32 ,(cs-expr a))) (mcall hvx-hf-to-sf (wrap 32 ,(cs-expr b))) 2) :u32))
(defcrw fp_vdmpy (a1 a2 a3 a4 st)
  `(float32_add (fp_mult_sf_hf ,a1 ,a3 ,st) (fp_mult_sf_hf ,a2 ,a4 ,st) ,st))
(defcrw bf16_to_f32 (a) a)
(defcprim hex_bf16_to_f32 (a) (values `(mcall hvx-bf-to-sf (wrap 32 ,(cs-expr a))) :u32))
(defcrw fp_add_sf_bf (a b) `(float32_add (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b)))
(defcrw fp_sub_sf_bf (a b) `(float32_sub (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b)))
(defcrw fp_mult_sf_bf (a b) `(float32_mul (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b)))
(defcrw fp_mult_sf_bf_acc (a b c) `(float32_muladd (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b) ,c))
(defcrw fp_min_bf (a b) `(f32_to_bf16 (float32_min (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b))))
(defcrw fp_max_bf (a b) `(f32_to_bf16 (float32_max (hex_bf16_to_f32 ,a) (hex_bf16_to_f32 ,b))))
