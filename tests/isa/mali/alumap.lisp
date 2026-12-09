;;;; alumap.lisp - how Mesa's panfrost compiler writes each NIR operation in Mali instructions, run through src/isa/mali/alu.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; *MALI-ALU-MAP* is bifrost_compile.c's bi_emit_alu ([MESABI]) as data, with what later passes make of it
;;;; (bi_lower_opt_instruction_helper: FABSNEG and FCLAMP as FADD x, -0; va_lower_isel: FCMP and ICMP as their
;;;; _OR forms with a zero third source, a MUX as a CSEL): (NIR-OPERATION KIND EXPRESSION ...), each
;;;; expression one way Mesa writes it, over the operation's operands s0, s1, s2:
;;;;
;;;;   (i "FADD.f32" A B [:round R] [:clamp C] ...)   the instruction (alu.lisp's name), its modifiers; an
;;;;                                     operand (:neg A), (:abs A), (:h0 A), (:not A) ... carries that modifier
;;;;   (lo E)                            E's low 16 bits: a 16-bit value is lane 0 of a v2 instruction
;;;;   (pick E32 E16)                    by the operation's width
;;;;   (isa EVA EBI)                     Valhall's way, Bifrost's
;;;;   (v11 EOLD ENEW)                   before v11, from v11 (v11 removed FROUND.v2f16, F16_TO_S32 ...:
;;;;                                     nir_lower_bit_size and bifrost_nir_algebraic write them in 32 bits)
;;;;   (fround-flush E)                  v11 under a mode that flushes 32 bits: FLUSH.f32 E with ftz (bi_emit_alu)
;;;;   nz                                bi_negzero(), the register #x80000000; as a v2f16 operand read through
;;;;                                     :h11 (*assumed*: its high half in both lanes, -0, which Mesa's fneg of +0
;;;;                                     needs; the judge says whether that holds)
;;;;
;;;; KIND says how a result is compared (tests/isa/alujudge.lisp): :int, :f32, :f16, :f. A way an
;;;; architecture lacks an instruction of is dropped; (ALU-WAYS-OF op w) is the ways left, each a function of
;;;; (s0 s1 s2) under the mode *MALI-JUDGE-FTZ*.

(in-package :isa.mali)

(defparameter *mali-alu-map*
  '(("fadd" :f (pick (i "FADD.f32" s0 s1) (lo (i "FADD.v2f16" s0 s1))))
    ("fmul" :f (pick (i "FMA.f32" s0 s1 nz) (lo (i "FMA.v2f16" s0 s1 (:h11 nz)))))
    ("ffma" :f (pick (i "FMA.f32" s0 s1 s2) (lo (i "FMA.v2f16" s0 s1 s2))))
    ("fneg" :f (pick (i "FADD.f32" (:neg s0) nz) (lo (i "FADD.v2f16" (:neg s0) (:h11 nz)))))
    ("fabs" :f (pick (i "FADD.f32" (:abs s0) nz) (lo (i "FADD.v2f16" (:abs s0) (:h11 nz)))))
    ("fsat" :f (pick (i "FADD.f32" s0 nz :clamp :clamp-0-1) (lo (i "FADD.v2f16" s0 (:h11 nz) :clamp :clamp-0-1))))
    ("fsat_signed" :f (pick (i "FADD.f32" s0 nz :clamp :clamp-m1-1) (lo (i "FADD.v2f16" s0 (:h11 nz) :clamp :clamp-m1-1))))
    ("fclamp_pos" :f (pick (i "FADD.f32" s0 nz :clamp :clamp-0-inf) (lo (i "FADD.v2f16" s0 (:h11 nz) :clamp :clamp-0-inf))))
    ("fmin" :f (pick (i "FMIN.f32" s0 s1) (lo (i "FMIN.v2f16" s0 s1))))
    ("fmax" :f (pick (i "FMAX.f32" s0 s1) (lo (i "FMAX.v2f16" s0 s1))))
    ("feq_pan" :int (fcmp :eq))
    ("fneu_pan" :int (fcmp :ne))
    ("flt_pan" :int (fcmp :lt))
    ("fge_pan" :int (fcmp :ge))
    ("fround_even" :f (fround :none))
    ("fceil" :f (fround :rtp))
    ("ffloor" :f (fround :rtn))
    ("ftrunc" :f (fround :rtz))
    ("iadd" :int (pick (i "IADD.s32" s0 s1) (lo (i "IADD.v2s16" s0 s1))))
    ("iadd_sat" :int (pick (i "IADD.s32" s0 s1 :saturate 1) (lo (i "IADD.v2s16" s0 s1 :saturate 1))))
    ("uadd_sat" :int (pick (i "IADD.u32" s0 s1 :saturate 1) (lo (i "IADD.v2u16" s0 s1 :saturate 1))))
    ("isub" :int (pick (i "ISUB.s32" s0 s1) (lo (i "ISUB.v2s16" s0 s1))))
    ("isub_sat" :int (pick (i "ISUB.s32" s0 s1 :saturate 1) (lo (i "ISUB.v2s16" s0 s1 :saturate 1))))
    ("usub_sat" :int (pick (i "ISUB.u32" s0 s1 :saturate 1) (lo (i "ISUB.v2u16" s0 s1 :saturate 1))))
    ("ineg" :int (pick (i "ISUB.s32" 0 s0) (lo (i "ISUB.v2s16" 0 s0))))
    ("imul" :int (pick (i "IMUL.i32" s0 s1) (lo (i "IMUL.v2i16" s0 s1))))
    ("iabs" :int (pick (i "IABS.s32" s0) (lo (i "IABS.v2s16" s0))))
    ("imin" :int (pick (i "CSEL.s32" s0 s1 s0 s1 :cmpf :lt) (lo (i "CSEL.v2s16" s0 s1 s0 s1 :cmpf :lt))))
    ("imax" :int (pick (i "CSEL.s32" s0 s1 s0 s1 :cmpf :gt) (lo (i "CSEL.v2s16" s0 s1 s0 s1 :cmpf :gt))))
    ("umin" :int (pick (i "CSEL.u32" s0 s1 s0 s1 :cmpf :lt) (lo (i "CSEL.v2u16" s0 s1 s0 s1 :cmpf :lt))))
    ("umax" :int (pick (i "CSEL.u32" s0 s1 s0 s1 :cmpf :gt) (lo (i "CSEL.v2u16" s0 s1 s0 s1 :cmpf :gt))))
    ("ieq_pan" :int (icmp "s" :eq))
    ("ine_pan" :int (icmp "s" :ne))
    ("ilt_pan" :int (icmp "s" :lt))
    ("ige_pan" :int (icmp "s" :ge))
    ("ult_pan" :int (icmp "u" :lt))
    ("uge_pan" :int (icmp "u" :ge))
    ("bcsel_pan" :int (pick (i "MUX.i32" s2 s1 s0 :mux :int-zero) (lo (i "MUX.v2i16" s2 s1 s0 :mux :int-zero)))
                 (isa (pick (i "CSEL.u32" s0 0 s2 s1 :cmpf :eq) (lo (i "CSEL.v2u16" s0 0 s2 s1 :cmpf :eq))) none))
    ("iand" :int (pick (i "LSHIFT_AND.i32" s0 s1 0) (lo (i "LSHIFT_AND.v2i16" s0 s1 0))))
    ("ior" :int (pick (i "LSHIFT_OR.i32" s0 s1 0) (lo (i "LSHIFT_OR.v2i16" s0 s1 0))))
    ("ixor" :int (pick (i "LSHIFT_XOR.i32" s0 s1 0) (lo (i "LSHIFT_XOR.v2i16" s0 s1 0))))
    ("inot" :int (pick (i "LSHIFT_OR.i32" 0 (:not s0) 0) (lo (i "LSHIFT_OR.v2i16" 0 (:not s0) 0))))
    ("ishl" :int (i "LSHIFT_OR.i32" s0 0 s1))
    ("ushr" :int (i "RSHIFT_OR.i32" s0 0 s1))
    ("ishr" :int (isa (i "ARSHIFT_OR.i32" s0 0 s1) (i "ARSHIFT.i32" s0 0 s1)))
    ("mov" :int (pick (i "MOV.i32" s0) (lo (i "MOV.i32" s0))))
    ("b2i32" :int (i "MUX.i32" 0 1 s0 :mux :int-zero))
    ;; conversions
    ("f2f32" :f32 (i "F16_TO_F32" (:h0 s0)))
    ("f2f16_rtne" :f16 (f2f16 :none))
    ("f2f16_rtz" :f16 (f2f16 :rtz))
    ("f2i32" :int (pick (i "F32_TO_S32" s0 :round :rtz)
                        (v11 (i "F16_TO_S32" (:h0 s0) :round :rtz) (i "F32_TO_S32" (i "F16_TO_F32" (:h0 s0)) :round :rtz))))
    ("f2u32" :int (pick (i "F32_TO_U32" s0 :round :rtz)
                        (v11 (i "F16_TO_U32" (:h0 s0) :round :rtz) (i "F32_TO_U32" (i "F16_TO_F32" (:h0 s0)) :round :rtz))))
    ("i2f32" :f32 (i "S32_TO_F32" s0))
    ("u2f32" :f32 (i "U32_TO_F32" s0))
    ("i2i32" :int (i "S16_TO_S32" (:h0 s0)))
    ("u2u32" :int (i "U16_TO_U32" (:h0 s0)))
    ("i2i16" :int (lo (i "MOV.i32" s0)))
    ("u2u16" :int (lo (i "MOV.i32" s0)))))

