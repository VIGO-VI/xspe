;;;; pm4mtl_tex.lisp - a GCN image_store and image_load through Metal.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The T# at user SGPRs 8..15 describes a 1 x 1 8_8_8_8 uint image at 0x30002000, whose texel is
;;;; 0x11223344 (r 0x44). One dispatch image_stores v0 = 0x7F into it. A second dispatch, with
;;;; the same T#, image_loads the texel into v6 and stores v6 into the V#'s buffer; the cached
;;;; texture keeps the first dispatch's store, so the test reads 0x7F, which the guest 0x44 could
;;;; not give. A third program image_load_mips, which this slice refuses.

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
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (at2 #x1100) (at3 #x1200)
           (blk 0) (w0 0) (sen 0) (size 0) (refused 0) (reason 0) (trans 0) (ok 0))
      (declare (type (simple-array u32 (16)) u)
               (type u32 at at2 at3 blk w0 sen size refused reason trans ok))
      ;; the V# (base 0x30000000, stride 4, 32 records); v0's value; the T# at s[8:15]: 1 x 1,
      ;; 8_8_8_8 uint, 2D, linear, R G B A in DST_SEL
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 2) 32
            (aref u 4) #x0000007F (aref u 5) 0
            (aref u 8) #x00300020 (aref u 9) #x10A00000 (aref u 10) 0
            (aref u 11) #x80000FAC (aref u 12) 0 (aref u 13) 0 (aref u 14) 0 (aref u 15) 0)
      (pm4c-w #x30002000 #x11223344)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      ;; 1: image_store v0 = 0x7F into the texel
      (pm4c-w at #x7E000204)           ; v_mov_b32 v0, s4
      (pm4c-w (+ at 4) #xF0200F00)     ; image_store v[0:3], v[4:5], s[8:15]
      (pm4c-w (+ at 8) #x00020004)     ; VADDR 4, VDATA 0, SRSRC 2
      (pm4c-w (+ at 12) #xBF810000)    ; s_endpgm
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (when (= blk #xFFFFFFFF)
        (host-write-string "FAIL: the image store dispatch was refused") (host-newline)
        (return-from main 1))
      ;; 2: image_load the texel the first dispatch wrote, and store its r
      (pm4c-w at2 #xF0000100)          ; image_load v6, v[4:5], s[8:15] (dmask r)
      (pm4c-w (+ at2 4) #x00020604)    ; VADDR 4, VDATA 6, SRSRC 2
      (pm4c-w (+ at2 8) #xE0700000)    ; buffer_store_dword v6, v0, s[0:3], 0
      (pm4c-w (+ at2 12) #x7F000600)   ; VADDR v0, VDATA v6, SOFFSET s127
      (pm4c-w (+ at2 16) #xBF810000)   ; s_endpgm
      (setq blk (pm4mtl:pm4mtl-compute p at2 u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (host-mtlp-get (present-upload-local p blk) 4)
              sen (host-mtlp-get (+ (present-upload-local p blk) 124) 4)
              size pm4mtl:*pm4mtl-cs-size*))
      (host-write-string "pm4 tex dword0=#x") (host-write-hex w0 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= w0 #x0000007F) (= sen #xAABBCCDD) (= size 128))
        (setq ok 1))
      ;; 3: image_load_mip is not this slice: the wider MIMG operation is refused by name
      (pm4c-w at3 #xF0040100)          ; image_load_mip v2, v[0:1], s[8:15]
      (pm4c-w (+ at3 4) #x00020200)
      (pm4c-w (+ at3 8) #xBF810000)
      (setq blk (pm4mtl:pm4mtl-compute p at3 u 1 1 1)
            refused (if (= blk #xFFFFFFFF) 1 0)
            reason pm4mtl:*pm4mtl-cs-reason*
            trans pm4mtl:*pm4mtl-refused*
            size pm4mtl:*pm4mtl-cs-size*)
      (host-write-string "pm4 tex refused=") (host-write-udec refused)
      (host-write-string " reason=") (host-write-udec reason)
      (host-write-string " translator=") (host-write-udec trans)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (= refused 1) (= reason 2) (= trans 8) (= size 0))
        (setq ok (+ ok 1)))
      (present-close)
      (unless (= ok 2)
        (host-write-string "FAIL: the image store, load or refusal is wrong") (host-newline)
        (return-from main 1))))
  0)
