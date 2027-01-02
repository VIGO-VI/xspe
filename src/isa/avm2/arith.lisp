;;;; arith.lisp - AVM2 arithmetic, bitwise, comparison, and type conversion instructions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(defun avm2-concat-str (cpu a b)
  (declare (type avm2 cpu) (type (unsigned-byte 32) a b))
  (with-isa (avm2)
    (let* ((la (if (= a 0) 0 (mem 32 (+ a +avm2-str-len+))))
           (lb (if (= b 0) 0 (mem 32 (+ b +avm2-str-len+)))))
      (declare (type (unsigned-byte 32) la lb))
      (when (and (= la 0) (/= b 0)) (return-from avm2-concat-str b))
      (when (and (= lb 0) (/= a 0)) (return-from avm2-concat-str a))
      (let ((s (avm2-alloc-str cpu (wrap 32 (+ la lb)))))
        (declare (type (unsigned-byte 32) s))
        (when (/= s 0)
          (set-mem 32 (+ s +avm2-str-len+) (wrap 32 (+ la lb)))
          (let ((i 0))
            (declare (type (unsigned-byte 32) i))
            (loop while (<= (+ i 8) la) do
              (set-mem 64 (+ s +avm2-str-data+ i) (mem 64 (+ a +avm2-str-data+ i)))
              (setq i (+ i 8)))
            (loop while (< i la) do
              (set-mem 8 (+ s +avm2-str-data+ i) (mem 8 (+ a +avm2-str-data+ i)))
              (setq i (+ i 1)))
            (setq i 0)
            (loop while (<= (+ i 8) lb) do
              (set-mem 64 (+ s +avm2-str-data+ la i) (mem 64 (+ b +avm2-str-data+ i)))
              (setq i (+ i 8)))
            (loop while (< i lb) do
              (set-mem 8 (+ s +avm2-str-data+ la i) (mem 8 (+ b +avm2-str-data+ i)))
              (setq i (+ i 1))))
          (set-mem 8 (+ s +avm2-str-data+ la lb) 0))
        s))))

(defun avm2-str-lt (a b)
  (declare (type (unsigned-byte 32) a b))
  (with-isa (avm2)
    (let* ((la (if (= a 0) 0 (mem 32 (+ a +avm2-str-len+))))
           (lb (if (= b 0) 0 (mem 32 (+ b +avm2-str-len+))))
           (n (if (< la lb) la lb))
           (i 0))
      (declare (type (unsigned-byte 32) la lb n i))
      (loop (when (>= i n) (return (b2i (< la lb))))
            (let ((ca (mem 8 (+ a +avm2-str-data+ i)))
                  (cb (mem 8 (+ b +avm2-str-data+ i))))
              (when (< ca cb) (return 1))
              (when (> ca cb) (return 0)))
            (setq i (+ i 1))))))

(defun avm2-same-obj (ta va tb vb)
  "1 if two object values are the same object; an array literal and a new Array have two tags"
  (declare (type (unsigned-byte 8) ta tb) (type (unsigned-byte 64) va vb))
  (cond ((and (= ta +t-fn+) (= tb +t-fn+)) (avm2-fn-same va vb))
        ((and (or (= ta +t-obj+) (= ta +t-arr+)) (or (= tb +t-obj+) (= tb +t-arr+))) (b2i (= va vb)))
        (t (b2i (and (= ta tb) (= va vb))))))

(defun avm2-eq (ta va tb vb)
  "abstract equality [AVM2] 5.1 / ECMA-262 11.9.3"
  (declare (type (unsigned-byte 8) ta tb) (type (unsigned-byte 64) va vb))
  (cond ((and (or (= ta +t-undef+) (= ta +t-null+))
              (or (= tb +t-undef+) (= tb +t-null+)))
         1)
        ((and (= ta +t-str+) (= tb +t-str+))
         (avm2-str-eq (wrap 32 va) (wrap 32 vb)))
        ((or (= ta +t-obj+) (= ta +t-arr+) (= ta +t-cls+) (= ta +t-fn+)
             (= tb +t-obj+) (= tb +t-arr+) (= tb +t-cls+) (= tb +t-fn+))
         (avm2-same-obj ta va tb vb))
        ((or (= ta +t-undef+) (= ta +t-null+) (= tb +t-undef+) (= tb +t-null+))
         0)
        (t (feq :f64 (avm2-to-f64 ta va) (avm2-to-f64 tb vb)))))

