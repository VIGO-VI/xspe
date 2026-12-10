;;;; aes.lisp - the AES transformations the AES-NI pages name (ShiftRows, SubBytes, MixColumns, their inverses, SubWord, RotWord).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The Operation sections of AESENC, AESENCLAST, AESDEC, AESDECLAST,
;;;; AESIMC and AESKEYGENASSIST ([SDM] Vol. 2A) call the transformations of
;;;; [FIPS197] by their names and do not define them: sdmgen reads each call
;;;; as the macro of the same name below. The state is the 128-bit operand,
;;;; byte i its bits 8i to 8i + 7: row i mod 4 of column i / 4 ([FIPS197]
;;;; 3.4, the input bytes in order; as src/isa/a64/crypto.lisp reads AESE).
;;;; A word of AESKEYGENASSIST (X1, X3) is 32 bits, byte 0 its low 8:
;;;; RotWord([a0 a1 a2 a3]) = [a1 a2 a3 a0] ([FIPS197] 5.2) is a rotation
;;;; right by 8 bits. The S-boxes and the GF(2^8) products ([FIPS197] 4.2,
;;;; 5.1.1, 5.1.3, 5.3.3) are tables made at transpile time.

(in-package :isa.x86)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; GF(2^8) of AES: x^8 + x^4 + x^3 + x + 1 ([FIPS197] 4.2)
  (defun x86-gf-mul (a b)
    (let ((p 0))
      (dotimes (k 8 p)
        (when (oddp b) (setq p (logxor p a)))
        (setq a (logand (logxor (ash a 1) (if (>= a 128) #x11B 0)) #xFF) b (ash b -1)))))
  ;; SubBytes' S-box: the inverse (a^254, 0 for 0), then the affine map ([FIPS197] 5.1.1)
  (defun x86-aes-sbox-entry (i)
    (let ((b 1) (s 0))
      (dotimes (k 254) (setq b (x86-gf-mul b i)))
      (when (= i 0) (setq b 0))
      (setq s b)
      (dotimes (k 4) (setq b (logand (logior (ash b 1) (ash b -7)) #xFF) s (logxor s b)))
      (logxor s #x63)))
  ;; byte I of ShiftRows (DIR 1) or InvShiftRows (DIR -1): row r = I mod 4 of column c = I / 4 is row r of
  ;; column (c + DIR * r) mod 4 ([FIPS197] 5.1.2, 5.3.1)
  (defun x86-aes-shift-index (i dir)
    (+ (* 4 (mod (+ (floor i 4) (* dir (mod i 4))) 4)) (mod i 4))))

(declaim (type (simple-array (unsigned-byte 8) (256)) *x86-aes-sbox* *x86-aes-inv-sbox*
               *x86-gf-mul2* *x86-gf-mul3* *x86-gf-mul9* *x86-gf-mul11* *x86-gf-mul13* *x86-gf-mul14*))
(defmacro x86-byte-table ((i) expr)
  `(let ((v (make-array 256 :element-type '(unsigned-byte 8)))) (dotimes (,i 256 v) (setf (aref v ,i) ,expr))))
(defvar *x86-aes-sbox* (x86-byte-table (i) (x86-aes-sbox-entry i)))
(defvar *x86-aes-inv-sbox*
  (let ((v (make-array 256 :element-type '(unsigned-byte 8))))
    (dotimes (i 256 v) (setf (aref v (x86-aes-sbox-entry i)) i))))
(defvar *x86-gf-mul2* (x86-byte-table (i) (x86-gf-mul i 2)))
(defvar *x86-gf-mul3* (x86-byte-table (i) (x86-gf-mul i 3)))
(defvar *x86-gf-mul9* (x86-byte-table (i) (x86-gf-mul i 9)))
(defvar *x86-gf-mul11* (x86-byte-table (i) (x86-gf-mul i 11)))
(defvar *x86-gf-mul13* (x86-byte-table (i) (x86-gf-mul i 13)))
(defvar *x86-gf-mul14* (x86-byte-table (i) (x86-gf-mul i 14)))

(defmacro x86-aes-shift-rows (state &optional (dir 1))
  "ShiftRows of the 128-bit STATE (DIR -1: InvShiftRows)"
  (let ((s (gensym "S")))
    `(let ((,s ,state))
       (logior ,@(loop for i below 16 collect `(ash (lane-le 8 ,s ,(x86-aes-shift-index i dir)) ,(* 8 i)))))))
(defmacro x86-aes-inv-shift-rows (state) `(x86-aes-shift-rows ,state -1))

(defmacro x86-aes-sub-bytes (state &optional (n 16) (table '*x86-aes-sbox*))
  "SubBytes of the STATE's N bytes (TABLE *x86-aes-inv-sbox*: InvSubBytes)"
  (let ((s (gensym "S")))
    `(let ((,s ,state))
       (vlanes-le 8 ,n (i) (aref ,table (lane-le 8 ,s i))))))
(defmacro x86-aes-inv-sub-bytes (state) `(x86-aes-sub-bytes ,state 16 *x86-aes-inv-sbox*))

(defmacro x86-aes-mix-columns (state &optional inv)
  "MixColumns of the STATE: byte r of a column is 2 a_r ^ 3 a_r+1 ^ a_r+2 ^ a_r+3 of the column's bytes
   ([FIPS197] 5.1.3); INV: InvMixColumns, 14 a_r ^ 11 a_r+1 ^ 13 a_r+2 ^ 9 a_r+3 (5.3.3)"
  (let ((s (gensym "S")))
    `(let ((,s ,state))
       (logior
        ,@(loop for i below 16
                for col = (* 4 (floor i 4)) and row = (mod i 4)
                for a = (loop for k below 4 collect `(lane-le 8 ,s ,(+ col (mod (+ row k) 4))))
                collect `(ash ,(if inv
                                   `(logxor (aref *x86-gf-mul14* ,(first a)) (aref *x86-gf-mul11* ,(second a))
                                            (aref *x86-gf-mul13* ,(third a)) (aref *x86-gf-mul9* ,(fourth a)))
                                   `(logxor (aref *x86-gf-mul2* ,(first a)) (aref *x86-gf-mul3* ,(second a))
                                            ,(third a) ,(fourth a)))
                              ,(* 8 i)))))))
(defmacro x86-aes-inv-mix-columns (state) `(x86-aes-mix-columns ,state t))

(defmacro x86-aes-sub-word (word) "SubWord of a 32-bit WORD ([FIPS197] 5.2)" `(x86-aes-sub-bytes ,word 4))
(defmacro x86-aes-rot-word (word)
  "RotWord of a 32-bit WORD ([FIPS197] 5.2): [a0 a1 a2 a3] to [a1 a2 a3 a0], byte 0 the low 8 bits"
  (let ((w (gensym "W")))
    `(let ((,w ,word)) (logior (ash ,w -8) (ash (wrap 8 ,w) 24)))))
