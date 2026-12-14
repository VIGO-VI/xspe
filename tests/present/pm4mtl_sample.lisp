;;;; pm4mtl_sample.lisp - GCN image samples and the sampler cache through Metal.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The T# at user SGPRs 8..15 describes a 1 x 1 8_8_8_8 unorm image at 0x30002000, whose texel is
;;;; 0xFFFFFFFF (r 1.0); the S# at user 4..7 is zero (nearest filtering, repeat address mode: a
;;;; 1 x 1 at (0,0) reads the same texel either way). The kernel image_samples it at (0,0) into a
;;;; VGPR and stores it into the V#'s buffer; the test reads the bits of 1.0, 0x3F800000.
;;;;
;;;; Every sample form the translator covers is dispatched: image_sample, _cl, _l (level after the
;;;; coordinates), _b and _b_cl (bias before them) and _lz. The sampler is cached by its S# across
;;;; dispatches, retired when the S# changes, and the retired one is released when the presenter
;;;; closes; image_sample_d (derivatives) is still refused by name.

(in-package :present)

(defun pm4c-w (at v)
  (declare (type u32 at v))
  (mem-write 32 at v :le)
  nil)

(defun pm4c-mimg (at op vdata)
  "a MIMG sample instruction at AT: OP, DMASK r, VADDR 4, VDATA, SRSRC 2 (s[8:15]), SSAMP 1 (s[4:7])"
  (declare (type u32 at op vdata))
  (pm4c-w at (logior (ash 60 26) (ash op 18) (ash 1 8)))
  (pm4c-w (+ at 4) (logior 4 (ash vdata 8) (ash 2 16) (ash 1 21))))