(defun avm2-strict-eq (ta va tb vb)
  (declare (type (unsigned-byte 8) ta tb) (type (unsigned-byte 64) va vb))
  (cond ((and (or (= ta +t-int+) (= ta +t-uint+) (= ta +t-num+))
              (or (= tb +t-int+) (= tb +t-uint+) (= tb +t-num+)))
         (feq :f64 (avm2-to-f64 ta va) (avm2-to-f64 tb vb)))
        ((= (avm2-obj-tag ta) 1) (avm2-same-obj ta va tb vb))
        ((/= ta tb) 0)
        ((or (= ta +t-undef+) (= ta +t-null+)) 1)
        ((= ta +t-str+) (avm2-str-eq (wrap 32 va) (wrap 32 vb)))
        ((= ta +t-bool+) (b2i (= (b2i (/= va 0)) (b2i (/= vb 0)))))
        (t (b2i (= va vb)))))

(defun avm2-lt (ta va tb vb)
  "1 if A < B, 0 if A >= B or undefined"
  (declare (type (unsigned-byte 8) ta tb) (type (unsigned-byte 64) va vb))
  (if (and (= ta +t-str+) (= tb +t-str+))
      (avm2-str-lt (wrap 32 va) (wrap 32 vb))
      (flt :f64 (avm2-to-f64 ta va) (avm2-to-f64 tb vb))))

(defun avm2-le (ta va tb vb)
  (declare (type (unsigned-byte 8) ta tb) (type (unsigned-byte 64) va vb))
  (if (and (= ta +t-str+) (= tb +t-str+))
      (- 1 (avm2-str-lt (wrap 32 vb) (wrap 32 va)))
      (fle :f64 (avm2-to-f64 ta va) (avm2-to-f64 tb vb))))

