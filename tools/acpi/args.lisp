;;;; args.lisp - what the ACPI tools share: their command line's arguments, files and memory.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib.acpi)

(declaim (type u32 *arg-buf* *arg-len*))
(defparameter *arg-buf* 0 "the argument ARG-GET copied last")
(defparameter *arg-len* 0)

(defun arg-get (i)
  "command-line argument I (0 the first after the program's name) copied to *ARG-BUF* -> T, or NIL past the last"
  (declare (type u32 i))
  (when (= *arg-buf* 0) (setq *arg-buf* (stage-alloc 4096)))
  (let ((n (host-arg i *arg-buf* 4000)))
    (declare (type s32 n))
    (if (< n 0) nil (progn (setq *arg-len* n) t))))

(defmacro arg= (s) `(tok= *arg-buf* *arg-len* ,s))

(defun tool-memory ()
  "the AML pool and an empty list of tables"
  (let ((pool (stage-alloc #x1000000)))
    (declare (type u32 pool))
    (aml-reset pool #x1000000)
    (setq *in-count* 0 *in-mapped* 0)
    nil))

(defun arg-load (i)
  "the file argument I names, its tables listed -> 0, or -1 (said)"
  (declare (type u32 i))
  (arg-get i)
  (let ((ea (acpi-load-file *arg-buf* *arg-len*)))
    (declare (type u32 ea))
    (if (= ea 0) -1 (acpi-input-load ea *file-size*))))

(defun arg-load-set (i)
  "arguments I and I+1, a set's etc/acpi/tables and etc/acpi/rsdp -> 0, or -1 (said)"
  (declare (type u32 i))
  (let ((tables 0) (tlen 0) (rsdp 0))
    (declare (type u32 tables tlen rsdp))
    (when (arg-get i) (setq tables (acpi-load-file *arg-buf* *arg-len*) tlen *file-size*))
    (when (and (/= tables 0) (arg-get (+ i 1))) (setq rsdp (acpi-load-file *arg-buf* *arg-len*)))
    (cond ((or (= tables 0) (= rsdp 0)) -1)
          ((not (rsdp-p rsdp)) (host-write-string "acpi: the second file is no RSDP") (host-newline) -1)
          (t (acpi-input-set tables tlen rsdp) 0))))
