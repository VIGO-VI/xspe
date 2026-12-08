;;;; blob.lisp - the blob reader (src/lib/fdt/dtb.lisp) on a small blob and on copies of it broken one way each
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Evaluated (fdt_blob) and lowered to C (lower_fdt_blob); both print the same. The blob: / { a = <1>; c { b =
;;;; "x"; }; }, as fdt-blob writes it (dtc's layout, [DTSPEC] 5): the header, one terminating reservation at 0x28,
;;;; the structure block at 0x38, the strings after it. Each case changes one word of a copy and reads it: the
;;;; reader takes it or says why not, and never reads outside the SIZE bytes it is given.

(in-package :lib.fdt)

(defvar *bl-base* 0)
(defvar *bl-size* 0)
(defvar *bl-copy* 0)
(declaim (type u32 *bl-base* *bl-size* *bl-copy*))

(defun bl-fresh ()
  "a fresh copy of the good blob -> its structure block's offset"
  (guest-move *bl-copy* *bl-base* *bl-size*)
  (mem-read 32 (+ *bl-copy* 8)))

(defun bl-read (size)
  (if (fdt-dtb-parse *bl-copy* size)
      (progn (host-write-string "taken: ") (host-write-udec (fdt-node-count)) (host-write-string " nodes, ")
             (host-write-udec (fdt-prop-count)) (host-write-string " properties") (host-newline))
      (progn (host-write-string "refused, error ") (host-write-dec *fdt-err*) (host-newline))))

(defmacro bl-case (title &body change)
  "the good blob changed by CHANGE (S the structure block's offset in the copy), read"
  `(let ((s (bl-fresh)))
     (declare (type u32 s) (ignorable s))
     (host-write-string ,title) (host-write-string ": ")
     ,@change
     (bl-read *bl-size*)))

(define-entry main "main" ()
  (stage-reset)
  (fdt-init #x10000 #x1000)
  (fdt-prop-cells +fdt-root+ "a" 1)
  (fdt-prop-str (fdt-node +fdt-root+ "c") "b" "x")
  (setq *bl-size* (fdt-blob))
  (setq *bl-base* (stage-alloc *bl-size*) *bl-copy* (stage-alloc (+ *bl-size* 64)))
  (guest-move *bl-base* *fdt-out* *bl-size*)
  (host-write-string "blob of ") (host-write-udec *bl-size*) (host-write-string " bytes, structure block at 0x")
  (host-write-hex (mem-read 32 (+ *bl-base* 8)) 1) (host-newline)
  (bl-case "as written")
  ;; FDT_NOP in place of a's FDT_PROP, length, name and value ([DTSPEC] 5.4.1): skipped, a is gone
  (bl-case "a's 16 bytes as four FDT_NOP"
    (dotimes (i 4) (mem-write 32 (+ *bl-copy* s 8 (* i 4)) 4)))
  ;; the header
  (bl-fresh)
  (host-write-string "its first 16 bytes only: ") (bl-read 16)
  (bl-case "magic d00dfeee" (mem-write 32 *bl-copy* #xd00dfeee))
  (bl-case "totalsize past the bytes given" (mem-write 32 (+ *bl-copy* 4) (+ *bl-size* 4)))
  (bl-case "totalsize 20" (mem-write 32 (+ *bl-copy* 4) 20))
  (bl-case "version 15, last_comp_version 15"
    (mem-write 32 (+ *bl-copy* 20) 15) (mem-write 32 (+ *bl-copy* 24) 15))
  (bl-case "last_comp_version 18" (mem-write 32 (+ *bl-copy* 24) 18))
  (bl-case "version 16: size_dt_struct not read" (mem-write 32 (+ *bl-copy* 20) 16)
    (mem-write 32 (+ *bl-copy* 36) #xffffff))
  (bl-case "off_dt_struct + 2" (mem-write 32 (+ *bl-copy* 8) (+ s 2)))
  (bl-case "size_dt_struct 0x10000" (mem-write 32 (+ *bl-copy* 36) #x10000))
  (bl-case "off_dt_strings past the end" (mem-write 32 (+ *bl-copy* 12) (+ *bl-size* 8)))
  (bl-case "off_mem_rsvmap 0x2c" (mem-write 32 (+ *bl-copy* 16) #x2c))
  (bl-case "a reservation with no terminator"
    (mem-write 32 (+ *bl-copy* 16) (- *bl-size* 16)) (mem-write 32 (+ *bl-copy* *bl-size* -4) 1))
  ;; the structure block
  (bl-case "the root named r" (mem-write 8 (+ *bl-copy* s 4) 114))
  (bl-case "c named c/" (mem-write 8 (+ *bl-copy* s 29) 47))
  (bl-case "a's name offset 0xffff" (mem-write 32 (+ *bl-copy* s 16) #xffff))
  (bl-case "b's length 0x1000" (mem-write 32 (+ *bl-copy* s 36) #x1000))
  (bl-case "token 7 for c's FDT_END_NODE" (mem-write 32 (+ *bl-copy* s 48) 7))
  (bl-case "FDT_END before the root ends" (mem-write 32 (+ *bl-copy* s 52) 9))
  (bl-case "an FDT_END_NODE too many" (mem-write 32 (+ *bl-copy* s 56) 2))
  (bl-case "FDT_NOP for FDT_END" (mem-write 32 (+ *bl-copy* s 56) 4))
  (bl-case "a again in the root, for c's FDT_BEGIN_NODE"
    ;; c's tag and name become FDT_PROP and length 0, and b's FDT_PROP a's name offset
    (mem-write 32 (+ *bl-copy* s 24) 3) (mem-write 32 (+ *bl-copy* s 28) 0)
    (mem-write 32 (+ *bl-copy* s 32) (mem-read 32 (+ *bl-copy* s 16))))
  0)

#-ctil (main)
