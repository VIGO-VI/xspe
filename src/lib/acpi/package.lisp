;;;; package.lisp - the LIB.ACPI package: ACPI tables and AML, parsed and generated; the fw_cfg table loader.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :lib.acpi
  (:use :cl :core :lib)
  (:export
    ;; the output cursor, checksums, signatures (out.lisp)
    #:ao-begin #:ao-u8 #:ao-le #:ao-zero #:ao-copy #:ao-align #:*ao-pos* #:*ao-end* #:*ao-full*
    #:le-read #:le-write #:acpi-sum #:acpi-checksum-set #:sig #:put-hex #:put-0x #:put-quoted #:put-sig
    ;; layouts (layout.lisp, tables.lisp)
    #:define-acpi-layout #:acpi-layout-of-sig #:acpi-layout-size #:+hdr-size+
    ;; the Lisp form's reader (sexp.lisp)
    #:sx-read #:*sx-slots* #:*form-bad*
    ;; AML (aml.lisp, amldec.lisp, amlenc.lisp)
    #:aml-reset #:aml-decode #:aml-encode #:*aml-bad* #:aml-node-count
    ;; the printers (asl.lisp, lform.lisp)
    #:acpi-print-lisp #:aml-print-asl #:aml-print-lisp
    ;; forms (form.lisp)
    #:define-acpi-form #:acpi-form-read #:asl-read #:asl-text-p #:form-table #:sx-first
    ;; the table set and the fw_cfg loader script (loader.lisp)
    #:form-set #:set-find #:*set-tables* #:*set-tables-size* #:*set-rsdp* #:*set-rsdp-size*
    #:*set-loader* #:*set-loader-size* #:loader-allocate #:loader-add-pointer #:loader-add-checksum
    #:loader-write-pointer
    ;; inputs and the checker (input.lisp, check.lisp)
    #:acpi-input-load #:acpi-input-set #:acpi-load-file #:*file-size* #:acpi-check-tables #:*in-count*
    #:in-table-ea #:in-table-len))
