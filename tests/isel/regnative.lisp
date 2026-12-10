;;;; regnative.lisp - the light region tests as ctil runs them, against their Lisp, and their checks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. The tests as ctil runs them, the C it lowered from src/isel/regcore.lisp (docs/ctil.md,
;;;;    "Engines"), against the same engine evaluated as Lisp (%NATIVES off): the same random pairs of
;;;;    regions both ways, in spaces of 2^3 to 2^64 bytes, and every answer compared (alias, delta,
;;;;    contains).
;;;; 2. Each answer against every input that the facts allow (what was tests/ctil/region_test.c):
;;;;    random regions in spaces of 2^3 to 2^6 bytes; for each pair, every start that the facts allow
;;;;    (for one base, every value of the base). A disjoint pair has no byte in common at each of
;;;;    them, an overlap pair one byte or more; the delta and contains answers likewise.
;;;; 3. The cases that each test must decide, also at 64 bits.

(in-package :isel)
(setq *print-pretty* nil)
#-ctil (defun %natives (on) (declare (ignore on)) t)

(defvar *rn-seed* 1)
(defun rn-rnd (n) (setq *rn-seed* (mod (+ (* *rn-seed* 1103515245) 12345) 2147483648)) (mod (ash *rn-seed* -8) n))
(defun rn-big (m) (logand m (logior (ash (rn-rnd 65536) 48) (ash (rn-rnd 65536) 32) (ash (rn-rnd 65536) 16) (rn-rnd 65536))))

(defun rn-region (bits)
  "a random region of a space of 2^BITS bytes: (base off size k0 k1 lo span)"
  (let* ((m (region-mask bits))
         (pick (rn-rnd 8))
         (known (if (zerop (rn-rnd 2)) 0
                    (logior (rn-big m) (if (zerop (rn-rnd 2)) (1- (ash 1 (rn-rnd bits))) 0))))
         (k1 (logand known (rn-big m)))
         (ranged (zerop (rn-rnd 2))))
    (list (1- (rn-rnd 3)) (rn-big m)
          (cond ((= pick 0) 0) ((< pick 6) (1+ (rn-rnd 4))) (t (rn-rnd (min (+ m 3) 100000))))
          (logand known (lognot k1)) k1
          (and ranged (rn-big m))
          (and ranged (if (zerop (rn-rnd 2)) (rn-rnd 64) (rn-big m))))))

(defun rn-pair (bits)
  (let ((a (rn-region bits)) (b (rn-region bits)))
    (when (zerop (rn-rnd 3)) (setf (first b) (first a)))
    (list a b)))

(defun rn-answers (a b bits)
  (list (region-engine-alias a b bits) (region-engine-delta a b bits) (region-engine-contains a b bits)))

(defun rn-all ()
  (setq *rn-seed* 20261210)
  (loop for bits in '(3 4 5 6 8 16 32 63 64)
        append (loop repeat 300 collect (destructuring-bind (a b) (rn-pair bits) (rn-answers a b bits)))))

;; ---- 2. every input that the facts allow -----------------------------------------------------

(defun rn-start-ok (r s m)
  "START S has the facts of region R"
  (destructuring-bind (base off size k0 k1 lo span) r
    (declare (ignore base off size))
    (and (zerop (logand s k0 m)) (= (logand s k1 m) (logand k1 m))
         (or (null lo) (null span) (<= (logand (- s lo) m) (min span m))))))

(defun rn-bytes (s n m)
  "the bytes from S, N of them (at most all), as a bit mask of the space"
  (let ((mask 0))
    (dotimes (i (min n (1+ m)) mask) (setq mask (logior mask (ash 1 (logand (+ s i) m)))))))

(defvar *rn-bad* 0)
(defun rn-sound (a b bits ans sa sb)
  "the answers ANS of A and B against starts SA and SB"
  (let* ((m (region-mask bits))
         (ba (rn-bytes sa (third a) m)) (bb (rn-bytes sb (third b) m))
         (meet (/= 0 (logand ba bb))))
    (destructuring-bind ((kind why) delta contains) ans
      (declare (ignore why))
      (when (or (and (eq kind :disjoint) meet) (and (eq kind :overlap) (not meet))
                (and delta (/= delta (logand (- sb sa) m)))
                (and contains (/= 0 (logand bb (lognot ba)))))
        (when (< *rn-bad* 10) (format t "UNSOUND: bits ~D ~S ~S ~S at ~D ~D~%" bits a b ans sa sb))
        (incf *rn-bad*)))))

