;;;; option.lisp - what the command line gives the tables: the headers' OEM and creator fields, a dumped set.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Every machine with ACPI takes the same options (src/run/machine.lisp's ACPI catalog: a machine names
;;;; (:acpi) among its options and gets them all), whose variables are these. A :path option's variable holds
;;;; the index of its argument (#xFFFFFFFF when the option is not given), read here with HOST-ARG; a :number
;;;; option's holds its value, #x100000000 when it is not given.
;;;;
;;;;   --acpi-oem-id ID           the OEM ID of every table and of the RSDP (6 characters; [ACPI66] 5.2.6)
;;;;   --acpi-oem-table-id ID     the OEM Table ID of every table (8 characters)
;;;;   --acpi-oem-revision N      the OEM Revision of every table
;;;;   --acpi-creator-id ID       the Creator ID of every table (4 characters)
;;;;   --acpi-creator-revision N  the Creator Revision of every table
;;;;   --acpi-tables FILE         a dumped set served in place of the machine's (loader.lisp, SET-APPLY-DUMP)
;;;;   --acpi-merge FILE          a dumped set's tables over the machine's: each replaces the machine's table of
;;;;                              its signature, an SSDT is added
;;;;
;;;; The given header fields win over what the machine's forms say (a board emulated is the point); a table of
;;;; a dumped set keeps its own header. Shorter IDs are padded with spaces, as firmware pads them.

(in-package :lib.acpi)

(defconstant +opt-none+ #xFFFFFFFF)
(defconstant +opt-no-number+ #x100000000)
(declaim (type u32 *opt-acpi-oem-id* *opt-acpi-oem-table-id* *opt-acpi-creator-id* *opt-acpi-tables*
               *opt-acpi-merge*)
         (type u64 *opt-acpi-oem-revision* *opt-acpi-creator-revision*))
(defparameter *opt-acpi-oem-id* #xFFFFFFFF)
(defparameter *opt-acpi-oem-table-id* #xFFFFFFFF)
(defparameter *opt-acpi-creator-id* #xFFFFFFFF)
(defparameter *opt-acpi-oem-revision* #x100000000)
(defparameter *opt-acpi-creator-revision* #x100000000)
(defparameter *opt-acpi-tables* #xFFFFFFFF)
(defparameter *opt-acpi-merge* #xFFFFFFFF)

(declaim (type u32 *opt-buf*))
(defparameter *opt-buf* 0 "room for one argument")

(defun opt-text (i ea n)
  "argument I's text into the N bytes at EA, padded with spaces -> T, or NIL when I is no argument (EA as it was)"
  (declare (type u32 i ea n))
  (if (= i +opt-none+)
      nil
      (progn
        (when (= *opt-buf* 0) (setq *opt-buf* (stage-alloc 4096)))
        (let ((len (host-arg i *opt-buf* 4000)))
          (declare (type s32 len))
          (if (< len 0)
              nil
              (progn (dotimes (k n) (mem-write 8 (+ ea k) (if (< k len) (mem-read 8 (+ *opt-buf* k)) 32)))
                     t))))))

(defun acpi-header-options (ea)
  "the given header fields into the header of the table at EA"
  (declare (type u32 ea))
  (opt-text *opt-acpi-oem-id* (+ ea 10) 6)
  (opt-text *opt-acpi-oem-table-id* (+ ea 16) 8)
  (unless (= *opt-acpi-oem-revision* +opt-no-number+) (le-write (+ ea 24) 4 *opt-acpi-oem-revision*))
  (opt-text *opt-acpi-creator-id* (+ ea 28) 4)
  (unless (= *opt-acpi-creator-revision* +opt-no-number+) (le-write (+ ea 32) 4 *opt-acpi-creator-revision*))
  nil)

(defun acpi-rsdp-options (ea)
  "the given OEM ID into the RSDP at EA"
  (declare (type u32 ea))
  (opt-text *opt-acpi-oem-id* (+ ea 9) 6)
  nil)