;;; Arithmetic
;;; an object operand becomes a primitive first (conv.lisp)
(defmacro defavm2-num (name n &body body)
  "an operation on the N top operands, which must be primitive"
  `(defavm2 ,name
     (if (= ,(if (= n 1) '(avm2-obj-tag (stack-tag -1)) '(avm2-any-obj (stack-tag -1) (stack-tag -2))) 1)
         (raise :native :address ,n)
         (progn ,@body))))

(defavm2-num add 2
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (cond ((or (= ta +t-str+) (= tb +t-str+))
           (let ((s (avm2-concat-str cpu (avm2-prim-str cpu ta va) (avm2-prim-str cpu tb vb))))
             (move-sp -2)
             (if (= s 0) (raise :refused :address 1) (push-tv +t-str+ s))))
          ((and (= ta +t-int+) (= tb +t-int+))
           (let ((sum (+ (sext 32 va) (sext 32 vb))))
             (move-sp -2)
             (if (and (>= sum -2147483648) (<= sum 2147483647))
                 (push-tv +t-int+ (wrap 32 sum))
                 (push-tv +t-num+ (fadd :f64 :rne (avm2-to-f64 ta va) (avm2-to-f64 tb vb))))))
          (t (move-sp -2)
             (push-tv +t-num+ (fadd :f64 :rne (avm2-to-f64 ta va) (avm2-to-f64 tb vb)))))))

(defavm2-num add_i 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (wrap 32 (+ (sext 32 a) (sext 32 b))))))

(defavm2-num subtract 2
  (let ((b (avm2-to-f64 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-f64 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-num+ (fsub :f64 :rne a b))))

(defavm2-num subtract_i 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (wrap 32 (- (sext 32 a) (sext 32 b))))))

(defavm2-num multiply 2
  (let ((b (avm2-to-f64 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-f64 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-num+ (fmul :f64 :rne a b))))

(defavm2-num multiply_i 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (wrap 32 (* (sext 32 a) (sext 32 b))))))

(defavm2-num divide 2
  (let ((b (avm2-to-f64 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-f64 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-num+ (fdiv :f64 :rne a b))))

(defavm2-num modulo 2
  (let* ((b (avm2-to-f64 (stack-tag -1) (stack-val -1)))
         (a (avm2-to-f64 (stack-tag -2) (stack-val -2)))
         (r (frem :f64 a b)))
    (move-sp -2)
    (push-tv +t-num+ (if (or (fnan-p :f64 r) (fzero-p :f64 r) (= (fsign :f64 r) (fsign :f64 a)))
                         r
                         (fadd :f64 :rne r (fcopysign :f64 b a))))))

(defavm2-num negate 1
  (let ((a (avm2-to-f64 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-num+ (fneg :f64 a))))

(defavm2-num negate_i 1
  (let ((a (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (- (sext 32 a))))))

(defavm2-num increment 1
  (let ((a (avm2-to-f64 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-num+ (fadd :f64 :rne a #x3FF0000000000000))))

(defavm2-num decrement 1
  (let ((a (avm2-to-f64 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-num+ (fsub :f64 :rne a #x3FF0000000000000))))

(defavm2-num increment_i 1
  (let ((a (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (+ (sext 32 a) 1)))))

(defavm2-num decrement_i 1
  (let ((a (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (- (sext 32 a) 1)))))

(defavm2 inclocal
  (let* ((idx (op-u30))
         (d (avm2-to-f64 (local-tag idx) (local-val idx))))
    (setf (local-tag idx) +t-num+ (local-val idx) (fadd :f64 :rne d #x3FF0000000000000))))

(defavm2 declocal
  (let* ((idx (op-u30))
         (d (avm2-to-f64 (local-tag idx) (local-val idx))))
    (setf (local-tag idx) +t-num+ (local-val idx) (fsub :f64 :rne d #x3FF0000000000000))))

(defavm2 inclocal_i
  (let* ((idx (op-u30))
         (i (avm2-to-i32 (local-tag idx) (local-val idx))))
    (setf (local-tag idx) +t-int+ (local-val idx) (wrap 32 (+ (sext 32 i) 1)))))

(defavm2 declocal_i
  (let* ((idx (op-u30))
         (i (avm2-to-i32 (local-tag idx) (local-val idx))))
    (setf (local-tag idx) +t-int+ (local-val idx) (wrap 32 (- (sext 32 i) 1)))))

;;; Bitwise
(defavm2 not
  (let ((b (avm2-to-bool (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-bool+ (- 1 b))))

(defavm2-num bitnot 1
  (let ((a (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (lognot a)))))

(defavm2-num bitand 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (logand a b))))

(defavm2-num bitor 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (logior a b))))

(defavm2-num bitxor 2
  (let ((b (avm2-to-i32 (stack-tag -1) (stack-val -1)))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (logxor a b))))

(defavm2-num lshift 2
  (let ((b (logand (avm2-to-u32 (stack-tag -1) (stack-val -1)) 31))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (wrap 32 (ash a b)))))

(defavm2-num rshift 2
  (let ((b (logand (avm2-to-u32 (stack-tag -1) (stack-val -1)) 31))
        (a (avm2-to-i32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-int+ (wrap 32 (ash (sext 32 a) (- b))))))

(defavm2-num urshift 2
  (let ((b (logand (avm2-to-u32 (stack-tag -1) (stack-val -1)) 31))
        (a (avm2-to-u32 (stack-tag -2) (stack-val -2))))
    (move-sp -2)
    (push-tv +t-uint+ (wrap 32 (ash a (- b))))))

;;; Comparisons
(defavm2 equals
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (if (= (avm2-eq-outside ta va tb vb) 1)
        (raise :native :address 2)
        (progn (move-sp -2)
               (push-tv +t-bool+ (avm2-eq ta va tb vb))))))

(defavm2 strictequals
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (move-sp -2)
    (push-tv +t-bool+ (avm2-strict-eq ta va tb vb))))

(defavm2-num lessthan 2
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (move-sp -2)
    (push-tv +t-bool+ (avm2-lt ta va tb vb))))

(defavm2-num lessequals 2
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (move-sp -2)
    (push-tv +t-bool+ (avm2-le ta va tb vb))))

(defavm2-num greaterthan 2
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (move-sp -2)
    (push-tv +t-bool+ (avm2-lt tb vb ta va))))

(defavm2-num greaterequals 2
  (let ((tb (stack-tag -1)) (vb (stack-val -1))
        (ta (stack-tag -2)) (va (stack-val -2)))
    (move-sp -2)
    (push-tv +t-bool+ (avm2-le tb vb ta va))))

;;; Coercions and conversions
(defavm2-num convert_i 1
  (let ((i (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ i)))

(defavm2-num coerce_i 1
  (let ((i (avm2-to-i32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-int+ i)))

(defavm2-num convert_u 1
  (let ((u (avm2-to-u32 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-uint+ u)))

(defavm2-num convert_d 1
  (let ((d (avm2-to-f64 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-num+ d)))

(defavm2-num coerce_d 1
  (let ((d (avm2-to-f64 (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-num+ d)))

(defavm2 convert_b
  (let ((b (avm2-to-bool (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-bool+ b)))

(defavm2 coerce_b
  (let ((b (avm2-to-bool (stack-tag -1) (stack-val -1))))
    (move-sp -1)
    (push-tv +t-bool+ b)))

(defavm2 coerce_a nil)

(defmacro coerce-top (ty)
  "coerce the top operand to the type TY"
  (let ((r (gensym "R")) (y (gensym "TY")))
    `(let* ((,y ,ty) (,r (avm2-coerce-val cpu (stack-tag -1) (stack-val -1) ,y)))
       (declare (type u32 ,y ,r))
       (case ,r
         (0 (raise :native :address (if (= ,y +ty-str+) 3 1)))
         (2 (raise :type-error :address 1034))
         (otherwise (setf (stack-tag -1) *avm2-res-tag* (stack-val -1) *avm2-res-val*))))))

