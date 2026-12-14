;;;; pm4mtl_compute.lisp - a GCN kernel's stores through Metal, read back (pm4_mtl_compute).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The kernel: v_mov_b32 v0, s4 (the value); v_mov_b32 v1, s5 (16 dwords); buffer_store_dword
;;;; v0, v1, s[0:3], 0 twice, once without IDXEN (SOFFSET s127 + offset 0: dword 0) and once with
;;;; it (stride 4 from V# word 1 times v1: dword 16); s_endpgm. The pair uploads the V#'s guest
;;;; buffer and the stores land in that copy; a flush commits the frame, and the test reads it back
;;;; with host-mtlp-get. A sentinel at dword 32 proves the upload and read path separately from
;;;; what the kernel writes.

(in-package :present)

(defun pm4c-w (at v)
  (declare (type u32 at v))
  (mem-write 32 at v :le)
  nil)

(defvar *pm4c-user* (make-array 16 :element-type 'u32 :initial-element 0))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (blk 0) (w0 0) (w16 0) (sen 0))
      (declare (type (simple-array u32 (16)) u) (type u32 at blk w0 w16 sen))
      ;; the V# (base 0x30000000, stride 4), the value in s4, the index in s5 (16 dwords)
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 4) #xCAFEF00D (aref u 5) 16)
      (pm4c-w (+ #x30000000 128) #xAABBCCDD)
      (pm4c-w at #x7E000204)           ; v_mov_b32 v0, s4
      (pm4c-w (+ at 4) #x7E020205)     ; v_mov_b32 v1, s5
      (pm4c-w (+ at 8) #xE0700000)     ; buffer_store_dword v0, v1, s[0:3], 0 (no IDXEN: dword 0)
      (pm4c-w (+ at 12) #x7F000001)    ; VADDR v1, VDATA v0, SOFFSET s127
      (pm4c-w (+ at 16) #xE0702000)    ; the same with IDXEN: stride * v1 -> dword 16
      (pm4c-w (+ at 20) #x7F000001)
      (pm4c-w (+ at 24) #xBF810000)    ; s_endpgm
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      ;; the kernel's writes reach the shared upload buffer only when the frame is committed
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (host-mtlp-get (present-upload-local p blk) 4)
              w16 (host-mtlp-get (+ (present-upload-local p blk) 64) 4)
              sen (host-mtlp-get (+ (present-upload-local p blk) 128) 4)))
      (host-write-string "pm4 compute block=") (host-write-udec (if (= blk #xFFFFFFFF) 0 1))
      (host-write-string " dword0=#x") (host-write-hex w0 8)
      (host-write-string " dword16=#x") (host-write-hex w16 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " reason=") (host-write-udec pm4mtl:*pm4mtl-cs-reason*)
      (host-newline)
      (present-close)
      (unless (and (/= blk #xFFFFFFFF) (= w0 #xCAFEF00D) (= w16 #xCAFEF00D)
                   (= sen #xAABBCCDD))
        (host-write-string "FAIL: the kernel's stores did not read back") (host-newline)
        (return-from main 1))))
  0)
