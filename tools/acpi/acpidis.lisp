;;;; acpidis.lisp - acpidis [--lisp] [--set TABLES RSDP] FILE...: ACPI tables as their form, AML as ASL.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each FILE is binary tables, acpidump's text or a memory image (src/lib/acpi/input.lisp). Every table is
;;;; printed as its Lisp form (src/lib/acpi/lform.lisp), which acpiasm reads back; a DSDT's or SSDT's AML as an
;;;; ASL listing that iasl compiles (src/lib/acpi/asl.lisp), or as the form with --lisp. Exit status 1 when a
;;;; file or its AML could not be read whole.

(in-package :lib.acpi)

(defun dis-main ()
  (let ((lisp 0) (i 0) (bad 0) (files 0))
    (declare (type u8 lisp bad) (type u32 i files))
    (tool-memory)
    (loop while (arg-get i) do
      (cond ((arg= "--lisp") (setq lisp 1))
            ((arg= "--asl") (setq lisp 0))
            ((arg= "--set") (when (< (arg-load-set (+ i 1)) 0) (setq bad 1)) (setq i (+ i 2) files (+ files 1)))
            (t (when (< (arg-load i) 0) (setq bad 1)) (setq files (+ files 1))))
      (setq i (+ i 1)))
    (if (= files 0)
        (progn (host-write-string "usage: acpidis [--lisp] [--set TABLES RSDP] FILE...") (host-newline) 2)
        (progn
          (dotimes (k *in-count*)
            (let* ((ea (in-table-ea k)) (len (in-table-len k)) (s (le-read ea 4))
                   (aml (or (= s (sig "DSDT")) (= s (sig "SSDT")))))
              (declare (type u32 ea len s))
              (host-write-string (if (and aml (= lisp 0)) "// " ";; "))
              (if (= (le-read ea 8) (sig "RSD PTR ")) (host-write-string "RSDP") (put-sig s 4))
              (host-write-string ", ") (host-write-dec len) (host-write-string " bytes")
              (when (= *in-mapped* 1) (host-write-string " at ") (put-hex (aref *in-addr* k)))
              (host-newline)
              (setq *aml-bad* 0)
              (if (and aml (= lisp 0))
                  (aml-print-asl (aml-decode (+ ea 36) (- len 36)) ea)
                  (acpi-print-lisp ea len))
              (when (= *aml-bad* 1) (setq bad 1))
              (host-newline)))
          bad))))

(define-entry main "main" ()
  (run:host-exit-status (dis-main)))
