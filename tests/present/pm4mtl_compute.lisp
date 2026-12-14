;;;; pm4mtl_compute.lisp - a GCN kernel's stores through Metal, read back (pm4_mtl_compute).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The kernel: v_mov_b32 v0, s4 (the value); v_mov_b32 v1, s5 (a dword index); buffer_store_dword
;;;; v0, v1, s[0:3], 0 twice, once without IDXEN (SOFFSET s127 + offset 0: dword 0) and once with
;;;; it (stride 4 from V# word 1 times v1); s_endpgm. The pair binds the V#'s declared byte range,
;;;; NUM_RECORDS times STRIDE, in place from guest memory where the Metal buffer plan imports it,
;;;; and its stores land there; a flush commits the frame, and the test reads it back.
;;;;
;;;; Four runs: the declared range is 32 dwords (128 bytes) and its last dword holds a sentinel; the
;;;; index then moves to that last dword, which the kernel overwrites; a descriptor whose range
;;;; is far beyond PM4MTL-CS-MAX is refused before anything is uploaded or dispatched; and with the
;;;; guest-import fact off, the plan copies the range and the stores land in the upload copy.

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
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (blk 0)
           (w0 0) (w16 0) (sen 0) (last 0) (size 0) (refused 0) (reason 0) (ok 0)
           (imported 0) (copied 0) (guest 0) (mode 0))
      (declare (type (simple-array u32 (16)) u)
               (type u32 at blk w0 w16 sen last size refused reason ok imported copied guest mode))
      ;; the V# (base 0x30000000, stride 4, 32 records), the value in s4, the index in s5
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 2) 32
            (aref u 4) #xCAFEF00D (aref u 5) 16)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      (pm4c-w at #x7E000204)           ; v_mov_b32 v0, s4
      (pm4c-w (+ at 4) #x7E020205)     ; v_mov_b32 v1, s5
      (pm4c-w (+ at 8) #xE0700000)     ; buffer_store_dword v0, v1, s[0:3], 0 (no IDXEN: dword 0)
      (pm4c-w (+ at 12) #x7F000001)    ; VADDR v1, VDATA v0, SOFFSET s127
      (pm4c-w (+ at 16) #xE0702000)    ; the same with IDXEN: stride * v1
      (pm4c-w (+ at 20) #x7F000001)
      (pm4c-w (+ at 24) #xBF810000)    ; s_endpgm
      ;; 1: the declared 128 bytes are uploaded, sentinel and all, and the stores land
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (pm4c-get blk 0)
              w16 (pm4c-get blk 64)
              sen (pm4c-get blk 124)
              size pm4mtl:*pm4mtl-cs-size*
              imported pm4mtl:*pm4mtl-cs-imported*))
      (host-write-string "pm4 compute range=") (host-write-udec size)
      (host-write-string " dword0=#x") (host-write-hex w0 8)
      (host-write-string " dword16=#x") (host-write-hex w16 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " imported=") (host-write-udec imported)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= size 128) (= w0 #xCAFEF00D) (= w16 #xCAFEF00D)
                 (= sen #xAABBCCDD))
        (setq ok 1))
      ;; 2: the last dword of the declared range is addressable
      (setf (aref u 5) 31)
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq last (pm4c-get blk 124)
              size pm4mtl:*pm4mtl-cs-size*))
      (host-write-string "pm4 compute last=#x") (host-write-hex last 8)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= size 128) (= last #xCAFEF00D))
        (setq ok (+ ok 1)))
      ;; 3: 4 GiB of records is beyond the slice, refused before an upload or a dispatch
      (setf (aref u 2) #x40000000 (aref u 5) 16)
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1)
            refused (if (= blk #xFFFFFFFF) 1 0)
            reason pm4mtl:*pm4mtl-cs-reason*
            size pm4mtl:*pm4mtl-cs-size*)
      (host-write-string "pm4 compute refused=") (host-write-udec refused)
      (host-write-string " reason=") (host-write-udec reason)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (= refused 1) (= reason 6) (= size 0))
        (setq ok (+ ok 1)))
      ;; 4: with the guest-import fact off, the plan copies the V# range into the upload buffer and
      ;; the kernel stores into the copy, leaving the guest sentinel unchanged
      (bufplan-set-class :mtl :guest-import 0)
      (setf (aref u 2) 32 (aref u 5) 31)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq copied (host-mtlp-get (+ (present-upload-local p blk) 124) 4)
              guest (mem-read 32 (wrap 32 (+ #x30000000 124)) :le)
              mode pm4mtl:*pm4mtl-cs-imported*))
      (host-write-string "pm4 compute copy stored=#x") (host-write-hex copied 8)
      (host-write-string " guest=#x") (host-write-hex guest 8)
      (host-write-string " mode=") (host-write-udec mode)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= copied #xCAFEF00D) (= guest #xAABBCCDD) (= mode 0))
        (setq ok (+ ok 1)))
      (present-close)
      (unless (= ok 4)
        (host-write-string "FAIL: the V#'s range was not sized, addressed and refused") (host-newline)
        (return-from main 1))))
  0)
