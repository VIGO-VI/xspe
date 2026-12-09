;;;; sem.lisp - the CDC 1604's instructions: every model's semantics from [C1604RM] chapter 2.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The manual's words are quoted where a case is not plain. Arithmetic is
;;;; one's complement: the 48-bit adder is subtractive (A + B is A minus the
;;;; complement of B), so -0 + -0 is -0 and -0 - +0 is -0 (2-18). The
;;;; floating point instructions are refused (+refused-float+): their
;;;; rounding and the format's edges are not read yet (README.md).

(in-package :isa.cdc48)

;;; ---- data transmission (2-11 to 2-13) ---------------------------------------------

(defc48 lda (with-m (mm) (set-ar (word mm))))
(defc48 lac (with-m (mm) (set-ar (logxor (word mm) (ones 48)))))
(defc48 ldq (with-m (mm) (set-qr (word mm))))
(defc48 lqc (with-m (mm) (set-qr (logxor (word mm) (ones 48)))))
(defc48 sta (with-m (mm) (set-word mm (ar))))
(defc48 stq (with-m (mm) (set-word mm (qr))))

;; "Relative address modification does not take place during LIU, LIL, SIU
;; or SIL instructions. Indirect addressing will occur if b=7. A b=0
;; condition effects a pass" (2-11); SIU, SIL with b = 0 clear the address
(defmacro upper-addr (w) `(ldb (byte 15 24) ,w))
(defmacro lower-addr (w) `(ldb (byte 15 0) ,w))
(defmacro with-upper (w v) `(logior (logand ,w (lognot (ash #o77777 24))) (ash (wrap 15 ,v) 24)))
(defmacro with-lower (w v) `(logior (logand ,w (lognot #o77777)) (wrap 15 ,v)))

(defc48 liu (with-indirect (bb mx) (when (and (>= bb 1) (<= bb 6)) (set-br bb (upper-addr (word mx))))))
(defc48 lil (with-indirect (bb mx) (when (and (>= bb 1) (<= bb 6)) (set-br bb (lower-addr (word mx))))))
(defc48 siu (with-indirect (bb mx) (set-word mx (with-upper (word mx) (if (<= bb 6) (br bb) 0)))))
(defc48 sil (with-indirect (bb mx) (set-word mx (with-lower (word mx) (if (<= bb 6) (br bb) 0)))))

;;; ---- shifting (2-14, 2-15) --------------------------------------------------------
;;;
;;; K = k + (Bb). "If the modified shift count, K, is greater than 127, a
;;; fault indicator is set. Regardless of the magnitude of count, however,
;;; the required number of shifts is executed." Right shifts extend the
;;; sign, left shifts are circular.

(defmacro with-k ((kk) &body body)
  `(with-m (,kk)
     (when (> ,kk 127) (fault +fault-shift+))
     ,@body))

(defmacro sra48 (v k) `(if (>= ,k 47) (if (neg48-p ,v) (ones 48) 0) (wrap 48 (ash (sext 48 ,v) (- ,k)))))
(defmacro rot (n v k)
  (let ((x (gensym "V")) (s (gensym "S")))
    `(let* ((,x ,v) (,s (mod ,k ,n)))
       (wrap ,n (logior (ash ,x ,s) (ash ,x (- ,s ,n)))))))

(defc48 ars (with-k (kk) (set-ar (sra48 (ar) kk))))
(defc48 qrs (with-k (kk) (set-qr (sra48 (qr) kk))))
(defc48 lrs
  (with-k (kk)
    (let* ((aq (logior (ash (the (unsigned-byte 128) (ar)) 48) (qr)))
           (r (if (>= kk 95)
                  (if (neg48-p (ar)) (ones 96) 0)
                  (wrap 96 (ash (sext 96 aq) (- kk))))))
      (declare (type (unsigned-byte 128) aq r))
      (set-ar (ldb (byte 48 48) r))
      (set-qr (ldb (byte 48 0) r)))))
(defc48 als (with-k (kk) (set-ar (rot 48 (ar) kk))))
(defc48 qls (with-k (kk) (set-qr (rot 48 (qr) kk))))
(defc48 lls
  (with-k (kk)
    (let* ((aq (logior (ash (the (unsigned-byte 128) (ar)) 48) (qr)))
           (r (rot 96 aq kk)))
      (declare (type (unsigned-byte 128) aq r))
      (set-ar (ldb (byte 48 48) r))
      (set-qr (ldb (byte 48 0) r)))))

;;; ---- no address (2-26, 2-27) ------------------------------------------------------
;;;
;;; ENQ, ENA, INA: Y = y + (Bb), 15 bits, "its highest order bit is
;;; extended in the remaining 33 bits". ENI, INI: no modification, b = 0 a
;;; pass, b = 7 indirect; the increase by the one's complement adder
;;; *(unverified: [C1604RM] names the R register's counting for ISK and IJP
;;; only)*.

(defc48 enq (with-m (yy) (set-qr (sx48 yy))))
(defc48 ena (with-m (yy) (set-ar (sx48 yy))))
(defc48 ina
  (with-m (yy)
    (let* ((x (sx48 yy)) (s (oc-add 48 (ar) x)))
      (when (add-overflow-p (ar) x s) (fault +fault-overflow+))
      (set-ar s))))
(defc48 eni (with-indirect (bb yy) (when (and (>= bb 1) (<= bb 6)) (set-br bb yy))))
(defc48 ini (with-indirect (bb yy) (when (and (>= bb 1) (<= bb 6)) (set-br bb (oc-add 15 (br bb) yy)))))

;;; ---- fixed point arithmetic (2-18 to 2-21) ----------------------------------------

(defmacro add-a (x)
  (let ((v (gensym "X")) (s (gensym "S")))
    `(let* ((,v ,x) (,s (oc-add 48 (ar) ,v)))
       (when (add-overflow-p (ar) ,v ,s) (fault +fault-overflow+))
       (set-ar ,s))))
(defmacro sub-a (x) `(add-a (logxor ,x (ones 48))))

(defc48 add (with-m (mm) (add-a (word mm))))
(defc48 sub (with-m (mm) (sub-a (word mm))))

;; magnitude and sign of a 48-bit one's complement word
(defmacro mag48 (v) `(if (neg48-p ,v) (logxor ,v (ones 48)) ,v))

;; MUI: "The multiplier must be loaded into A ... The product is contained
;; in QA as a 96-bit quantity ... the binary point is assumed to be at the
;; lower order (right hand) end of the A register": Q the upper half.
;; MUF: the operands fractions, the product in AQ with the binary point
;; right of A's sign: the 94-bit product of the magnitudes one place up
;; *(unverified: the placing from the multiply count, 47 for MUF)*.
(defc48 mui
  (with-m (mm)
    (let* ((x (word mm)) (neg (logxor (bit-at x 47) (bit-at (ar) 47)))
           (p (* (the (unsigned-byte 128) (mag48 (ar))) (mag48 x)))
           (r (if (= neg 1) (logxor p (ones 96)) p)))
      (declare (type (unsigned-byte 128) p r))
      (set-qr (ldb (byte 48 48) r))
      (set-ar (ldb (byte 48 0) r)))))
(defc48 muf
  (with-m (mm)
    (let* ((x (word mm)) (neg (logxor (bit-at x 47) (bit-at (ar) 47)))
           (p (ash (* (the (unsigned-byte 128) (mag48 (ar))) (mag48 x)) 1))
           (r (if (= neg 1) (logxor p (ones 96)) p)))
      (declare (type (unsigned-byte 128) p r))
      (set-ar (ldb (byte 48 48) r))
      (set-qr (ldb (byte 48 0) r)))))

;; DVI: the 96-bit dividend in QA (Q upper), the quotient to A, the
;; remainder to Q, "Remainder and dividend have the same sign"; a quotient
;; past 2^47 - 1 is a divide fault, the registers kept *(unverified: what
;; the registers hold after the fault)*. DVF: the dividend in AQ (A upper),
;; fractions: the quotient of the magnitudes D / (2 |M|), the remainder in
;; the dividend's units halved *(unverified)*.
(defmacro divide (hi lo frac)
  `(with-m (mm)
     (let* ((x (word mm))
            (d (logior (ash (the (unsigned-byte 128) ,hi) 48) ,lo))
            (dneg (bit-at ,hi 47))
            (dm (if (= dneg 1) (logxor d (ones 96)) d))
            (xm (mag48 x))
            (dv ,(if frac `(ash (the (unsigned-byte 128) xm) 1) 'xm)))
       (declare (type (unsigned-byte 128) d dm dv))
       (if (or (= xm 0) (>= (floor dm dv) (ash 1 47)))
           (fault +fault-divide+)
           (let* ((qt (floor dm dv)) (rm (- dm (* qt dv)))
                  (rm ,(if frac '(ash rm -1) 'rm))
                  (qneg (logxor dneg (bit-at x 47))))
             (declare (type (unsigned-byte 128) qt rm))
             (set-ar (if (= qneg 1) (logxor qt (ones 48)) qt))
             (set-qr (if (= dneg 1) (logxor (wrap 48 rm) (ones 48)) rm)))))))

(defc48 dvi (divide (qr) (ar) nil))
(defc48 dvf (divide (ar) (qr) t))

;;; ---- floating point and scaling (2-22 to 2-25) -------------------------------------

(defc48 fad (refuse +refused-float+))
(defc48 fsb (refuse +refused-float+))
(defc48 fmu (refuse +refused-float+))
(defc48 fdv (refuse +refused-float+))

;; SCA, SCQ: "Shifts A left circularly until the most significant digit is
;; to the right of the sign bit or until k = 0 ... Upon termination the
;; count (scale factor) is entered in the designated index register";
;; "If b = 0, scaling is executed but the scale factor is lost"; the shift
;; fault indicator is not touched
(defc48 sca
  (with-indirect (bb kk)
    (let ((v (ar)) (n 0))
      (declare (type (unsigned-byte 64) v) (type (unsigned-byte 32) n))
      (loop
        (when (or (>= n kk) (/= (bit-at v 46) (bit-at v 47))) (return))
        (setq v (rot 48 v 1) n (+ n 1)))
      (set-ar v)
      (when (and (>= bb 1) (<= bb 6)) (set-br bb n)))))
(defc48 scq
  (with-indirect (bb kk)
    (let ((v (logior (ash (the (unsigned-byte 128) (ar)) 48) (qr))) (n 0))
      (declare (type (unsigned-byte 128) v) (type (unsigned-byte 32) n))
      (loop
        (when (or (>= n kk) (/= (ldb (byte 1 94) v) (ldb (byte 1 95) v))) (return))
        (setq v (rot 96 v 1) n (+ n 1)))
      (set-ar (ldb (byte 48 48) v))
      (set-qr (ldb (byte 48 0) v))
      (when (and (>= bb 1) (<= bb 6)) (set-br bb n)))))

;;; ---- jumps and stops (2-28 to 2-32) ------------------------------------------------
;;;
;;; AJP, QJP: j (the b field) 0 zero, 1 not zero, 2 plus, 3 minus; 4-7 the
;;; same as return jumps. "When (A) is negative zero ... negative zero is
;;; recognized as" zero for 0 and 1, and is minus for 2 and 3
;;; *(unverified: the page's rest is not legible; -0 taken as zero and
;;; negative)*. SLJ: j 0 always, 1-3 if jump key j is set; 4-7 the same as
;;; return jumps. SLS: j 0 always stops, 1-3 if stop key j is set; the run
;;; goes on at m (4-7: a return jump to m) when the machine restarts it.

(defmacro cond-holds (v j)
  `(let ((c (logand ,j 3)))
     (cond ((= c 0) (zero48-p ,v))
           ((= c 1) (not (zero48-p ,v)))
           ((= c 2) (not (neg48-p ,v)))
           (t (neg48-p ,v)))))

(defmacro cond-jump (v)
  `(when (cond-holds ,v b)
     (if (>= b 4) (return-jump m) (jump m))))

(defc48 ajp (cond-jump (ar)))
(defc48 qjp (cond-jump (qr)))
(defmacro key-set (j) `(or (= (logand ,j 3) 0) (= (bit-at (cdc48-keys cpu) (- (logand ,j 3) 1)) 1)))
(defc48 slj (when (key-set b) (if (>= b 4) (return-jump m) (jump m))))
(defc48 sls
  (if (>= b 4) (return-jump m) (jump m))
  (when (or (= (logand b 3) 0) (= (bit-at (cdc48-keys cpu) (+ 2 (logand b 3))) 1))
    (setf (cdc48-stop cpu) +stop-sls+)))

;;; ---- address modification (2-16, 2-17) ---------------------------------------------

(defc48 sau (with-m (mm) (set-word mm (with-upper (word mm) (ar)))))
(defc48 sal (with-m (mm) (set-word mm (with-lower (word mm) (ar)))))

;; ISK: "Compares (Bb) with y. If the two quantities are equal, Bb is cleared
;; and a full exit is performed. If the quantities are unequal, (Bb) is
;; increased one count ... and a half exit is performed ... If b = 0 and
;; y /= 0, a half exit is taken. If b = 0 and y = 0, a full exit is taken"
;; (the R register counts as two's complement, through -0)
(defc48 isk
  (with-indirect (bb yy)
    (let ((x (if (<= bb 6) (br bb) 0)))
      (if (= x yy)
          (progn (when (and (>= bb 1) (<= bb 6)) (set-br bb 0)) (full-exit))
          (progn (when (and (>= bb 1) (<= bb 6)) (set-br bb (+ x 1))) (half-exit))))))
;; IJP: "If this quantity is not zero, the quantity is reduced one count and
;; a jump is executed to program step m"
(defc48 ijp
  (with-indirect (bb mx)
    (when (and (>= bb 1) (<= bb 6) (/= (br bb) 0))
      (set-br bb (- (br bb) 1))
      (jump mx))))

;;; ---- storage test (2-33) -----------------------------------------------------------

(defc48 ssk (with-m (mm) (if (neg48-p (word mm)) (full-exit) (half-exit))))
(defc48 ssh
  (with-m (mm)
    (let ((w (word mm)))
      (set-word mm (rot 48 w 1))
      (if (neg48-p w) (full-exit) (half-exit)))))

;;; ---- logical (2-34 to 2-36) --------------------------------------------------------

(defc48 sst (with-m (mm) (set-ar (logior (ar) (word mm)))))
(defc48 scl (with-m (mm) (set-ar (logand (ar) (logxor (word mm) (ones 48))))))
(defc48 scm (with-m (mm) (set-ar (logxor (ar) (word mm)))))
(defc48 ssu (with-m (mm) (set-ar (logior (logand (ar) (logxor (qr) (ones 48))) (logand (word mm) (qr))))))
(defc48 ldl (with-m (mm) (set-ar (logand (qr) (word mm)))))
(defc48 adl (with-m (mm) (add-a (logand (qr) (word mm)))))
(defc48 sbl (with-m (mm) (sub-a (logand (qr) (word mm)))))
(defc48 stl (with-m (mm) (set-word mm (logand (qr) (ar)))))

;;; ---- storage search (2-37, 2-38) ---------------------------------------------------
;;;
;;; Bb items from m, the last first: Bb counts down; found, a full exit
;;; with Bb its index; none, a half exit. "When EQS is used as a lower
;;; instruction, the next instruction will always be executed when the
;;; search terminates." Equality takes +0 and -0 as one; the threshold
;;; takes +0 greater than -0.

;; a one's complement word as an ordered integer: -0 just below +0
(defmacro ord48 (v) `(if (neg48-p ,v) (- -1 (* 2 (logxor ,v (ones 48)))) (* 2 ,v)))

(defmacro search (test)
  `(with-indirect (bb mx)
     (let ((found nil))
       (when (and (>= bb 1) (<= bb 6))
         (loop
           (when (= (br bb) 0) (return))
           (set-br bb (- (br bb) 1))
           (let ((x (word (+ mx (br bb)))))
             (declare (ignorable x))
             (when ,test (setq found t) (return)))))
       (if (or found (lower-p)) (full-exit) (half-exit)))))

(defmacro oc-equal (x y) `(or (= ,x ,y) (and (zero48-p ,x) (zero48-p ,y))))
(defc48 eqs (search (oc-equal x (ar))))
(defc48 ths (search (> (ord48 x) (ord48 (ar)))))
(defc48 meq (search (oc-equal (logand x (qr)) (ar))))
(defc48 mth (search (> (ord48 (logand x (qr))) (ord48 (ar)))))

;;; ---- replace (2-39, 2-40) ----------------------------------------------------------

(defc48 rad (with-m (mm) (add-a (word mm)) (set-word mm (ar))))
(defc48 rsb
  (with-m (mm)
    (let* ((w (word mm)) (s (oc-sub 48 w (ar))))
      (when (add-overflow-p w (logxor (ar) (ones 48)) s) (fault +fault-overflow+))
      (set-ar s)
      (set-word mm s))))
(defc48 rao (with-m (mm) (set-ar (oc-add 48 (word mm) 1)) (set-word mm (ar))))
(defc48 rso (with-m (mm) (set-ar (oc-sub 48 (word mm) 1)) (set-word mm (ar))))

;;; ---- transfers and external functions (2-41, chapter 3) ----------------------------
;;;
;;; INT and OUT move Bb words from m, the last first, through the selected
;;; equipment (io.lisp's CDC48-TRANSFER). EXF's b is its kind, not an index
;;; (no indirect addressing): EXF 0 selects, EXF 7 senses, EXF
;;; 1-6 starts buffer channel j. The internal codes ([C1604RM] 3-13, 3-14):
;;; select 00070 clears the arithmetic faults; sense 001x0 exits on a fault
;;; (x 1 divide, 2 shift, 3 overflow, 4 exponent), 001x1 on its absence,
;;; 000c0 on channel c active, 000c1 on it inactive.

(defc48 int (with-indirect (bb mx) (when (= (cdc48-transfer cpu 8 mx (br bb)) 0) (done))))
(defc48 out (with-indirect (bb mx) (when (= (cdc48-transfer cpu 9 mx (br bb)) 0) (done))))
(defc48 exf
  (let ((bb b) (mx m))
    (cond ((= bb 0)
           (if (= mx #o70)
               (setf (cdc48-fault cpu) 0)
               (cdc48-exf-select cpu mx)))
          ((= bb 7)
           (let ((hit (cond ((and (>= mx #o110) (<= mx #o141) (= (logand mx 6) 0))
                             (let* ((x (ldb (byte 3 3) mx))
                                    (f (cond ((= x 1) +fault-divide+) ((= x 2) +fault-shift+)
                                             ((= x 3) +fault-overflow+) (t +fault-exponent+)))
                                    (set (/= (logand (cdc48-fault cpu) f) 0)))
                               (if (= (logand mx 1) 0) set (not set))))
                            ((and (< mx #o100) (>= (ldb (byte 3 3) mx) 1) (<= (ldb (byte 3 3) mx) 6) (<= (logand mx 7) 1))
                             (let ((act (= (cdc48-channel-active cpu (ldb (byte 3 3) mx)) 1)))
                               (if (= (logand mx 1) 0) act (not act))))
                            (t (= (cdc48-exf-sense cpu mx) 1)))))
             (if hit (full-exit) (half-exit))))
          (t (when (= (cdc48-transfer cpu bb mx 0) 0) (done))))))

;;; ---- the fault codes ([C1604RM] 2-1: "A 00 or 77 code is interpreted as a
;;; fault which stops computer operation") ------------------------------------------

(defc48 fault0 (setf (cdc48-stop cpu) +stop-fault+) (branch-to (insn-pc)))
(defc48 fault77 (setf (cdc48-stop cpu) +stop-fault+) (branch-to (insn-pc)))