(defun rn-soundness ()
  (setq *rn-seed* 20261207 *rn-bad* 0)
  (let ((counts (list 0 0 0)) (deltas 0) (contains 0) (all 0))
    (loop for (bits pairs) in '((3 4000) (4 3000) (5 1000) (6 200))
          do (let ((m (region-mask bits)))
               (dotimes (it pairs)
                 (destructuring-bind (a b) (rn-pair bits)
                   (let ((ans (rn-answers a b bits)))
                     (incf (nth (position (first (first ans)) '(:unknown :disjoint :overlap)) counts))
                     (when (second ans) (incf deltas))
                     (when (third ans) (incf contains))
                     (incf all)
                     (if (and (>= (first a) 0) (= (first a) (first b)))
                         ;; one base: every value of it that both facts allow
                         (dotimes (v (1+ m))
                           (let ((sa (logand (+ v (second a)) m)) (sb (logand (+ v (second b)) m)))
                             (when (and (rn-start-ok a sa m) (rn-start-ok b sb m))
                               (rn-sound a b bits ans sa sb))))
                         (dotimes (sa (1+ m))
                           (when (rn-start-ok a sa m)
                             (dotimes (sb (1+ m))
                               (when (rn-start-ok b sb m) (rn-sound a b bits ans sa sb)))))))))))
    (format t "soundness: ~D pairs: ~D disjoint, ~D overlap, ~D unknown; ~D deltas, ~D contains; ~D unsound~%"
            all (second counts) (third counts) (first counts) deltas contains *rn-bad*)))

;; ---- 3. the cases ---------------------------------------------------------------------------

(defvar *rn-checks* nil)
(defun rn-check (name ok) (push (cons name (and ok t)) *rn-checks*))
(defun rn-reg (base off size &key (k0 0) (k1 0) lo span) (list base off size k0 k1 lo span))
(defun rn-expect (name a b bits kind why)
  (rn-check name (equal (region-engine-alias a b bits) (list kind why)))
  (rn-check (format nil "~A (swapped)" name) (equal (region-engine-alias b a bits) (list kind why))))

(defun rn-cases ()
  (setq *rn-checks* nil)
  ;; two words at r1 + 0 and r1 + 4: disjoint, adjacent
  (rn-expect "base adjacent" (rn-reg 0 0 4) (rn-reg 0 4 4) 32 :disjoint :base)
  (rn-check "base delta" (eql (region-engine-delta (rn-reg 0 0 4) (rn-reg 0 4 4) 32) 4))
  (rn-expect "base overlap" (rn-reg 0 0 4) (rn-reg 0 2 4) 32 :overlap :base)
  ;; around the end of the space: r1 - 4 and r1
  (rn-expect "base wrap" (rn-reg 0 #xfffffffc 4) (rn-reg 0 0 4) 32 :disjoint :base)
  (rn-expect "base wrap overlap" (rn-reg 0 #xfffffffc 5) (rn-reg 0 0 4) 32 :overlap :base)
  (rn-expect "base wrap 64" (rn-reg 0 (- (ash 1 64) 8) 8) (rn-reg 0 0 8) 64 :disjoint :base)
  ;; empty and full
  (rn-expect "empty" (rn-reg -1 0 0) (rn-reg -1 0 8) 64 :disjoint :empty)
  (rn-expect "full" (rn-reg -1 0 200) (rn-reg -1 0 100) 8 :overlap :full)
  ;; two constants
  (let ((ones (1- (ash 1 64))))
    (flet ((at (x size) (rn-reg -1 0 size :k1 x :k0 (logand ones (lognot x)))))
      (rn-expect "const" (at #x1000 4) (at #x1004 4) 64 :disjoint :const)
      (rn-check "const delta" (eql (region-engine-delta (at #x1000 4) (at #x1004 4) 64) 4))
      (rn-expect "const overlap" (at #x1000 4) (at #x1002 4) 64 :overlap :const)))
  ;; ranges: an index below 256, and one at 256 or above
  (rn-expect "range" (rn-reg 0 0 4 :lo 0 :span 252) (rn-reg 1 0 4 :lo 256 :span 1000) 32 :disjoint :range)
  (rn-expect "range meets" (rn-reg 0 0 4 :lo 0 :span 252) (rn-reg 1 0 4 :lo 254 :span 1000) 32 :unknown nil)
  ;; a range that wraps: 0xfffffff0 .. 0x0000000f, and 0x100
  (rn-expect "range wraps" (rn-reg 0 0 4 :lo #xfffffff0 :span #x1f) (rn-reg 1 0 4 :lo #x100 :span 0) 32
             :disjoint :range)
  ;; the high bits from the known bits: one in 0x1000xxxx, one in 0x2000xxxx
  (rn-expect "known high bits" (rn-reg 0 0 8 :k1 #x10000000 :k0 #xef000000)
             (rn-reg 1 0 8 :k1 #x20000000 :k0 #xdf000000) 32 :disjoint :range)
  ;; alignment: two 16-byte slots, one at 0 mod 16, the other at 8 mod 16
  (rn-expect "align" (rn-reg 0 0 8 :k0 #xf) (rn-reg 1 0 8 :k0 7 :k1 8) 64 :disjoint :align)
  (rn-expect "align too big" (rn-reg 0 0 8 :k0 #xf) (rn-reg 1 0 9 :k0 7 :k1 8) 64 :unknown nil)
  ;; contains: a word inside a doubleword, and not past its end
  (rn-check "contains" (region-engine-contains (rn-reg 0 0 8) (rn-reg 0 4 4) 32))
  (rn-check "not contains" (not (region-engine-contains (rn-reg 0 0 8) (rn-reg 0 5 4) 32)))
  (rn-check "contains with no delta" (not (region-engine-contains (rn-reg 0 0 8) (rn-reg 1 4 4) 32)))
  ;; all disjoint, and the first pair that is not
  (flet ((first-pair (rs)
           (loop for (a . rest) on rs for i from 0
                 do (loop for b in rest for j from (1+ i)
                          unless (eq (first (region-engine-alias a b 32)) :disjoint)
                            do (return-from first-pair (list i j))))
           t))
    (rn-check "all disjoint" (eq (first-pair (list (rn-reg 0 0 4) (rn-reg 0 4 4) (rn-reg 0 8 4))) t))
    (rn-check "first pair 1 2" (equal (first-pair (list (rn-reg 0 0 4) (rn-reg 0 4 4) (rn-reg 0 6 4))) '(1 2))))
  ;; the engine's own answer to a width out of 1 to 64 (REGION-ENGINE-ALIAS refuses one): no answer
  (regg-put 0 0 0 4 0 0)
  (regg-put 1 0 4 4 0 0)
  (rn-check "bits 0" (= (regg-alias 0) +regk-unknown+))
  (rn-check "bits 65" (= (regg-alias 65) +regk-unknown+))
  (reverse *rn-checks*))

(let* ((c (progn (%natives t) (list (rn-all) (rn-cases))))
       (l (progn (%natives nil) (prog1 (list (rn-all) (rn-cases)) (%natives t))))
       (kinds (mapcar #'caar (first c))))
  (format t "regnative: ~D random pairs (~D disjoint, ~D overlap, ~D unknown; ~D deltas, ~D contains); ~
             the C and the Lisp ~:[differ~;agree~]~%"
          (length kinds) (count :disjoint kinds) (count :overlap kinds) (count :unknown kinds)
          (count-if #'second (first c)) (count-if #'third (first c)) (equal (first c) (first l)))
  (dolist (k (second c))
    (unless (cdr k) (format t "FAIL: ~A~%" (car k))))
  (format t "region checks: ~D of ~D; the C and the Lisp ~:[differ~;agree~]~%"
          (count-if #'cdr (second c)) (length (second c)) (equal (second c) (second l))))

(rn-soundness)