(defavm2 coerce_s (coerce-top +ty-str+))

(defavm2 convert_s
  (if (= (avm2-obj-tag (stack-tag -1)) 1)
      (raise :native :address 3)
      (let ((s (avm2-prim-str cpu (stack-tag -1) (stack-val -1))))
        (declare (type u32 s))
        (if (= s 0)
            (raise :refused :address 1)
            (setf (stack-tag -1) +t-str+ (stack-val -1) s)))))

(defavm2 convert_o
  (let ((tg (stack-tag -1)))
    (when (or (= tg +t-undef+) (= tg +t-null+))
      (raise :type-error :address (if (= tg +t-undef+) 1010 1009)))))

(defavm2 coerce_o
  (let ((tg (stack-tag -1)))
    (when (= tg +t-undef+)
      (move-sp -1)
      (push-tv +t-null+ 0))))

(defavm2-num coerce_u 1
  (let ((v (wrap 32 (avm2-to-i32 (stack-tag -1) (stack-val -1)))))
    (move-sp -1)
    (push-tv +t-uint+ v)))

(defavm2 coerce
  (let ((mn (op-u30)))
    (coerce-top (avm2-mn-type cpu (avm2-abc cpu) mn))))

(defavm2 typeof
  (let ((tg (stack-tag -1))
        (s (cond ((= (stack-tag -1) +t-undef+) (avm2-make-str-lit cpu "undefined"))
                 ((= (stack-tag -1) +t-bool+) (avm2-make-str-lit cpu "boolean"))
                 ((or (= (stack-tag -1) +t-int+) (= (stack-tag -1) +t-uint+) (= (stack-tag -1) +t-num+))
                  (avm2-make-str-lit cpu "number"))
                 ((= (stack-tag -1) +t-str+) (avm2-make-str-lit cpu "string"))
                 ((= (stack-tag -1) +t-fn+) (avm2-make-str-lit cpu "function"))
                 ((= (avm2-obj-flag (stack-tag -1) (stack-val -1) +of-xml+) 1) (avm2-make-str-lit cpu "xml"))
                 (t (avm2-make-str-lit cpu "object")))))
    (declare (ignore tg))
    (move-sp -1)
    (if (= s 0) (raise :refused :address 1) (push-tv +t-str+ s))))

(defavm2-num sxi1 1
  (let ((v (logand (avm2-to-i32 (stack-tag -1) (stack-val -1)) 1)))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (sext 1 v)))))

