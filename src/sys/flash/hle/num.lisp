;;;; num.lisp - AVM2 Number, int and uint as text: toString with a radix, toFixed, toExponential, toPrecision.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The results are those of [RUFFLE] core/src/avm2/globals/number.rs, which has its values from
;;;; the player.

(in-package :sys.flash)

(defun num-radix (cpu bits radix)
  "spell the double BITS in RADIX -> a string record, or 0. The digits of a fraction are lost"
  (declare (type isa.avm2:avm2 cpu) (type u64 bits) (type u32 radix))
  (let ((buf (isa.avm2:avm2-alloc-bytes cpu 1100)) (at 1100) (v (logand bits #x7FFFFFFFFFFFFFFF))
        (r (int-to-f :f64 :rne radix)) (one (fconst :f64 1.0)))
    (declare (type u32 buf at) (type u64 v r one))
    (when (= buf 0) (return-from num-radix 0))
    (loop
      ;; FREM is the nearest remainder, which can be negative
      (let* ((m (frem :f64 v r))
             (d (wrap 32 (fcvt-to-int :f64 :rtz (if (= (fsign :f64 m) 1) (fadd :f64 :rne m r) m) 0 35))))
        (declare (type u64 m) (type u32 d))
        (setq v (fdiv :f64 :rne v r) at (- at 1))
        (mem-write 8 (+ buf at) (if (< d 10) (+ 48 d) (+ 87 d)))
        (when (or (= at 1) (= (flt :f64 v one) 1)) (return))))
    (when (and (= (ash bits -63) 1) (/= bits #x8000000000000000))
      (setq at (- at 1))
      (mem-write 8 (+ buf at) 45))
    (isa.avm2:avm2-make-str cpu (+ buf at) (- 1100 at))))

(defun num-power (k)
  "ten to the power K as a double"
  (declare (type s32 k))
  (let ((v (fconst :f64 1.0)))
    (declare (type u64 v))
    (dotimes (i (if (< k 0) (- k) k)) (setq v (fmul :f64 :rne v (fconst :f64 10.0))))
    (if (< k 0) (fdiv :f64 :rne (fconst :f64 1.0) v) v)))

(defun num-precision (cpu bits digits)
  "the finite double BITS with DIGITS significant digits, cut and not rounded -> a string record"
  (declare (type isa.avm2:avm2 cpu) (type u64 bits) (type u32 digits))
  (let ((e 1) (v 0) (scale 0) (buf (isa.avm2:avm2-alloc-bytes cpu 400)))
    (declare (type s32 e) (type u64 v scale) (type u32 buf))
    (when (= buf 0) (return-from num-precision 0))
    (when (/= (logand bits #x7FFFFFFFFFFFFFFF) 0)
      (f64-scientific bits 19 buf)
      (setq e (- *dt-exp* 1)))
    (setq scale (num-power (- (sext 32 digits) e 1))
          v (fdiv :f64 :rne (fround-int :f64 :rdn (fmul :f64 :rne bits scale)) scale))
    (if (> (sext 32 digits) e)
        (isa.avm2:avm2-make-str cpu buf (f64-str v buf))
        (let ((n (f64-str (fdiv :f64 :rne v (num-power e)) buf)))
          (declare (type u32 n))
          (vm2-cat cpu (vm2-cat cpu (isa.avm2:avm2-make-str cpu buf n)
                                (if (< e 0) (lit "e-") (lit "e+")))
                   (isa.avm2:avm2-make-str cpu buf (f64-str (int-to-f :f64 :rne (if (< e 0) (- e) e)) buf)))))))

(defun num-convert (cpu bits a n)
  "the double BITS as the method named by the atom A spells it with the argument N -> a string, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u64 bits) (type u32 a) (type s32 n))
  (let ((buf (isa.avm2:avm2-alloc-bytes cpu 400)) (len 0) (fixed (b2i (= a (lit "toFixed")))))
    (declare (type u32 buf len fixed))
    (cond
      ((= buf 0) 0)
      ((or (fnan-p :f64 bits) (finf-p :f64 bits))
       (isa.avm2:avm2-make-str cpu buf (f64-str bits buf)))
      ((= a (lit "toPrecision")) (num-precision cpu bits (wrap 32 n)))
      ;; the player spells 0 in this way
      ((and (= fixed 0) (= (logand bits #x7FFFFFFFFFFFFFFF) 0))
       (if (= n 0)
           (lit "1e-15")
           (progn (setq len (f64-fixed 0 (wrap 32 n) buf))
                  (vm2-cat cpu (isa.avm2:avm2-make-str cpu buf len) (lit "e-16")))))
      (t (setq len (if (= fixed 1)
                       (f64-fixed bits (wrap 32 n) buf)
                       (f64-scientific bits (wrap 32 n) buf)))
         (isa.avm2:avm2-make-str cpu buf len)))))

(defun hle-num-call (cpu tag val a nargs base)
  "the method of a number named by the atom A -> a string in *RT-FIND-VAL* and 1, or 0 for no such
   method. An argument that is out of range throws"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs) (type u16 base))
  (let ((str (b2i (= a (lit "toString")))) (n 0) (bits 0) (r 0))
    (declare (type u32 str r) (type s32 n) (type u64 bits))
    (when (or (and (/= tag isa.avm2:+t-int+) (/= tag isa.avm2:+t-uint+) (/= tag isa.avm2:+t-num+))
              (and (= str 0) (/= a (lit "toFixed")) (/= a (lit "toExponential")) (/= a (lit "toPrecision"))))
      (return-from hle-num-call 0))
    (setq bits (isa.avm2:avm2-to-f64 tag val)
          n (if (= nargs 0)
                (if (= str 1) 10 0)
                (sext 32 (isa.avm2:avm2-to-i32 (tag-at (+ base 1)) (val-at (+ base 1))))))
    (cond
      ((= str 1)
       (when (or (< n 2) (> n 36))
         (throw-range 1003 "The radix argument must be between 2 and 36; got "
                      (isa.avm2:avm2-prim-str cpu isa.avm2:+t-int+ (wrap 64 n)) ".")
         (return-from hle-num-call 1))
       (setq r (if (or (= n 10) (fnan-p :f64 bits) (finf-p :f64 bits))
                   (isa.avm2:avm2-prim-str cpu tag val)
                   (num-radix cpu bits (wrap 32 n)))))
      ((or (< n (if (= a (lit "toPrecision")) 1 0)) (> n (if (= a (lit "toPrecision")) 21 20)))
       (throw-range 1002 "Number.toPrecision has a range of 1 to 21. Number.toFixed and Number.toExponential have a range of 0 to 20. Specified value is not within expected range.")
       (return-from hle-num-call 1))
      (t (setq r (num-convert cpu bits a n))))
    (setq *rt-find-val* (wrap 64 r))
    1))
