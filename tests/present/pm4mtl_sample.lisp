;;;; pm4mtl_sample.lisp - a GCN image_sample through Metal, with its S# sampler.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The T# at user SGPRs 8..15 describes a 1 x 1 8_8_8_8 unorm image at 0x30002000, whose texel is
;;;; 0xFFFFFFFF (r 1.0); the S# at user 4..7 is zero (nearest filtering, repeat address mode: a
;;;; 1 x 1 at (0,0) reads the same texel either way). The kernel image_samples it
;;;; at (0,0) into v6 and stores v6 into the V#'s buffer; the test reads the bits of 1.0,
;;;; 0x3F800000. A second program image_sample_l is refused by name.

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
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (at2 #x1100)
           (blk 0) (w0 0) (sen 0) (size 0) (refused 0) (reason 0) (trans 0) (ok 0))
      (declare (type (simple-array u32 (16)) u)
               (type u32 at at2 blk w0 sen size refused reason trans ok))
      ;; the V# (base 0x30000000, stride 4, 32 records); the S# at s[4:7] zero; the T# at s[8:15]:
      ;; 1 x 1, 8_8_8_8 unorm, 2D, linear, R G B A in DST_SEL
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 2) 32
            (aref u 4) 0 (aref u 5) 0 (aref u 6) 0 (aref u 7) 0
            (aref u 8) #x00300020 (aref u 9) #x00A00000 (aref u 10) 0
            (aref u 11) #x80000FAC (aref u 12) 0 (aref u 13) 0 (aref u 14) 0 (aref u 15) 0)
      (pm4c-w #x30002000 #xFFFFFFFF)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      (pm4c-w at #xF0800100)           ; image_sample v6, v[4:5], s[8:15], s[4:7] (dmask r)
      (pm4c-w (+ at 4) #x00220604)     ; VADDR 4, VDATA 6, SRSRC 2, SSAMP 1
      (pm4c-w (+ at 8) #xE0700000)     ; buffer_store_dword v6, v0, s[0:3], 0
      (pm4c-w (+ at 12) #x7F000600)    ; VADDR v0, VDATA v6, SOFFSET s127
      (pm4c-w (+ at 16) #xBF810000)    ; s_endpgm
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (host-mtlp-get (present-upload-local p blk) 4)
              sen (host-mtlp-get (+ (present-upload-local p blk) 124) 4)
              size pm4mtl:*pm4mtl-cs-size*))
      (host-write-string "pm4 sample dword0=#x") (host-write-hex w0 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= w0 #x3F800000) (= sen #xAABBCCDD) (= size 128))
        (setq ok 1))
      ;; image_sample_l is not this slice: the wider sample operation is refused by name
      (pm4c-w at2 #xF0900100)          ; image_sample_l v6, v[4:5], s[8:15], s[4:7]
      (pm4c-w (+ at2 4) #x00220604)
      (pm4c-w (+ at2 8) #xBF810000)
      (setq blk (pm4mtl:pm4mtl-compute p at2 u 1 1 1)
            refused (if (= blk #xFFFFFFFF) 1 0)
            reason pm4mtl:*pm4mtl-cs-reason*
            trans pm4mtl:*pm4mtl-refused*
            size pm4mtl:*pm4mtl-cs-size*)
      (host-write-string "pm4 sample refused=") (host-write-udec refused)
      (host-write-string " reason=") (host-write-udec reason)
      (host-write-string " translator=") (host-write-udec trans)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (= refused 1) (= reason 2) (= trans 8) (= size 0))
        (setq ok (+ ok 1)))
      (present-close)
      (unless (= ok 2)
        (host-write-string "FAIL: the image sample or its refusal is wrong") (host-newline)
        (return-from main 1))))
  0)
