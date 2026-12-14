;;;; pm4mtl_cbank.lisp - a GCN scalar load from the constant bank, stored through Metal.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The kernel: s_load_dword s10, s[8:9], 0 (the bank's first dword); v_mov_b32 v0, s10;
;;;; v_mov_b32 v1, s5 (0); buffer_store_dword v0, v1, s[0:3], 0; s_endpgm. The pair uploads the
;;;; V#'s range and the 4 KiB constant bank at user word 8, the translator emits an AIR buffer
;;;; load from the bank, and the test reads the stored constant back after a flush. A second
;;;; program uses s_load_dwordx2, which this slice refuses by name.

(in-package :present)

(defun pm4c-w (at v)
  (declare (type u32 at v))
  (mem-write 32 at v :le)
  nil)

(defun pm4c-get (blk off)
  "the V#'s dword at byte offset OFF: guest memory when imported in place, else the upload copy"
  (declare (type u32 blk off))
  (if (= pm4mtl:*pm4mtl-cs-imported* 1)
      (mem-read 32 (wrap 32 (+ #x30000000 off)) :le)
      (host-mtlp-get (+ (present-upload-local *present* blk) off) 4)))

(defvar *pm4c-user* (make-array 16 :element-type 'u32 :initial-element 0))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (at2 #x1100)
           (blk 0) (w0 0) (sen 0) (size 0) (refused 0) (reason 0) (trans 0) (ok 0))
      (declare (type (simple-array u32 (16)) u)
               (type u32 at at2 blk w0 sen size refused reason trans ok))
      ;; the V# (base 0x30000000, stride 4, 32 records), the constant bank at 0x30001000
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 2) 32
            (aref u 5) 0 (aref u 8) #x30001000 (aref u 9) 0)
      (pm4c-w #x30001000 #xDEADBEEF)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      (pm4c-w at #xC0050800)           ; s_load_dword s10, s[8:9], 0
      (pm4c-w (+ at 4) #x7E00020A)     ; v_mov_b32 v0, s10
      (pm4c-w (+ at 8) #x7E020205)     ; v_mov_b32 v1, s5
      (pm4c-w (+ at 12) #xE0700000)    ; buffer_store_dword v0, v1, s[0:3], 0
      (pm4c-w (+ at 16) #x7F000001)    ; VADDR v1, VDATA v0, SOFFSET s127
      (pm4c-w (+ at 20) #xBF810000)    ; s_endpgm
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (pm4c-get blk 0)
              sen (pm4c-get blk 124)
              size pm4mtl:*pm4mtl-cs-size*))
      (host-write-string "pm4 cbank dword0=#x") (host-write-hex w0 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " range=") (host-write-udec size)
      (host-write-string " imported=") (host-write-udec pm4mtl:*pm4mtl-cs-imported*)
      (host-write-string " cbank-imported=") (host-write-udec pm4mtl:*pm4mtl-cs-cbank-imported*)
      (host-write-string " reason=") (host-write-udec pm4mtl:*pm4mtl-cs-reason*)
      (host-write-string " translator=") (host-write-udec pm4mtl:*pm4mtl-refused*)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= w0 #xDEADBEEF) (= sen #xAABBCCDD) (= size 128))
        (setq ok 1))
      ;; the wider scalar form is not covered: s_load_dwordx2 is refused by name
      (pm4c-w at2 #xC0450800)
      (pm4c-w (+ at2 4) #xBF810000)
      (setq blk (pm4mtl:pm4mtl-compute p at2 u 1 1 1)
            refused (if (= blk #xFFFFFFFF) 1 0)
            reason pm4mtl:*pm4mtl-cs-reason*
            trans pm4mtl:*pm4mtl-refused*
            size pm4mtl:*pm4mtl-cs-size*)
      (host-write-string "pm4 cbank refused=") (host-write-udec refused)
      (host-write-string " reason=") (host-write-udec reason)
      (host-write-string " translator=") (host-write-udec trans)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (= refused 1) (= reason 2) (= trans 5) (= size 0))
        (setq ok (+ ok 1)))
      (present-close)
      (unless (= ok 2)
        (host-write-string "FAIL: the constant bank load or its refusal is wrong") (host-newline)
        (return-from main 1))))
  0)
