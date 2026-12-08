;;;; acpichk.lisp - acpichk [--set TABLES RSDP] FILE...: lengths, checksums, entries, AML and pointers checked.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The checks are src/lib/acpi/check.lisp's: a line for each table, "ok" or each problem; the pointers are
;;;; followed in a memory image or a set. Exit status 1 when there is a problem.

(in-package :lib.acpi)

(defun chk-main ()
  (let ((i 0) (bad 0) (files 0))
    (declare (type u32 i files) (type u8 bad))
    (tool-memory)
    (loop while (arg-get i) do
      (cond ((arg= "--set") (when (< (arg-load-set (+ i 1)) 0) (setq bad 1)) (setq i (+ i 2)))
            (t (when (< (arg-load i) 0) (setq bad 1))))
      (setq files (+ files 1) i (+ i 1)))
    (if (= files 0)
        (progn (host-write-string "usage: acpichk [--set TABLES RSDP] FILE...") (host-newline) 2)
        (let ((p (acpi-check-tables)))
          (declare (type u32 p))
          (host-write-dec *in-count*) (host-write-string " tables, ") (host-write-dec p)
          (host-write-string (if (= p 1) " problem" " problems")) (host-newline)
          (if (or (> p 0) (= bad 1)) 1 0)))))

(define-entry main "main" ()
  (run:host-exit-status (chk-main)))
