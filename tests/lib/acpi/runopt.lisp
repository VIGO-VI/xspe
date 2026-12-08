;;;; runopt.lisp - a machine with ACPI tables for acpi_options: (:acpi) among its options, a set made at boot.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The way a machine (q35) takes the ACPI options of src/run/machine.lisp's catalog: it names (:acpi) and calls
;;;; FORM-SET, which reads them. At boot it makes q35set.lsp's set, embedded here as a form, and prints it as
;;;; acpidis --set would (the tables, then acpichk's lines).

(defpackage :acpiopt
  (:use :cl :core :lib :run :lib.acpi))

(in-package :acpiopt)

(declaim (type u64 *frames-run*))
(defparameter *frames-run* 0)

(define-machine-options "IMAGE: anything (the test machine boots nothing)"
  (:acpi))

(defun machine-options-check () 0)

(define-acpi-form machine-set (ram)
  (acpi-tables
    (facs)
    (definition-block "DSDT" 1 "XSPE" "TEST" 1
      (scope \\_SB (device PCI0 (name _HID (eisaid "PNP0A08")) (name _UID 0))))
    (fadt :rev 3 :length 244 :firmware-ctrl (ref "FACS") :dsdt (ref "DSDT") :sci-int 9)
    (madt :local-apic-address #xFEE00000 :flags 1 (local-apic :processor-uid 0 :apic-id 0 :flags 1))
    (srat (memory-affinity :proximity-domain 0 :base-address 0 :length ($ ram) :flags 1))
    (rsdt)))

(defun machine-boot ()
  (aml-reset (stage-alloc #x100000) #x100000)
  (if (< (form-set (machine-set #x8000000) #x10000) 0)
      (progn (host-write-string "boot: the set failed") (host-newline) 1)
      (progn
        (host-write-string "boot: tables ") (host-write-dec *set-tables-size*) (host-write-string ", rsdp ")
        (host-write-dec *set-rsdp-size*) (host-newline)
        (aml-reset (stage-alloc #x100000) #x100000)
        (acpi-input-set *set-tables* *set-tables-size* *set-rsdp*)
        (dotimes (k *in-count*)
          (unless (= (le-read (in-table-ea k) 4) (sig "DSDT"))
            (acpi-print-lisp (in-table-ea k) (in-table-len k))))
        (acpi-check-tables)
        0)))

(defun machine-frames () *frames-run*)

(defun machine-run (until)
  (declare (type u64 until) (ignorable until))
  (setq *frames-run* (+ *frames-run* 1))
  +run-go+)

(define-machine-entry)