(defun pm4c-store7 (at)
  "buffer_store_dword v7, v0, s[0:3], 0 at AT"
  (declare (type u32 at))
  (pm4c-w at #xE0700000)
  (pm4c-w (+ at 4) #x7F000700))

(defun pm4c-end (at)
  "s_endpgm at AT"
  (declare (type u32 at))
  (pm4c-w at #xBF810000))

(defun pm4c-get (blk off)
  "the V#'s dword at byte offset OFF: guest memory when imported in place, else the upload copy"
  (declare (type u32 blk off))
  (if (= pm4mtl:*pm4mtl-cs-imported* 1)
      (mem-read 32 (wrap 32 (+ #x30000000 off)) :le)
      (host-mtlp-get (+ (present-upload-local *present* blk) off) 4)))

(defun pm4c-try (p u at op)
  "dispatch a sample of OP at AT and 1 when the stored dword reads 1.0, else 0"
  (declare (type present p) (type (simple-array u32 (16)) u) (type u32 at op))
  (let ((blk 0))
    (declare (type u32 blk))
    (pm4c-mimg at op 7)
    (pm4c-store7 (+ at 8))
    (pm4c-end (+ at 16))
    (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
    (present-flush p)
    (if (and (/= blk #xFFFFFFFF) (= (pm4c-get blk 0) #x3F800000))
        1 0)))

(defvar *pm4c-user* (make-array 16 :element-type 'u32 :initial-element 0))

(define-entry main "main" ()
  (let ((rc (present-open 64 64 2)))
    (declare (type s32 rc))
    (when (< rc 0)
      (host-write-string "FAIL: present-open") (host-newline)
      (return-from main 1))
    (let* ((p *present*) (u *pm4c-user*) (at #x1000) (at2 #x1100)
           (blk 0) (w0 0) (sen 0) (size 0) (refused 0) (reason 0) (trans 0) (ok 0)
           (widen 0) (made 0) (hits 0) (retired 0) (freed 0) (released 0))
      (declare (type (simple-array u32 (16)) u)
               (type u32 at at2 blk w0 sen size refused reason trans ok widen made hits retired
                     freed released))
      ;; the V# (base 0x30000000, stride 4, 32 records); the S# at s[4:7] zero; the T# at s[8:15]:
      ;; 1 x 1, 8_8_8_8 unorm, 2D, linear, R G B A in DST_SEL
      (setf (aref u 0) #x30000000 (aref u 1) (ash 4 16) (aref u 2) 32
            (aref u 4) 0 (aref u 5) 0 (aref u 6) 0 (aref u 7) 0
            (aref u 8) #x00300020 (aref u 9) #x00A00000 (aref u 10) 0
            (aref u 11) #x80000FAC (aref u 12) 0 (aref u 13) 0 (aref u 14) 0 (aref u 15) 0)
      (pm4c-w #x30002000 #xFFFFFFFF)
      (pm4c-w (+ #x30000000 124) #xAABBCCDD)
      ;; 1. image_sample v6, v[4:5], s[8:15], s[4:7] (dmask r), then store v6
      (pm4c-mimg at 32 6)
      (pm4c-w (+ at 8) #xE0700000)     ; buffer_store_dword v6, v0, s[0:3], 0
      (pm4c-w (+ at 12) #x7F000600)
      (pm4c-end (+ at 16))
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (pm4c-get blk 0)
              sen (pm4c-get blk 124)
              size pm4mtl:*pm4mtl-cs-size*))
      (host-write-string "pm4 sample dword0=#x") (host-write-hex w0 8)
      (host-write-string " sentinel=#x") (host-write-hex sen 8)
      (host-write-string " range=") (host-write-udec size)
      (host-newline)
      (when (and (/= blk #xFFFFFFFF) (= w0 #x3F800000) (= sen #xAABBCCDD) (= size 128))
        (setq ok 1))
      (setq made pm4mtl:*pm4mtl-cs-samp-made*
            hits pm4mtl:*pm4mtl-cs-samp-hits*)
      (host-write-string "pm4 sample cache made=") (host-write-udec made)
      (host-write-string " hits=") (host-write-udec hits)
      (host-newline)
      (when (and (= made 1) (= hits 0)) (setq ok (+ ok 1)))
      ;; 2. the wider sample forms, each from the same T# and S# (the sampler is a cache hit)
      ;; image_sample_l (36), _b (37), _b_cl (38), _lz (39) and _cl (33)
      (setq widen (+ (pm4c-try p u at 36) (pm4c-try p u at 37) (pm4c-try p u at 38)
                     (pm4c-try p u at 39) (pm4c-try p u at 33)))
      (host-write-string "pm4 sample widened=") (host-write-udec widen)
      (host-write-string " made=") (host-write-udec pm4mtl:*pm4mtl-cs-samp-made*)
      (host-write-string " hits=") (host-write-udec pm4mtl:*pm4mtl-cs-samp-hits*)
      (host-newline)
      (when (and (= widen 5) (= pm4mtl:*pm4mtl-cs-samp-made* 1) (= pm4mtl:*pm4mtl-cs-samp-hits* 5))
        (setq ok (+ ok 1)))
      ;; 3. a changed S# (address mode 1) makes another sampler and retires the first
      (setf (aref u 4) 1)
      (pm4c-mimg at 32 7)
      (pm4c-store7 (+ at 8))
      (pm4c-end (+ at 16))
      (setq blk (pm4mtl:pm4mtl-compute p at u 1 1 1))
      (present-flush p)
      (unless (= blk #xFFFFFFFF)
        (setq w0 (pm4c-get blk 0)))
      (setq made pm4mtl:*pm4mtl-cs-samp-made*
            hits pm4mtl:*pm4mtl-cs-samp-hits*
            retired pm4mtl:*pm4mtl-cs-samp-retired*)
      (host-write-string "pm4 sample rekey dword0=#x") (host-write-hex w0 8)
      (host-write-string " made=") (host-write-udec made)
      (host-write-string " hits=") (host-write-udec hits)
      (host-write-string " retired=") (host-write-udec retired)
      (host-newline)
      (when (and (= w0 #x3F800000) (= made 2) (= hits 5) (= retired 1))
        (setq ok (+ ok 1)))
      ;; 4. image_sample_d (user derivatives) is not this slice: refused by name
      (pm4c-mimg at2 34 6)
      (pm4c-end (+ at2 8))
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
      ;; the retired sampler and the cached one are both released by the close
      (setq freed pm4mtl:*pm4mtl-cs-samp-freed*
            released (pr-retired-released p))
      (host-write-string "pm4 sample close freed=") (host-write-udec freed)
      (host-write-string " retired-released=") (host-write-udec released)
      (host-newline)
      (when (and (= freed 1) (= released 1))
        (setq ok (+ ok 1)))
      (unless (= ok 6)
        (host-write-string "FAIL: a sample form, the sampler cache or its retirement is wrong")
        (host-newline)
        (return-from main 1))))
  0)
