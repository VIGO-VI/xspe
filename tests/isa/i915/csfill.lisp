;;;; csfill.lisp - the first compute kernel on gen 9: a fill of 32-bit words, written with euenc.lisp, run through gpgpu.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; What i9frame's fill does with MI_STORE_DATA_IMM, as a kernel: thread group g (one SIMD8 thread)
;;;; writes the value to words 8g .. 8g + 7 of a region of the data buffer, those below the count. The
;;;; CURBE (r1): dword 0 the region's offset in the data buffer, 1 the value, 2 the count. The store is an
;;;; untyped surface write of one channel, SIMD8, to the stateless binding table index 253 (A32 offsets
;;;; from the general state's base), on data port 1; the thread ends with a send to the thread spawner
;;;; from r127 (a copy of r0), as Mesa's executor does ([MESAINTEL] executor_macros.c, gen 9).
;;;;
;;;; The steps: 15 words, 512 x 512, 1280 x 720, each run only when the one before held its value, each
;;;; read back whole (and the word after it 0); then csflow.lisp's kernel of control flow (CSFLOW-STEP), its
;;;; lanes against the EU guest's model. Evaluated (the test i915_cs), the
;;;; reference kernel checks and prints the batch and runs no EU code; lowered (the target i915_csdev),
;;;; the device runs it.

(in-package :isa.i915)

(defconstant +csfill-desc+ #x04026EFD
  "untyped surface write: mlen 2 (the offsets, the data), rlen 0, message type 9, SIMD8 (2), channels G B A
   masked (Eh), binding table index 253 (stateless)")

(defun csfill-kernel ()
  "the fill kernel into *EU-CODE* -> its instructions"
  (let ((we (eu-ctl 0 0 1 0 0 0 0)) (ud (eu-type "ud")) (uw (eu-type "uw"))
        (v8 (eu-stride 8)) (w8 (eu-width 8)) (h1 (eu-stride 1)))
    ;; r2:uw = 0 1 ... 7; r3 = the lane; r4 = the group's first word (r0.1 * 8)
    (eu-alu 0 (eu-op "mov") 3 we (eu-opnd +eu-grf+ 2 0 uw 0 0 h1) (eu-imm (eu-type "v" t) #x76543210) 0)
    (eu-alu 1 (eu-op "mov") 3 we (eu-opnd +eu-grf+ 3 0 ud 0 0 h1) (eu-opnd +eu-grf+ 2 0 uw v8 w8 h1) 0)
    (eu-alu 2 (eu-op "shl") 0 we (eu-opnd +eu-grf+ 4 0 ud 0 0 h1) (eu-opnd +eu-grf+ 0 4 ud 0 0 0)
            (eu-imm (eu-type "ud" t) 3))
    (eu-alu 3 (eu-op "add") 3 we (eu-opnd +eu-grf+ 3 0 ud 0 0 h1) (eu-opnd +eu-grf+ 3 0 ud v8 w8 h1)
            (eu-opnd +eu-grf+ 4 0 ud 0 0 0))
    ;; f0.0: the word is below the count
    (eu-alu 4 (eu-op "cmp") 3 (eu-ctl 0 0 1 5 0 0 0) (eu-opnd +eu-arf+ 0 0 ud 0 0 h1)
            (eu-opnd +eu-grf+ 3 0 ud v8 w8 h1) (eu-opnd +eu-grf+ 1 8 ud 0 0 0))
    ;; r5 = the region's offset + 4 * word, r6 = the value
    (eu-alu 5 (eu-op "shl") 3 we (eu-opnd +eu-grf+ 5 0 ud 0 0 h1) (eu-opnd +eu-grf+ 3 0 ud v8 w8 h1)
            (eu-imm (eu-type "ud" t) 2))
    (eu-alu 6 (eu-op "add") 3 we (eu-opnd +eu-grf+ 5 0 ud 0 0 h1) (eu-opnd +eu-grf+ 5 0 ud v8 w8 h1)
            (eu-opnd +eu-grf+ 1 0 ud 0 0 0))
    (eu-alu 7 (eu-op "mov") 3 we (eu-opnd +eu-grf+ 6 0 ud 0 0 h1) (eu-opnd +eu-grf+ 1 4 ud 0 0 0) 0)
    (eu-send 8 3 (eu-ctl 1 0 1 0 0 0 0) +eu-sfid-dc1+ (eu-opnd +eu-arf+ 0 0 ud 0 0 0)
             (eu-opnd +eu-grf+ 5 0 ud 0 0 0) +csfill-desc+)
    ;; the end: r127 = r0, sent to the thread spawner with EOT
    (eu-alu 9 (eu-op "mov") 3 we (eu-opnd +eu-grf+ 127 0 ud 0 0 h1) (eu-opnd +eu-grf+ 0 0 ud v8 w8 h1) 0)
    (eu-send 10 3 (eu-ctl 0 0 1 0 0 0 1) +eu-sfid-ts+ (eu-opnd +eu-arf+ 0 0 ud 0 0 0)
             (eu-opnd +eu-grf+ 127 0 ud 0 0 0) #x02000010)
    11))

(defvar *csd* (make-i915-drm))
(declaim (type i915-drm *csd*) (type (simple-array u32 (8)) *csfill-curbe*))
(defvar *csfill-curbe* (make-array 8 :element-type 'u32 :initial-element 0))

(defun csfill-step (d n value)
  "N words of VALUE from the data buffer's word 16, run on the GPU, read back -> 1 when all hold it and the
   word after is 0"
  (declare (type i915-drm d) (type u32 n value))
  (let ((m (aref (drm-map d) 2)) (bad 0))
    (declare (type u32 bad))
    (dotimes (i (+ n 32)) (host-dev-map-write32 m (* 4 i) 0))
    (setf (aref *csfill-curbe* 0) 64 (aref *csfill-curbe* 1) value (aref *csfill-curbe* 2) n)
    (when (= (i915-cs-run d 0 1 2 (csfill-kernel) (floor (+ n 7) 8) *csfill-curbe* 0 #xFF) 0)
      (return-from csfill-step 0))
    (dotimes (i n) (unless (= (host-dev-map-read32 m (+ 64 (* 4 i))) value) (setq bad (+ bad 1))))
    (host-write-string "i915: compute fill of ")
    (host-write-udec n)
    (host-write-string " words: ")
    (host-write-udec bad)
    (host-write-string " wrong, the word after ")
    (host-write-hex (host-dev-map-read32 m (+ 64 (* 4 n))) 8)
    (host-write-string ", the word before ")
    (host-write-hex (host-dev-map-read32 m 60) 8)
    (host-newline)
    (if (and (= bad 0) (= (host-dev-map-read32 m (+ 64 (* 4 n))) 0) (= (host-dev-map-read32 m 60) 0)) 1 0)))

(defun csflow-step (d)
  "csflow.lisp's kernel, one SIMD16 thread of lanes 0 to 14, run on the GPU -> 1 when each lane's word is
   CSFLOW-WANT's and lane 15's 0"
  (declare (type i915-drm d))
  (let ((m (aref (drm-map d) 2)) (bad 0))
    (declare (type u32 bad))
    (dotimes (i 64) (host-dev-map-write32 m (* 4 i) 0))
    (when (= (i915-cs-run d 0 1 2 (csflow-kernel) 1 *csfill-curbe* 1 #x7FFF) 0)
      (return-from csflow-step 0))
    (dotimes (l 16)
      (let ((got (host-dev-map-read32 m (+ 64 (* 4 l)))) (want (if (= l 15) 0 (csflow-want l))))
        (declare (type u32 got want))
        (unless (= got want)
          (setq bad (+ bad 1))
          (host-write-string "i915: control flow, lane ")
          (host-write-udec l)
          (host-write-string ": ")
          (host-write-hex got 8)
          (host-write-string ", the EU guest's ")
          (host-write-hex want 8)
          (host-newline))))
    (host-write-string "i915: control flow (if, else, while, break) in SIMD16: ")
    (host-write-udec bad)
    (host-write-string " lanes unlike the EU guest's")
    (host-newline)
    (if (= bad 0) 1 0)))

(define-entry main "main" ()
  (let ((d *csd*))
    (when (and (= (i915-drm-open d) 1) (= (i915-drm-check-chip d) 1) (= (i915-drm-context d) 1)
               (= (i915-drm-alloc d #x10000) 0) (= (i915-drm-alloc d #x10000) 1)
               (= (i915-drm-alloc d #x1000000) 2))
      (host-write-string (if (and (= (csfill-step d 15 #xC0FFEE15) 1) (= (csfill-step d 262144 #x11223344) 1)
                                  (= (csfill-step d 921600 #xFF00FF00) 1) (= (csflow-step d) 1))
                             "i915: compute PASS" "i915: compute FAIL"))
      (host-newline))
    (i915-drm-close d)))
