;;;; dtoa.lisp - the shortest decimal digits of a double that read back as the same double.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A finite double is M * 2^E exactly. Its whole decimal expansion fits an array of base-10^9
;;;; limbs, so each rounding below is exact. Fifteen digits always survive a trip through a
;;;; double and seventeen always identify one (IEEE 754-2019 5.12.2), so the first of 15, 16
;;;; and 17 digits that reads back is the answer.

(in-package :lib)

(defconstant +dt-limbs+ 170)
(defconstant +dt-unit+ 120)             ; the limb of the units; the fraction has smaller weights
(declaim (type (simple-array (unsigned-byte 32) (170)) *dt-limb*)
         (type s32 *dt-exp*))
(defparameter *dt-limb* (make-array 170 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *dt-exp* 0)               ; the value is 0.DIGITS * 10^*DT-EXP*

(defun dt-digit (k)
  "decimal digit K of the limbs, counted from the most significant digit of limb 169"
  (declare (type u32 k))
  (let ((v (aref *dt-limb* (- 169 (floor k 9)))) (n (- 8 (mod k 9))))
    (declare (type u32 v n))
    (dotimes (i n) (setq v (floor v 10)))
    (mod v 10)))

(defun dt-expand (bits)
  "put the exact expansion of the positive finite double BITS in the limbs"
  (declare (type u64 bits))
  (let* ((be (wrap 32 (logand (ash bits -52) #x7FF)))
         (m (logior (logand bits #xFFFFFFFFFFFFF) (if (= be 0) 0 #x10000000000000)))
         (e (- (if (= be 0) 1 be) 1075))
         (lo +dt-unit+) (hi (+ +dt-unit+ 2)))
    (declare (type u32 be lo hi) (type u64 m) (type s32 e))
    (dotimes (i +dt-limbs+) (setf (aref *dt-limb* i) 0))
    (setf (aref *dt-limb* +dt-unit+) (wrap 32 (mod m 1000000000))
          (aref *dt-limb* (+ +dt-unit+ 1)) (wrap 32 (floor m 1000000000)))
    (loop while (> e 0) do
      (let ((sh (if (> e 29) 29 e)) (carry 0) (i lo))
        (declare (type u32 sh i) (type u64 carry))
        (loop while (or (< i hi) (/= carry 0)) do
          (let ((v (wrap 64 (+ (ash (wrap 64 (aref *dt-limb* i)) sh) carry))))
            (declare (type u64 v))
            (setf (aref *dt-limb* i) (wrap 32 (mod v 1000000000)))
            (setq carry (floor v 1000000000) i (+ i 1))))
        (when (> i hi) (setq hi i))
        (setq e (- e sh))))
    ;; 10^9 has nine factors of two, so a shift of up to nine adds one limb below
    (loop while (< e 0) do
      (let ((sh (if (< e -9) 9 (wrap 32 (- e)))) (rem 0) (i hi))
        (declare (type u32 sh i) (type u64 rem))
        (setq lo (- lo 1))
        (loop while (> i lo) do
          (setq i (- i 1))
          (let ((v (wrap 64 (+ (* rem 1000000000) (aref *dt-limb* i)))))
            (declare (type u64 v))
            (setf (aref *dt-limb* i) (wrap 32 (ash v (- sh))))
            (setq rem (logand v (- (ash 1 sh) 1)))))
        (setq e (+ e sh))))
    nil))

(defun dt-lead ()
  "the place of the first digit of the limbs that is not 0 (DT-DIGIT)"
  (let ((k 0))
    (declare (type u32 k))
    (loop while (= (aref *dt-limb* (- 169 (floor k 9))) 0) do (setq k (+ k 9)))
    (loop while (= (dt-digit k) 0) do (setq k (+ k 1)))
    k))

(defun dt-round (buf n)
  "write the N significant digits nearest to the limbs at BUF, ties to even; set *DT-EXP*"
  (declare (type u32 buf n))
  (let ((k (dt-lead)) (total (* 9 +dt-limbs+)))
    (declare (type u32 k total))
    (setq *dt-exp* (- (* 9 (- 170 +dt-unit+)) k))
    (dotimes (i n)
      (mem-write 8 (+ buf i) (+ 48 (if (< (+ k i) total) (dt-digit (+ k i)) 0))))
    (let* ((at (+ k n))
           (d (if (< at total) (dt-digit at) 0))
           (up 0))
      (declare (type u32 at d up))
      (cond ((> d 5) (setq up 1))
            ((= d 5)
             (setq up (logand (mem-read 8 (+ buf n -1)) 1))
             (let ((j (+ at 1)))
               (declare (type u32 j))
               (loop while (and (= up 0) (< j total)) do
                 (when (/= (dt-digit j) 0) (setq up 1))
                 (setq j (+ j 1))))))
      (when (= up 1)
        (let ((i n))
          (declare (type u32 i))
          (loop while (and (> i 0) (= (mem-read 8 (+ buf i -1)) 57)) do
            (setq i (- i 1))
            (mem-write 8 (+ buf i) 48))
          (if (> i 0)
              (mem-write 8 (+ buf i -1) (+ (mem-read 8 (+ buf i -1)) 1))
              (progn (mem-write 8 buf 49)
                     (setq *dt-exp* (+ *dt-exp* 1)))))))
    nil))

(defun dt-udec (ea v)
  "write V in decimal at EA -> its length"
  (declare (type u32 ea v))
  (let ((n 1) (p 10))
    (declare (type u32 n) (type u64 p))
    (loop while (>= v p) do (setq p (* p 10) n (+ n 1)))
    (dotimes (i n)
      (mem-write 8 (+ ea (- n i 1)) (+ 48 (mod v 10)))
      (setq v (floor v 10)))
    n))

(defun f64-digits (bits buf)
  "write the shortest digits of the positive finite double BITS at BUF, which has 48 bytes
   -> their count, with *DT-EXP* set"
  (declare (type u64 bits) (type u32 buf))
  (dt-expand bits)
  (let ((n 15))
    (declare (type u32 n))
    (loop
      (dt-round buf n)
      (when (>= n 17) (return))
      ;; DIGITSe(EXP-N) read back
      (let* ((x (- *dt-exp* n)) (q (+ buf n)))
        (declare (type s32 x) (type u32 q))
        (mem-write 8 q 101)
        (mem-write 8 (+ q 1) (if (< x 0) 45 43))
        (let ((len (+ n 2 (dt-udec (+ q 2) (if (< x 0) (- x) x)))))
          (declare (type u32 len))
          (when (= (host-strtod buf len 0) bits) (return))))
      (setq n (+ n 1)))
    (loop while (and (> n 1) (= (mem-read 8 (+ buf n -1)) 48)) do (setq n (- n 1)))
    n))

(defun f64-str (bits buf)
  "spell the double BITS at BUF as ECMA-262 9.8.1 ToString does; BUF has 80 bytes -> its length"
  (declare (type u64 bits) (type u32 buf))
  (macrolet ((lit (s)
               `(progn ,@(loop for c across s for i from 0
                               collect `(mem-write 8 (+ buf ,i) ,(char-code c)))
                       ,(length s))))
    (cond
      ((fnan-p :f64 bits) (lit "NaN"))
      ((fzero-p :f64 bits) (lit "0"))
      ((finf-p :f64 bits) (if (= (fsign :f64 bits) 1) (lit "-Infinity") (lit "Infinity")))
      (t
       (let* ((neg (wrap 32 (fsign :f64 bits)))
              (o (+ buf neg))
              (d (+ buf 48))            ; the digits, then moved into place
              (n 0) (x 0))
         (declare (type u32 neg o d n) (type s32 x))
         ;; the scratch of F64-DIGITS is past the 32 bytes that a result needs at most
         (setq n (f64-digits (logand bits #x7FFFFFFFFFFFFFFF) d) x *dt-exp*)
         (when (= neg 1) (mem-write 8 buf 45))
         (cond
           ((and (> x 0) (<= x 21))
            (let ((w (if (> n x) n (wrap 32 x))))
              (declare (type u32 w))
              (dotimes (i w)
                (when (= i x) (mem-write 8 o 46) (setq o (+ o 1)))
                (mem-write 8 o (if (< i n) (mem-read 8 (+ d i)) 48))
                (setq o (+ o 1)))))
           ((and (<= x 0) (> x -6))
            (mem-write 8 o 48) (mem-write 8 (+ o 1) 46)
            (setq o (+ o 2))
            (dotimes (i (- x)) (mem-write 8 o 48) (setq o (+ o 1)))
            (dotimes (i n) (mem-write 8 o (mem-read 8 (+ d i))) (setq o (+ o 1))))
           (t
            (dotimes (i n)
              (when (= i 1) (mem-write 8 o 46) (setq o (+ o 1)))
              (mem-write 8 o (mem-read 8 (+ d i)))
              (setq o (+ o 1)))
            (let ((y (- x 1)))
              (declare (type s32 y))
              (mem-write 8 o 101)
              (mem-write 8 (+ o 1) (if (< y 0) 45 43))
              (setq o (+ o 2))
              (setq o (+ o (dt-udec o (if (< y 0) (- y) y)))))))
         (- o buf))))))

(defun f64-fixed (bits places buf)
  "spell the finite double BITS with PLACES decimals at BUF, the nearest and ties to even; BUF has
   400 bytes for up to 20 decimals -> its length"
  (declare (type u64 bits) (type u32 places buf))
  (let* ((mag (logand bits #x7FFFFFFFFFFFFFFF)) (o buf) (d (+ buf 340)) (n 0) (x 0))
    (declare (type u64 mag) (type u32 o d n) (type s32 x))
    (when (/= mag 0)
      (dt-expand mag)
      (setq x (- (* 9 (- 170 +dt-unit+)) (dt-lead)))
      (cond ((> (+ x places) 0)
             (setq n (wrap 32 (+ x places)))
             ;; the digits go behind the sign, and then move over the point and the zeros
             (setq d (+ buf 24))
             (dt-round d n)
             (setq x *dt-exp*))
            ;; 0.5 of the last place or less is 0, and more is 1
            ((= (+ x places) 0)
             (let ((c (dt-digit (dt-lead))))
               (declare (type u32 c))
               (when (or (> c 5) (and (= c 5) (= (dt-above-half) 1)))
                 (mem-write 8 d 49)
                 (setq n 1 x (+ x 1)))))))
    (when (and (/= bits mag) (/= mag 0)) (mem-write 8 o 45) (setq o (+ o 1)))
    (if (<= x 0)
        (progn (mem-write 8 o 48) (setq o (+ o 1)))
        (dotimes (i x)
          (mem-write 8 o (if (< i n) (mem-read 8 (+ d i)) 48))
          (setq o (+ o 1))))
    (when (> places 0)
      ;; O never passes the digit that it takes: D is 24 bytes ahead
      (mem-write 8 o 46) (setq o (+ o 1))
      (dotimes (i places)
        (let ((at (+ x (sext 32 i))))
          (declare (type s32 at))
          (mem-write 8 o (if (and (>= at 0) (< at (sext 32 n))) (mem-read 8 (+ d (wrap 32 at))) 48))
          (setq o (+ o 1)))))
    (- o buf)))

(defun dt-above-half ()
  "1 if the limbs, whose first digit is 5, are more than 5 and zeros"
  (let ((k (+ (dt-lead) 1)))
    (declare (type u32 k))
    (loop
      (when (>= k (* 9 +dt-limbs+)) (return 0))
      (when (/= (dt-digit k) 0) (return 1))
      (setq k (+ k 1)))))

(defun f64-scientific (bits places buf)
  "spell the finite double BITS, not 0, as D.DDDe+X with PLACES decimals at BUF, which has 80 bytes
   -> its length. There is no exponent when it is 0 [RUFFLE]"
  (declare (type u64 bits) (type u32 places buf))
  (let ((o buf) (d (+ buf 48)) (y 0))
    (declare (type u32 o d) (type s32 y))
    (dt-expand (logand bits #x7FFFFFFFFFFFFFFF))
    (dt-round d (+ places 1))
    (setq y (- *dt-exp* 1))
    (when (= (ash bits -63) 1) (mem-write 8 o 45) (setq o (+ o 1)))
    (dotimes (i (+ places 1))
      (when (= i 1) (mem-write 8 o 46) (setq o (+ o 1)))
      (mem-write 8 o (mem-read 8 (+ d i)))
      (setq o (+ o 1)))
    (when (/= y 0)
      (mem-write 8 o 101)
      (mem-write 8 (+ o 1) (if (< y 0) 45 43))
      (setq o (+ o 2))
      (setq o (+ o (dt-udec o (if (< y 0) (- y) y)))))
    (- o buf)))
