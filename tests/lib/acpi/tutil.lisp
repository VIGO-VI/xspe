;;;; tutil.lisp - what the tests of src/lib/acpi share: byte sums and compares, a Buffer's PkgLength written and read.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib.acpi)

(defun t-sum (ea n)
  "the byte sum mod 256, counted here"
  (declare (type u32 ea n))
  (let ((s 0))
    (declare (type u32 s))
    (dotimes (k n) (setq s (logand (+ s (mem-read 8 (+ ea k))) 255)))
    s))

(defun t-same (a b n)
  (declare (type u32 a b n))
  (let ((d 0))
    (declare (type u32 d))
    (dotimes (k n) (unless (= (mem-read 8 (+ a k)) (mem-read 8 (+ b k))) (setq d 1)))
    (= d 0)))

(defun t-pkglength (n)
  "Buffer (N) {N zero bytes} made as nodes, written, read back, written again"
  (declare (type u32 n))
  (let* ((data (stage-alloc n)) (out (stage-alloc (+ n 16))) (again (stage-alloc (+ n 16)))
         (b (an-new #x11)) (size (fa-int-node (int-op-for n) n)) (bytes (an-new +k-bytes+)))
    (declare (type u32 data out again b size bytes))
    (dotimes (k (min n 64)) (mem-write 8 (+ data k) k))    ; what the bytes are does not matter past these
    (setf (aref *an-ea* bytes) data (aref *an-len* bytes) n)
    (an-append b (an-append b 0 size) bytes)
    (ao-begin out (+ n 16))
    (aml-encode b)
    (let ((len (- *ao-pos* out)))
      (declare (type u32 len))
      ;; Buffer (11h), then the PkgLength: its lead byte's bits 7-6 are the count of bytes that follow it
      (host-write-string "buffer ") (host-write-dec n) (host-write-string ": ") (host-write-dec len)
      (host-write-string " bytes, PkgLength ") (host-write-dec (+ (ash (mem-read 8 (+ out 1)) -6) 1))
      (host-write-string " bytes")
      (let ((root (aml-decode out len)))
        (declare (type u32 root))
        (ao-begin again (+ n 16))
        (aml-encode (an-child root))
        (host-write-string (if (and (= *aml-bad* 0) (= (- *ao-pos* again) len) (t-same again out (min len 80))
                                    (t-same (- *ao-pos* 16) (+ out (- len 16)) 16))
                               ", read and written again the same" ", read and written again DIFFERENT")))
      (host-newline)))
  nil)