(defavm2-num sxi8 1
  (let ((v (logand (avm2-to-i32 (stack-tag -1) (stack-val -1)) #xFF)))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (sext 8 v)))))

(defavm2-num sxi16 1
  (let ((v (logand (avm2-to-i32 (stack-tag -1) (stack-val -1)) #xFFFF)))
    (move-sp -1)
    (push-tv +t-int+ (wrap 32 (sext 16 v)))))

(defavm2 astype
  (let ((ty (avm2-mn-type cpu (avm2-abc cpu) (op-u30))))
    (declare (type u32 ty))
    (when (= (avm2-is-type cpu (stack-tag -1) (stack-val -1) ty) 0)
      (setf (stack-tag -1) +t-null+ (stack-val -1) 0))))

(defavm2 istype
  (let* ((ty (avm2-mn-type cpu (avm2-abc cpu) (op-u30)))
         (r (avm2-is-type cpu (stack-tag -1) (stack-val -1) ty)))
    (declare (type u32 ty r))
    (move-sp -1)
    (push-tv +t-bool+ r)))

(defavm2 astypelate
  (if (/= (stack-tag -1) +t-cls+)
      (raise :type-error :address 1041)
      (let ((ty (avm2-rec-type cpu (wrap 32 (stack-val -1)))))
        (declare (type u32 ty))
        (move-sp -1)
        (when (= (avm2-is-type cpu (stack-tag -1) (stack-val -1) ty) 0)
          (setf (stack-tag -1) +t-null+ (stack-val -1) 0)))))

(defavm2 istypelate
  (if (/= (stack-tag -1) +t-cls+)
      (raise :type-error :address 1041)
      (let ((r (avm2-is-type cpu (stack-tag -2) (stack-val -2)
                             (avm2-rec-type cpu (wrap 32 (stack-val -1))))))
        (declare (type u32 r))
        (move-sp -2)
        (push-tv +t-bool+ r))))

(defavm2 instanceof
  ;; the prototype chain: that of a class follows its superclasses, that of a function's
  ;; object is the function's prototype property
  (let ((tg (stack-tag -1)) (vl (wrap 32 (stack-val -1))) (r 0))
    (declare (type u32 r))
    (cond
      ((= tg +t-cls+)
       (let ((ty (avm2-rec-type cpu vl)))
         (declare (type u32 ty))
         (setq r (if (and (> ty 255) (/= (logand (mem-read 32 (+ ty +avm2-cls-flags+)) +cf-interface+) 0))
                     0
                     (avm2-is-type cpu (stack-tag -2) (stack-val -2) ty)))
         (move-sp -2)
         (push-tv +t-bool+ r)))
      ((and (= tg +t-fn+) (>= vl 65536))
       (let ((e (avm2-obj-ent vl (avm2-make-str-lit cpu "prototype"))) (o (wrap 32 (stack-val -2))))
         (declare (type u32 e o))
         (when (and (/= e 0) (= (stack-tag -2) +t-obj+))
           (setq r (b2i (= (mem 32 (+ o +avm2-obj-proto+)) (wrap 32 (mem 64 (+ e +avm2-ent-val+)))))))
         (move-sp -2)
         (push-tv +t-bool+ r)))
      (t (raise :type-error :address 1040)))))

;;; the names of an object are the machine's to find
(defavm2 in (raise :native :address (insn-pc)))

(defavm2 checkfilter
  (when (= (avm2-obj-flag (stack-tag -1) (stack-val -1) +of-xml+) 0)
    (raise :native :address (insn-pc))))
(defavm2 esc_xelem (raise :native :address (insn-pc)))
(defavm2 esc_xattr (raise :native :address (insn-pc)))

;;; ---- domain memory ---------------------------------------------------------------
;;; The bytes of the ByteArray that ApplicationDomain.domainMemory names, little-endian.

(declaim (type u32 *avm2-dmem* *avm2-dmem-len*))
(defparameter *avm2-dmem* 0)
(defparameter *avm2-dmem-len* 0)

(defmacro def-avm2-load (name bytes tag form)
  "a load of BYTES bytes; FORM makes the value of tag TAG from EA"
  `(defavm2-num ,name 1
     (let ((at (avm2-to-u32 (stack-tag -1) (stack-val -1))))
       (declare (type u32 at))
       (if (or (< *avm2-dmem-len* ,bytes) (> at (- *avm2-dmem-len* ,bytes)))
           (raise :range-error :address 1506)
           (let ((ea (wrap 32 (+ *avm2-dmem* at))))
             (declare (type u32 ea))
             (setf (stack-tag -1) ,tag (stack-val -1) ,form))))))

(defmacro def-avm2-store (name bytes form)
  "a store of BYTES bytes; FORM writes the value (VT, VV) at EA"
  `(defavm2-num ,name 2
     (let ((at (avm2-to-u32 (stack-tag -1) (stack-val -1)))
           (vt (stack-tag -2)) (vv (stack-val -2)))
       (declare (type u32 at))
       (if (or (< *avm2-dmem-len* ,bytes) (> at (- *avm2-dmem-len* ,bytes)))
           (raise :range-error :address 1506)
           (let ((ea (wrap 32 (+ *avm2-dmem* at))))
             (declare (type u32 ea))
             (move-sp -2)
             ,form)))))

(def-avm2-load li8 1 +t-int+ (mem-read 8 ea))
(def-avm2-load li16 2 +t-int+ (mem 16 ea))
(def-avm2-load li32 4 +t-int+ (mem 32 ea))
(def-avm2-load lf32 4 +t-num+ (fcvt :f64 :f32 :rne (mem 32 ea)))
(def-avm2-load lf64 8 +t-num+ (mem 64 ea))
(def-avm2-store si8 1 (mem-write 8 ea (logand (avm2-to-i32 vt vv) 255)))
(def-avm2-store si16 2 (set-mem 16 ea (logand (avm2-to-i32 vt vv) 65535)))
(def-avm2-store si32 4 (set-mem 32 ea (avm2-to-i32 vt vv)))
(def-avm2-store sf32 4 (set-mem 32 ea (wrap 32 (fcvt :f32 :f64 :rne (avm2-to-f64 vt vv)))))
(def-avm2-store sf64 8 (set-mem 64 ea (avm2-to-f64 vt vv)))
