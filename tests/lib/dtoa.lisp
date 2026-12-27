;;;; dtoa.lisp - the ECMA-262 9.8.1 spelling of doubles (src/lib/dtoa.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib)

(defconstant +dtoa-buf+ #x100000)

(defun show-f64 (bits)
  (declare (type u64 bits))
  (host-write-bytes +dtoa-buf+ (f64-str bits +dtoa-buf+))
  (host-newline)
  nil)

;; the reference is python3's format(x, '.Nf') and format(x, '.Ne'), which are exact too
(defun show-places (bits places)
  (declare (type u64 bits) (type u32 places))
  (host-write-bytes +dtoa-buf+ (f64-fixed bits places +dtoa-buf+))
  (host-write-string " ")
  (host-write-bytes +dtoa-buf+ (f64-scientific bits places +dtoa-buf+))
  (host-newline)
  nil)

(define-entry main "main" ()
  (show-f64 #x7FF8000000000000)         ; NaN
  (show-f64 #xFFF0000000000000)         ; -Infinity
  (show-f64 #x8000000000000000)         ; -0 spells 0
  (show-f64 #x3FB999999999999A)         ; 0.1
  (show-f64 #x3FD3333333333334)         ; 0.1 + 0.2, seventeen digits
  (show-f64 #x3FD5555555555555)         ; 1/3
  (show-f64 #x400921FB54442D18)         ; pi
  (show-f64 #xC05EDCCCCCCCCCCD)         ; -123.45
  (show-f64 #x41EFFFFFFFE00000)         ; 4294967295
  (show-f64 #x444B1AE4D6E2EF50)         ; 1e21 is the first with an exponent
  (show-f64 #x4415AF1D78B58C40)         ; 100000000000000000000
  (show-f64 #x3EB0C6F7A0B5ED8D)         ; 0.000001
  (show-f64 #x3E7AD7F29ABCAF48)         ; 1e-7
  (show-f64 #x6982C9D0B1923744)         ; 1.7976931348623156e+200, the nearest of two 17-digit forms
  (show-f64 #x168E9E369AA2B597)         ; 5e-200
  (show-f64 #x3FEFFFFFFFFFFFFF)         ; a carry through every digit at 15 and 16 digits
  (show-places #x3FF8000000000000 0)    ; 1.5, a tie to even
  (show-places #x4004000000000000 0)    ; 2.5
  (show-places #x3FE0000000000000 0)    ; 0.5
  (show-places #x3FE0000000000001 0)    ; the next one is past the half
  (show-places #x3FDCCCCCCCCCCCCD 0)    ; 0.45
  (show-places #x3FF0147AE147AE14 2)    ; 1.005 is less than that
  (show-places #xC05EDCCCCCCCCCCD 1)    ; -123.45
  (show-places #x3F50624DD2F1A9FC 2)    ; 0.001
  (show-places #x3FEFFFFFFFFFFFFF 3)    ; a carry into the units
  (show-places #x3FB999999999999A 20)   ; 0.1
  (show-places #x444B1AE4D6E2EF50 2)    ; 1e21
  0)

#-ctil (main)