(defvar *mali-judge-ftz* 0 "the mode the folds are judged in (genxml's Flush to zero mode)")

(defun mali-map-expand (e)
  "the shorthands of the map: (fcmp cmpf), (icmp s|u cmpf), (fround round), (f2f16 round)"
  (if (atom e)
      e
      (case (car e)
        (fcmp (let ((c (second e)))
                `(isa (pick (i "FCMP_OR.f32" s0 s1 0 :cmpf ,c :result-type :m1)
                            (lo (i "FCMP_OR.v2f16" s0 s1 0 :cmpf ,c :result-type :m1)))
                      (pick (i "FCMP.f32" s0 s1 :cmpf ,c :result-type :m1)
                            (lo (i "FCMP.v2f16" s0 s1 :cmpf ,c :result-type :m1))))))
        (icmp (destructuring-bind (s c) (cdr e)
                (let ((n32 (format nil "~A32" s)) (n16 (format nil "v2~A16" s)))
                  `(isa (pick (i ,(format nil "ICMP_OR.~A" n32) s0 s1 0 :cmpf ,c :result-type :m1)
                              (lo (i ,(format nil "ICMP_OR.~A" n16) s0 s1 0 :cmpf ,c :result-type :m1)))
                        (pick (i ,(format nil "ICMP.~A" n32) s0 s1 :cmpf ,c :result-type :m1)
                              (lo (i ,(format nil "ICMP.~A" n16) s0 s1 :cmpf ,c :result-type :m1)))))))
        ;; 32 bits: FROUND (with the FLUSH before it from v11 for rtp and rtn under a flushing mode); 16 bits:
        ;; FROUND.v2f16 before v11, from v11 the 32-bit way between two conversions
        (fround (let* ((r (second e))
                       (f32 (if (member r '(:rtp :rtn))
                                `(i "FROUND.f32" (fround-flush s0) :round ,r)
                                `(i "FROUND.f32" s0 :round ,r))))
                  `(pick ,f32
                         (v11 (lo (i "FROUND.v2f16" s0 :round ,r))
                              (lo (i "FADD.f32" ,(subst '(i "F16_TO_F32" (:h0 s0)) 's0 f32) nz :dest :h0))))))
        (f2f16 `(isa (lo (i "FADD.f32" s0 nz :dest :h0 :round ,(second e)))
                     (lo (i "V2F32_TO_V2F16" s0 s0 :round ,(second e)))))
        (t (mapcar #'mali-map-expand e)))))

(defun mali-way-form (e w)
  "the value form of the map expression E at width W, or :none where the model lacks an instruction it names"
  (block form
    (labels ((f (e)
               (cond ((eq e 'nz) #x80000000)
                     ((eq e 'none) (return-from form :none))
                     ((atom e) e)
                     ((eq (car e) 'pick) (f (ecase w ((32 1) (second e)) (16 (third e)))))
                     ((eq (car e) 'isa) (f (if (bi-model-p) (third e) (second e))))
                     ((eq (car e) 'v11) (f (if (>= (mali-arch) 11) (third e) (second e))))
                     ((eq (car e) 'lo) `(ldb (byte 16 0) ,(f (second e))))
                     ((eq (car e) 'fround-flush)
                      (if (and (>= (mali-arch) 11) (/= *mali-judge-ftz* 0))
                          (f `(i "FLUSH.f32" ,(second e) :ftz 1))
                          (f (second e))))
                     ((eq (car e) 'i)
                      (let* ((name (second e)) (sem (or (find-mali-sem name) (error "no Mali semantics ~A" name)))
                             (args nil) (mods nil) (ins-mods nil))
                        (unless (mali-alu-on-model name) (return-from form :none))
                        (loop with rest = (cddr e)
                              while rest
                              do (let ((a (pop rest)))
                                   (if (keywordp a)
                                       (setq ins-mods (append ins-mods (list a (pop rest))))
                                       (let ((m nil))
                                         (loop while (and (consp a) (keywordp (car a)))
                                               do (push (car a) m) (setq a (second a)))
                                         (push (f a) args)
                                         (push m mods)))))
                        (setq args (nreverse args) mods (nreverse mods))
                        (unless (= (length args) (length (msem-srcs sem)))
                          (error "~A reads ~D sources, ~D given" name (length (msem-srcs sem)) (length args)))
                        (let ((vars (loop for a in args collect (gensym "A"))))
                          `(let ,(mapcar #'list vars args)
                             (declare (ignorable ,@vars))
                             ,(mali-sem-form sem :srcs vars :mods mods :ins-mods ins-mods :ftz *mali-judge-ftz*)))))
                     (t (error "mali-way-form: ~S is no expression" e)))))
      (f (mali-map-expand e)))))

(defvar *mali-alu-functions* (make-hash-table :test 'equal))

(defun mali-alu-ways-of (op w)
  "((way-name kind function) ...): the ways the model writes NIR operation OP at width W"
  (let ((row (or (assoc op *mali-alu-map* :test #'string=) (error "no map row for ~A" op))))
    (let ((out nil) (k 0))
      (dolist (e (cddr row) (nreverse out))
        (incf k)
        (let* ((key (list op w k *mali-judge-ftz*))
               (fn (or (gethash key *mali-alu-functions*)
                       (setf (gethash key *mali-alu-functions*)
                             (let ((form (mali-way-form e w)))
                               (if (eq form :none)
                                   :none
                                   (eval `(lambda (s0 s1 s2) (declare (ignorable s0 s1 s2)) ,form))))))))
          (unless (eq fn :none)
            (push (list (if (= k 1) "as bi_emit_alu writes it" "a MUX as a CSEL (va_lower_isel)") (second row) fn)
                  out)))))))
