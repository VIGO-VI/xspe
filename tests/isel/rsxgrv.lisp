;;;; rsxgrv.lisp - RSX fragment programs as grv graphs (src/isel/rsxgrv.lisp) against FP-RUN, bit for bit, on eight lanes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each program is assembled (fp-assemble), written to guest memory, run by FP-RUN on a SHADE per lane
;;;; and as a graph by GRVRUN on eight lanes with the same inputs; the outputs are read as
;;;; PRESENT-SW-FRAGMENT reads them (R0 R2 R3 R4 or H0 H4 H6 H8, R1.z) and compared bit for bit, and the
;;;; kill masks. Inputs: random bits and floats, and IEEE's special values (zeros, infinities, NaNs,
;;;; denormals, the edges of the halves). Programs: random ALU sequences over every covered operation
;;;; (sources' swizzles, negation, absolute value, precision; H and R aliasing; conditions, setcc, masks,
;;;; saturation, scale, precision), then nested IFEs, LOOP and REP with BRK and aL inputs, KIL, RET,
;;;; constants. Derivatives and samples: core's hooks give 0 (SHADE-DERIVATIVE, SHADE-SAMPLE) as
;;;; GRVRUN-SAMPLE does; a derivative is compared where the quads are uniform, and else against the quad's
;;;; differences computed here. The identities the cover reads (*RSXGRV-REWRITES*) are proved by SAT.

(in-package :isel)

(defvar *rgt-seed* 12345)
(defun rgt-rand (n)
  "a pseudo-random integer below N (a 64-bit LCG, Knuth's MMIX constants)"
  (setq *rgt-seed* (ldb (byte 64 0) (+ (* *rgt-seed* 6364136223846793005) 1442695040888963407)))
  (mod (ash *rgt-seed* -33) n))

