;;;; check.lisp - what Program3D.upload refuses in an AGAL program, and what it reads from a good one.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The checks, their order and the numbers of the errors are those of [RUFFLE]
;;;; render/naga-agal/src/builder.rs and core/src/avm2/error.rs. The checks of the register numbers and of
;;;; the blocks are added here, with the numbers from the player's table of messages
;;;; (core/src/avm2/error_messages.rs).

(in-package :isa.agal)

(declaim (type u32 *agal-token* *agal-operand* *agal-value* *agal-stage* *agal-derives* *agal-kills*
              *agal-reads*))
(defparameter *agal-token* 0)           ; the number of the wrong token, from 1
(defparameter *agal-operand* 0)         ; the wrong source, 1 or 2, or 0 for the destination
(defparameter *agal-value* 0)           ; the opcode that does not exist
(defparameter *agal-stage* 0)           ; 0 a vertex program, 1 a fragment program
(defparameter *agal-derives* 0)         ; 1 if the program asks how a value changes from pixel to pixel
(defparameter *agal-kills* 0)           ; 1 if the program can drop a pixel
(defparameter *agal-reads* 0)           ; bit N: attribute N, or varying N of a fragment program, is read
(declaim (type (simple-array (unsigned-byte 32) (16)) *agal-samplers*))
;; for each sampler, 0 if no token uses it, #x2000 for the state of the context, or #x3000 with its filter,
;; mip and wrap (4 bits each, the filter highest)
(defparameter *agal-samplers* (make-array 16 :element-type '(unsigned-byte 32) :initial-element 0))

(defun agal-word (ea k)
  "word K of the token at EA"
  (declare (type u32 ea k))
  (mem-read 32 (+ ea (* 4 k)) :le))

(defun agal-check-dest (d)
  "the error of the destination D, or 0"
  (declare (type u32 d))
  (let ((n (ldb (byte 16 0) d)))
    (declare (type u32 n))
    (case (ldb (byte 4 24) d)
      (0 3651)
      (1 3652)
      (2 (if (< n 26) 0 3661))
      (3 (if (< n (if (= *agal-stage* 0) 1 4)) 0 3660))
      (4 (if (< n 10) 0 3657))
      (5 3649)
      (otherwise 3749))))

(defun agal-check-source (lo hi)
  "the error of the source with the low word LO and the high word HI, or 0"
  (declare (type u32 lo hi))
  (let ((n (ldb (byte 16 0) lo)) (type (ldb (byte 4 0) hi)))
    (declare (type u32 n type))
    ;; an indirect source reads the register of its index
    (when (and (= (if (= (ldb (byte 1 31) hi) 1) (ldb (byte 4 8) hi) type) (if (= *agal-stage* 0) 0 4)) (< n 16))
      (setq *agal-reads* (logior *agal-reads* (ash 1 n))))
    (cond ((= type 3) 3646)
          ((= type 5) 3638)
          ((> type 4) 3749)
          ((= (ldb (byte 1 31) hi) 1)
           (cond ((= *agal-stage* 1) 3639) ((/= type 1) 3640) (t 0)))
          (t (case type
               (0 (if (< n 8) 0 3658))
               (1 (if (< n 250) 0 3659))
               (2 (if (< n 26) 0 3661))
               (otherwise (if (< n 10) 0 3657)))))))

(defun agal-one-source (op)
  "1 if the instruction OP has one source; the word of the other one has no meaning"
  (declare (type u32 op))
  (case op
    ((0 5 8 9 #xA #xC #xD #xE #xF #x10 #x14 #x15 #x16 #x1A #x1B) 1)
    (otherwise 0)))

(defun agal-check-token (ea)
  "the error of the token at EA, or 0; the sampler of a good one goes to *AGAL-SAMPLERS*"
  (declare (type u32 ea))
  (let* ((op (agal-word ea 0)) (r 0) (block (b2i (<= #x1C op #x21))))
    (declare (type u32 op r block))
    (when (or (> op #x2D) (<= #x22 op #x26) (= op #x2B))
      (setq *agal-value* op)
      (return-from agal-check-token 3620))
    (when (or (= op #x1A) (= op #x1B)) (setq *agal-derives* 1))
    (when (= op #x27) (setq *agal-kills* 1))
    (setq *agal-operand* 0)
    (when (and (= block 0) (/= op #x27))
      (setq r (agal-check-dest (agal-word ea 1)))
      (when (/= r 0) (return-from agal-check-token r)))
    (when (or (= op #x20) (= op #x21)) (return-from agal-check-token 0))
    (setq *agal-operand* 1
          r (agal-check-source (agal-word ea 2) (agal-word ea 3)))
    (when (or (/= r 0) (= op #x27) (= (agal-one-source op) 1)) (return-from agal-check-token r))
    (setq *agal-operand* 2)
    (when (/= op #x28) (return-from agal-check-token (agal-check-source (agal-word ea 4) (agal-word ea 5))))
    (let ((n (ldb (byte 16 0) (agal-word ea 4))) (hi (agal-word ea 5)))
      (declare (type u32 n hi))
      (when (> n 15) (return-from agal-check-token 3656))
      (if (/= (logand (ash hi -16) 4) 0)
          (setf (aref *agal-samplers* n) (logior (aref *agal-samplers* n) #x2000))
          (let ((s (logior #x3000 (ash hi -20))))
            (declare (type u32 s))
            (when (and (/= (logand (aref *agal-samplers* n) #x1000) 0) (/= (aref *agal-samplers* n) s))
              (return-from agal-check-token 3696))
            (setf (aref *agal-samplers* n) s))))
    0))

(defun agal-check (ea len)
  "check the program of LEN bytes at EA -> 0, or the number of the error with *AGAL-TOKEN* and the others"
  (declare (type u32 ea len))
  (setq *agal-token* 0 *agal-operand* 0 *agal-value* 0 *agal-stage* 1 *agal-derives* 0
        *agal-kills* 0 *agal-reads* 0)
  (dotimes (i 16) (setf (aref *agal-samplers* i) 0))
  (when (= len 0) (return-from agal-check 3615))
  (when (or (< len +agal-head+) (/= (mem-read 8 ea) #xA0) (/= (mem-read 8 (+ ea 5)) #xA1))
    (return-from agal-check 3612))
  (let ((v (mem-read 32 (+ ea 1) :le)) (n (floor (- len +agal-head+) +agal-token+)) (r 0) (clash 0) (open 0))
    (declare (type u32 v n r clash open))
    ;; the player names a program that is too short here also
    (when (or (= v 0) (> v 2) (> (mem-read 8 (+ ea 6)) 1)) (return-from agal-check 3615))
    (setq *agal-stage* (mem-read 8 (+ ea 6)))
    (dotimes (i n)
      (let ((e (+ ea +agal-head+ (* i +agal-token+))))
        (declare (type u32 e))
        (setq *agal-token* (+ i 1)
              r (agal-check-token e))
        (case (agal-word e 0)
          ((#x1C #x1D #x1E #x1F) (setq open (+ open 1)))
          (#x21 (when (and (= open 0) (= r 0)) (setq r 3623))
           (when (> open 0) (setq open (- open 1)))))
        ;; two uses of a sampler are compared after all tokens are read
        (cond ((= r 3696) (when (= clash 0) (setq clash (+ i 1))))
              ((/= r 0) (return-from agal-check r)))))
    (when (/= (* n +agal-token+) (- len +agal-head+)) (return-from agal-check 3612))
    (when (/= open 0) (return-from agal-check 3739))
    (when (/= clash 0)
      (setq *agal-token* clash)
      (return-from agal-check 3696))
    0))