(defparameter *rgt-specials*
  '(#x00000000 #x80000000 #x7F800000 #xFF800000 #x7FC00000 #x7F800001 #xFFC00001 #x00000001 #x807FFFFF
    #x477FE000 #x477FF000 #x47800000 #xC77FE000 #x3F800000 #xBF800000 #x3F000000 #x38800000 #x33800000
    #x40000000 #xC0400000 #x3E800000 #x3FC00000))

(defun rgt-value ()
  (case (rgt-rand 4)
    (0 (nth (rgt-rand (length *rgt-specials*)) *rgt-specials*))
    (1 (rgt-rand #x100000000))
    (t (logior (ash (rgt-rand 2) 31) (ash (+ 112 (rgt-rand 32)) 23) (rgt-rand #x800000)))))

(defvar *rgt-in* (make-array (* 8 64) :initial-element 0) "lane l's input word k at 64l + k")

(defun rgt-inputs (&optional quads finite)
  "random inputs for the eight lanes; QUADS: the four lanes of a quad equal; FINITE: no infinities or NaNs"
  (dotimes (l 8)
    (dotimes (k 60)
      (setf (aref *rgt-in* (+ (* 64 l) k))
            (if (and quads (/= (mod l 4) 0))
                (aref *rgt-in* (+ (* 64 (* 4 (floor l 4))) k))
                (let ((v (rgt-value)))
                  (loop while (and finite (= (ldb (byte 8 23) v) 255)) do (setq v (rgt-value)))
                  v))))
    ;; SSA: 1 or -1
    (dotimes (c 4) (setf (aref *rgt-in* (+ (* 64 l) 56 c)) (if (= (mod l 3) 0) #xBF800000 #x3F800000)))))

(defvar *rgt-frame* (make-array 8192 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *rgt-banks* (make-array 4096 :element-type '(unsigned-byte 32) :initial-element 0))
(defvar *rgt-address* #x20000)

(defun rgt-store (slots)
  (setq *rgt-address* (+ *rgt-address* #x4000))
  (loop for w in (isa.rsx::fp-memory-words slots) for a from *rgt-address* by 4 do (mem-write 32 a w))
  *rgt-address*)

(defun rgt-expect (sh control k)
  "output K as PRESENT-SW-FRAGMENT reads it from SH (16 the depth); 20..43 R0..R5's words, 44..51 the
   condition registers'"
  (cond ((>= k 44) (aref (sh-cc sh) (- k 44)))
        ((>= k 20) (aref (sh-temp sh) (- k 20)))
        ((= k 16)
      (aref (sh-temp sh) 6))
        (t
      (let* ((tg (floor k 4)) (c (mod k 4)) (r (if (= tg 0) 0 (+ tg 1))))
        (if (logtest control #x40)
            (aref (sh-temp sh) (+ (* 4 r) c))
            (fcvt :f32 :f16 :rne (ldb (byte 16 (* 16 (logand c 1))) (aref (sh-temp sh) (+ (* 4 r) (ash c -1))))))))))

(defvar *rgt-mismatch-lines* 0)

(defun rgt-list (address)
  "the program at ADDRESS listed"
  (let ((s 0) (n (isa.rsx:fp-length address 4096)))
    (loop while (< s n)
          do (let ((insn (isa.rsx:fp-fetch address s)))
               (format t "    ~D: ~A~%" s (isa.rsx::fp-disassemble insn))
               (setq s (+ s 1 (isa.rsx:fp-has-constant insn)))))))

(defun rgt-run (name address control &key (runs 4) quads finite deriv)
  "PROGRAM at ADDRESS through FP-RUN and the graph on RUNS sets of eight lanes -> (matches mismatches);
   DERIV: the expected outputs from the quads' differences of what FP-RUN gives without them"
  (when (= (rsxgrv-fp-graph address control) 0)
    (format t "~A: refused: " name) (rsxgrv-why-say *rsxgrv-why*) (terpri)
    (return-from rgt-run nil))
  ;; R0..R5's words and the condition registers as outputs 20..51 too (the translator's last state): a
  ;; value the presenter does not read is compared as well
  (let ((s (grv "state0" :imm 1)))
    (dotimes (k 24) (setq s (grv "output" s (aref *rg-st* k) :imm (+ 20 k))))
    (dotimes (k 8) (setq s (grv "output" s (aref *rg-st* (+ +rg-cc+ k)) :imm (+ 44 k))))
    (grv-root s))
  (grv-dead)
  (dotimes (i 4096) (setf (aref *rgt-banks* i) 0))
  (rsxgrv-fp-constants address *rgt-banks*)
  (let ((match 0) (miss 0) (outs (append '(0 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15) (if (logtest control #x0E) '(16) nil)
                     (loop for k from 20 below 52 collect k))))
    (dotimes (run runs)
      (rgt-inputs quads finite)
      (dotimes (i 8192) (setf (aref *rgt-frame* i) 0))
      (dotimes (l 8)
        (dotimes (k 60) (setf (aref *rgt-frame* (+ +gf-in+ (* 8 k) l)) (aref *rgt-in* (+ (* 64 l) k)))))
      (setf (aref *rgt-frame* +gf-ctl+) 255 (aref *rgt-frame* (+ +gf-ctl+ 1)) 255)
      (let ((why (grvrun *rgt-frame* *rgt-banks*)) (exp (make-array (* 8 52) :initial-element 0)) (killed 0))
        (unless (= why 0) (format t "~A: grvrun refused ~D~%" name why))
        (dotimes (l 8)
          (let ((sh (make-shade)))
            (shade-reset sh)
            (dotimes (k 60) (setf (aref (sh-in sh) k) (aref *rgt-in* (+ (* 64 l) k))))
            (isa.rsx:fp-run sh address 65536)
            (when (= (sh-killed sh) 1) (setq killed (logior killed (ash 1 l))))
            (dolist (k outs) (setf (aref exp (+ (* 52 l) k)) (rgt-expect sh control k)))))
        (when deriv (funcall deriv exp))
        (if (= killed (aref *rgt-frame* (+ +gf-ctl+ 2)))
            (incf match)
            (progn (incf miss)
                   (when (< *rgt-mismatch-lines* 40)
                     (incf *rgt-mismatch-lines*)
                     (format t "  ~A run ~D: killed ~2,'0X, the graph ~2,'0X~%" name run killed
                             (aref *rgt-frame* (+ +gf-ctl+ 2))))))
        (dotimes (l 8)
          (unless (logbitp l killed)
            (dolist (k outs)
              (let ((got (aref *rgt-frame* (+ +gf-out+ (* 8 k) l))))
                (if (= got (aref exp (+ (* 52 l) k)))
                    (incf match)
                    (progn (incf miss)
                           (when (< *rgt-mismatch-lines* 40)
                             (incf *rgt-mismatch-lines*)
                             (format t "  ~A run ~D lane ~D output ~D: FP-RUN ~8,'0X, the graph ~8,'0X~%"
                                     name run l k (aref exp (+ (* 52 l) k)) got))))))))))
    (format t "~A: ~D nodes live, ~D match, ~D differ~%" name (grv-dead) match miss)
    (when (> miss 0) (rgt-list address))
    (list match miss)))

;;; ---- the identities the cover reads

(dolist (r *rsxgrv-rewrites*)
  (destructuring-bind (name vars pattern replacement) r
    ;; the same conversion of two operands: the operands proved equal (the bit-blaster has no FCVT)
    (let ((res (if (and (eq (car pattern) 'fcvt) (equal (butlast pattern) (butlast replacement)))
                   (prove-same (car (last pattern)) (car (last replacement)) :fields (mapcar (lambda (v) (cons v 32)) vars))
                   (prove-same pattern replacement :fields (mapcar (lambda (v) (cons v 32)) vars)))))
      ;; a conversion to an integer (no bit-blasting of it): derived in rsxgrv.lisp, checked here
      (if (and (eq (car res) :unsupported) (mentions-p pattern '(fcvt-to-int)))
          (let ((f (eval `(lambda ,vars (list ,pattern ,replacement)))) (bad 0))
            (dolist (x (append *rgt-specials* (loop repeat 20000 collect (rgt-value))
                               (loop for e from 100 below 160 append (list (ash e 23) (+ (ash e 23) #x400000)
                                                                           (+ (ash e 23) #x400001) (logior #x80000000 (ash e 23) #x400000)))))
              (let ((v (funcall f x))) (unless (= (first v) (second v)) (incf bad))))
            (format t "rewrite ~(~A~): derived, ~D values differ~%" name bad))
          (format t "rewrite ~(~A~): ~(~A~)~%" name (car res))))))
(dolist (r *rsxgrv-spellings*)
  (destructuring-bind (name vars form spelling) r
    (format t "spelling ~(~A~): ~(~A~)~%" name
            (car (prove-same form spelling :fields (mapcar (lambda (v) (cons v 32)) vars))))))

(format t "covered: ~D FP operations:~{ ~(~A~)~}~%" (length *rsxgrv-fp-planned*) *rsxgrv-fp-planned*)

;;; ---- random ALU programs

(defun rgt-src (kind)
  (let ((swz (coerce (loop repeat 4 collect (char "xyzw" (rgt-rand 4))) 'string)) (neg (= (rgt-rand 4) 0)))
    (ecase kind
      (:temp (if (= (rgt-rand 3) 0)
                 (isa.rsx::fp-src-bits :temp (rgt-rand 12) :swz swz :neg neg :half t)
                 (isa.rsx::fp-src-bits :temp (rgt-rand 6) :swz swz :neg neg)))
      (:input (isa.rsx::fp-src-bits :input 0 :swz swz :neg neg))
      (:const (isa.rsx::fp-src-bits :const 0 :swz swz :neg neg)))))

(defun rgt-alu (op)
  "a random instruction OP and its constant slot (when a source reads one)"
  (let* ((kinds (loop repeat 3 collect (case (rgt-rand 6) ((0 1) :input) (2 :const) (t :temp))))
         (insn (isa.rsx::fp-assemble op :dst (if (= (rgt-rand 3) 0) (rgt-rand 12) (rgt-rand 6))
                            :half (= (rgt-rand 4) 0)
                            :mask (nth (rgt-rand 6) '("xyzw" "xyzw" "x" "yz" "xw" "zw"))
                            :src0 (rgt-src (first kinds)) :src1 (rgt-src (second kinds)) :src2 (rgt-src (third kinds))
                            :attr (rgt-rand 15) :persp (= (rgt-rand 3) 0)
                            :sat (= (rgt-rand 5) 0) :prec (if (= (rgt-rand 2) 0) 0 (rgt-rand 4))
                            :setcc (= (rgt-rand 3) 0) :ccm (rgt-rand 2) :ccr (rgt-rand 2)
                            :cond (nth (rgt-rand 8) '("lt eq gt" "lt eq gt" "lt eq gt" "lt" "eq" "gt" "lt gt" "eq gt"))
                            :csw (coerce (loop repeat 4 collect (char "xyzw" (rgt-rand 4))) 'string)
                            :nodst (= (rgt-rand 10) 0)
                            :abs0 (= (rgt-rand 4) 0) :abs1 (= (rgt-rand 4) 0) :abs2 (= (rgt-rand 4) 0)
                            :scale (if (= (rgt-rand 2) 0) 0 (nth (rgt-rand 6) '(1 2 3 5 6 7)))
                            :p0 (if (= (rgt-rand 2) 0) 0 (rgt-rand 5)) :p1 (if (= (rgt-rand 2) 0) 0 (rgt-rand 5))
                            :p2 (if (= (rgt-rand 2) 0) 0 (rgt-rand 5)))))
    (if (member :const kinds)
        (list insn (logior (ash (rgt-value) 96) (ash (rgt-value) 64) (ash (rgt-value) 32) (rgt-value)))
        (list insn))))

(defun rgt-end (entries)
  "ENTRIES ((insn constant...) ...) as slots, the end bit on the last instruction"
  (let ((last (car (last entries))))
    (append (loop for e in (butlast entries) append e)
            (cons (logior (first last) (ash 1 96)) (rest last)))))

(defparameter *rgt-ops* (append *rsxgrv-fp-planned* '(isa.rsx::kil isa.rsx::ret)))

(defun rgt-random-program (n)
  (let ((slots nil))
    ;; R0..R5 from the inputs first
    (dotimes (r 6) (push (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst r :src0 (isa.rsx::fp-src-bits :input 0) :attr (+ 4 r))) slots))
    (dotimes (i n)
      (let ((op (nth (rgt-rand (length *rgt-ops*)) *rgt-ops*)))
        (if (member op '(isa.rsx::kil isa.rsx::ret))
            (when (= (rgt-rand 3) 0)
              (push (list (isa.rsx::fp-assemble op :ccr (rgt-rand 2) :cond (nth (rgt-rand 3) '("lt" "gt" "eq"))
                                          :csw (coerce (loop repeat 4 collect (char "xyzw" (rgt-rand 4))) 'string)))
                    slots))
            (push (rgt-alu op) slots))))
    (rgt-end (reverse (cons (list (isa.rsx::fp-assemble 'isa.rsx::nop)) slots)))))

(defvar *rgt-total* (list 0 0))
(defun rgt-add (r) (when r (setq *rgt-total* (mapcar #'+ *rgt-total* r))))

;; every operation in a program of its own, then mixed programs
(dolist (op *rsxgrv-fp-planned*)
  (let ((slots (list (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 1 :src0 (isa.rsx::fp-src-bits :input 0) :attr 4))
                     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 2 :src0 (isa.rsx::fp-src-bits :input 0) :attr 5))
                     (list (isa.rsx::fp-assemble 'isa.rsx::mov :dst 3 :src0 (isa.rsx::fp-src-bits :input 0) :attr 6)))))
    (rgt-add (rgt-run (format nil "~(~A~)" op)
                      (rgt-store (rgt-end (append slots (list (list (isa.rsx::fp-assemble op :dst 0 :src0 (isa.rsx::fp-src-bits :temp 1)
                                                                                 :src1 (isa.rsx::fp-src-bits :temp 2)
                                                                                 :src2 (isa.rsx::fp-src-bits :temp 3)))))))
                      #x40 :runs 6))))

(dotimes (p 60)
  (rgt-add (rgt-run (format nil "random ~D" p) (rgt-store (rgt-random-program (+ 4 (rgt-rand 10))))
                    (nth (rgt-rand 4) '(#x40 #x00 #x4E #x0E)) :runs 2)))

;;; ---- structures

(defmacro rgt-a (op &rest args) `(isa.rsx::fp-assemble ',(intern (symbol-name op) :isa.rsx) ,@args))
(defun rgt-in (i &rest keys) (apply #'isa.rsx::fp-src-bits :input 0 keys))
(defun rgt-r (i &rest keys) (apply #'isa.rsx::fp-src-bits :temp i keys))
(defun rgt-c () (isa.rsx::fp-src-bits :const 0))
(defun rgt-k (a b c d) (isa.rsx::fp-constant a b c d))

;; nested IFEs on a lane's condition
(rgt-add (rgt-run "ife nested"
                  (rgt-store (list (rgt-a mov :dst 1 :src0 (rgt-in 4) :attr 4 :setcc t :ccm 0)     ; 0
                                   (rgt-a mov :dst 0 :src0 (rgt-in 5) :attr 5)                     ; 1
                                   (rgt-a ife :cond "lt" :csw "xyzw" :else 7 :endo 10)            ; 2
                                   (rgt-a add :dst 0 :src0 (rgt-r 0) :src1 (rgt-c))               ; 3
                                   (rgt-k 1.0 2.0 3.0 4.0)                                         ; 4
                                   (rgt-a ife :cond "gt" :csw "yyyy" :else 6 :endo 6)             ; 5
                                   (rgt-a mul :dst 2 :src0 (rgt-r 0) :src1 (rgt-r 1))             ; 6? the then of 5 is empty
                                   (rgt-a mov :dst 3 :src0 (rgt-in 6) :attr 6)                     ; 7 else of 2
                                   (rgt-a ife :cond "eq gt" :csw "zzzz" :else 9 :endo 10)          ; 8
                                   (rgt-a mov :dst 4 :half t :src0 (rgt-in 7) :attr 7 :mask "xz") ; 9
                                   (rgt-a add :dst 2 :src0 (rgt-r 2) :src1 (rgt-r 3) :end t)))     ; 10
                  0 :runs 8))

(rgt-add (rgt-run "ife half"
                  (rgt-store (list (rgt-a mov :dst 1 :src0 (rgt-in 4) :attr 4 :setcc t :ccm 1)          ; 0
                                   (rgt-a mov :dst 0 :half t :src0 (rgt-in 5) :attr 5)                  ; 1
                                   (rgt-a ife :ccr 1 :cond "gt" :csw "wwww" :else 5 :endo 6)            ; 2
                                   (rgt-a add :dst 0 :half t :src0 (rgt-r 0 :half t) :src1 (rgt-in 6) :attr 6 :mask "xy") ; 3
                                   (rgt-a mul :dst 1 :half t :src0 (rgt-r 0 :half t) :src1 (rgt-r 1 :half t)) ; 4
                                   (rgt-a mov :dst 0 :half t :mask "w" :src0 (rgt-r 1 :swz "zzzz"))     ; 5 else
                                   (rgt-a add :dst 4 :src0 (rgt-r 0) :src1 (rgt-r 1 :half t :neg t) :end t))) ; 6
                  0 :runs 8))

;; LOOP: a sum of TEX(aL) inputs, a BRK when it passes a bound; REP with a KIL and an IFE with a RET
(rgt-add (rgt-run "loop al brk"
                  (rgt-store (list (rgt-a mov :dst 0 :src0 (rgt-c))                                       ; 0
                                   (rgt-k 0.0 0.0 0.0 0.0)                                                ; 1
                                   (rgt-a loop :count 10 :start 0 :step 1 :endo 6)                        ; 2
                                   (rgt-a add :dst 0 :src0 (rgt-r 0) :src1 (rgt-in 0 :swz "xxxx") :idx t :areg 0) ; 3
                                   (rgt-a add :nodst t :setcc t :src0 (rgt-r 0) :src1 (rgt-in 15 :neg t) :attr 15) ; 4 RC0 = R0 - ?
                                   (rgt-a brk :cond "gt" :csw "xxxx")                                     ; 5
                                   (rgt-a mov :dst 2 :src0 (rgt-r 0 :swz "xxxx") :end t)))                ; 6
                  #x40 :runs 6))

(rgt-add (rgt-run "loop al nested"
                  (rgt-store (list (rgt-a mov :dst 1 :src0 (rgt-in 4) :attr 4 :setcc t)                 ; 0
                                   (rgt-a loop :count 3 :start 1 :step 2 :endo 8)                      ; 1
                                   (rgt-a rep :count 2 :endo 6)                                        ; 2
                                   (rgt-a mad :dst 0 :src0 (rgt-r 0) :src1 (rgt-in 0) :idx t :areg 2 :src2 (rgt-c)) ; 3
                                   (rgt-k 0.5 -0.25 1.0 2.0)                                           ; 4
                                   (rgt-a brk :cond "lt" :csw "wwww")                                  ; 5
                                   (rgt-a add :dst 3 :src0 (rgt-r 3) :src1 (rgt-r 0) :setcc t)         ; 6
                                   (rgt-a brk :cond "gt" :csw "yyyy")                                  ; 7
                                   (rgt-a mov :dst 2 :src0 (rgt-r 3) :end t)))                         ; 8
                  #x40 :runs 6))

;; a BRK in an IFE's then arm, the inner loop run again by the outer one: R2's sign flips each outer turn,
;; so a lane that broke out in one turn takes the else arm in the next (fp.lisp's BRK leaves no IFE of
;; the body on the stack: before, that entry sent the next turn from the else slot to the end)
(rgt-add (rgt-run "brk in ife, inner loop again"
                  (rgt-store (list (rgt-a mov :dst 2 :src0 (rgt-in 4) :attr 4)                        ; 0
                                   (rgt-a mov :dst 0 :src0 (rgt-c))                                   ; 1
                                   (rgt-k 0.0 0.0 0.0 0.0)                                            ; 2
                                   (rgt-a loop :count 3 :start 0 :step 1 :endo 12)                    ; 3
                                   (rgt-a mul :dst 2 :src0 (rgt-r 2) :src1 (rgt-c) :setcc t)          ; 4 RC0 = R2 := -R2
                                   (rgt-k -1.0 -1.0 -1.0 -1.0)                                        ; 5
                                   (rgt-a rep :count 2 :endo 11)                                      ; 6
                                   (rgt-a ife :cond "gt" :csw "xxxx" :else 9 :endo 11)                ; 7
                                   (rgt-a brk :cond "gt" :csw "xxxx")                                 ; 8
                                   (rgt-a add :dst 0 :src0 (rgt-r 0) :src1 (rgt-c))                   ; 9 else
                                   (rgt-k 1.0 2.0 3.0 4.0)                                            ; 10
                                   (rgt-a add :dst 3 :src0 (rgt-r 3) :src1 (rgt-r 0))                 ; 11
                                   (rgt-a mov :dst 4 :src0 (rgt-r 3) :end t)))                        ; 12
                  #x40 :runs 6))

(rgt-add (rgt-run "rep kil ret"
                  (rgt-store (list (rgt-a mov :dst 1 :src0 (rgt-in 4) :attr 4 :setcc t)                  ; 0
                                   (rgt-a rep :count 4 :endo 8)                                         ; 1
                                   (rgt-a add :dst 1 :src0 (rgt-r 1) :src1 (rgt-in 5) :attr 5 :setcc t) ; 2
                                   (rgt-a kil :cond "eq" :csw "xxxx")                                   ; 3
                                   (rgt-a ife :cond "lt" :csw "yyyy" :else 6 :endo 8)                   ; 4
                                   (rgt-a ret :cond "gt" :csw "zzzz")                                   ; 5
                                   (rgt-a mul :dst 0 :src0 (rgt-r 0) :src1 (rgt-r 1))                   ; 6
                                   (rgt-a add :dst 0 :src0 (rgt-r 0) :src1 (rgt-r 1))                   ; 7
                                   (rgt-a mov :dst 2 :src0 (rgt-r 1) :end t)))                          ; 8
                  #x40 :runs 8))

(rgt-add (rgt-run "kil depth"
                  (rgt-store (list (rgt-a mov :dst 1 :src0 (rgt-in 4) :attr 4 :setcc t)                  ; 0
                                   (rgt-a kil :cond "lt" :csw "xyzw")                                   ; 1
                                   (rgt-a mov :dst 0 :src0 (rgt-in 1) :attr 1)                          ; 2 COL0 clamped
                                   (rgt-a mul :dst 2 :src0 (rgt-in 2) :attr 2 :src1 (rgt-r 1))          ; 3
                                   (rgt-a mov :dst 1 :mask "z" :src0 (rgt-in 3) :attr 3 :end t)))       ; 4
                  #x4E :runs 8))

;; derivatives: the quads uniform (FP-RUN's 0 is the difference), then not (the differences computed here)
(defparameter *rgt-ddx* (rgt-store (list (rgt-a ddx :dst 0 :src0 (rgt-in 4) :attr 4)
                                         (rgt-a ddy :dst 2 :src0 (rgt-in 5) :attr 5 :end t))))
(rgt-add (rgt-run "ddx ddy uniform quads" *rgt-ddx* #x40 :runs 4 :quads t :finite t))
(rgt-add (rgt-run "ddx ddy differences" *rgt-ddx* #x40 :runs 4
                  :deriv (lambda (exp)
                           (dotimes (q 2)
                             (dotimes (c 4)
                               (flet ((in (l k) (aref *rgt-in* (+ (* 64 (+ (* 4 q) l)) k))))
                                 (dotimes (l 4)
                                   (setf (aref exp (+ (* 52 (+ (* 4 q) l)) c))
                                         (if (< l 2) (fsub :f32 :rne (in 1 (+ 16 c)) (in 0 (+ 16 c)))
                                             (fsub :f32 :rne (in 3 (+ 16 c)) (in 2 (+ 16 c)))))
                                   (setf (aref exp (+ (* 52 (+ (* 4 q) l)) 4 c))
                                         (if (evenp l) (fsub :f32 :rne (in 2 (+ 20 c)) (in 0 (+ 20 c)))
                                             (fsub :f32 :rne (in 3 (+ 20 c)) (in 1 (+ 20 c)))))
                                   ;; R0 and R2 are outputs 0..3 and 4..7
                                   (setf (aref exp (+ (* 52 (+ (* 4 q) l)) 20 c)) (aref exp (+ (* 52 (+ (* 4 q) l)) c))
                                         (aref exp (+ (* 52 (+ (* 4 q) l)) 28 c)) (aref exp (+ (* 52 (+ (* 4 q) l)) 4 c))))))))))

;; samples: every kind, bx2, the default hooks (0 0 0 0)
(rgt-add (rgt-run "samples"
                  (rgt-store (list (rgt-a tex :dst 0 :src0 (rgt-in 4) :attr 4 :tex 1)
                                   (rgt-a txp :dst 2 :src0 (rgt-in 5) :attr 5 :tex 2 :bx2 t)
                                   (rgt-a txb :dst 3 :src0 (rgt-in 6) :attr 6 :src1 (rgt-r 0) :tex 3)
                                   (rgt-a txl :dst 4 :src0 (rgt-in 6) :attr 6 :src1 (rgt-r 2) :tex 4 :bx2 t :mask "xy")
                                   (rgt-a txd :dst 4 :src0 (rgt-in 7) :attr 7 :src1 (rgt-r 0) :src2 (rgt-r 2) :tex 5
                                          :mask "zw" :end t)))
                  #x40 :runs 2))

;; refused
(dolist (p (list (list "cal" (rgt-a cal :end t)) (list "texbem" (rgt-a texbem :dst 0 :src0 (rgt-in 4) :attr 4 :end t))))
  (rgt-run (first p) (rgt-store (list (second p))) #x40))

(format t "total: ~D match, ~D differ~%" (first *rgt-total*) (second *rgt-total*))
