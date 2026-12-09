;;;; cbcsq.lisp - the C bitcode lowered to SUBLEQ: each instruction's semantics compiled to cells.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; tools/xcc lowers C to the C bitcode (src/isa/cbc); this file lowers the
;;;; bitcode to SUBLEQ (sq64), so a C program, ctil's kit C included, runs on
;;;; the one-instruction computer. Nothing here knows what an add32 or an ld16
;;;; is: each instruction word is decoded by cbc's own encodings, its writes
;;;; come from its definsn through symexec (GUEST-WRITES, the expressions
;;;; isel's tiles are matched against), and CS-EXPR compiles those
;;;; expressions, the core vocabulary (docs/lisp.md), to the operations of
;;;; sq.lisp. An operation it does not know (the floats, the atomics, hcall)
;;;; is refused with its name.
;;;;
;;;; The machine (CBC-SQ-PROGRAM's cells, loaded from cell 0):
;;;;   - cell 0: a jump to the start code;
;;;;   - cells 3 to +CS-MEM+ - 1: the bitcode's memory, a byte a cell, the
;;;;     cell's address the byte's address (the image at +cc-base+, the stack
;;;;     below +CS-STACK+); an address outside it is not checked;
;;;;   - +CS-MEM+: the table of the code: for bitcode address x in [+CS-STOP+,
;;;;     the image's end), cell +CS-MEM+ + x - +CS-STOP+ holds the address of
;;;;     x's code (a jr or callr goes through it); +CS-STOP+ is the return
;;;;     address of the entry, its code the halt;
;;;;   - then the code, then the registers r0-r255 and the other data cells.
;;;; The start code sets r255 (the stack) to +CS-STACK+, r254 (the return
;;;; address, tools/xcc's convention) to +CS-STOP+, r0 to the argument, and
;;;; jumps to the entry.
;;;;
;;;; Values. A register cell holds the register's 64 bits. CS-EXPR gives a
;;;; cell and the range of the integer the expression means: (:u w), in [0,
;;;; 2^w), or (:s w), in [-2^(w-1), 2^(w-1)); the cell holds that integer mod
;;;; 2^64. A sum or a product wider than 64 bits is kept mod 2^64 only under a
;;;; WRAP or SEXT of at most 64 bits, a store or a BSWAP; a compare, a
;;;; quotient or a shift right of such a value is refused. A compare of two
;;;; values that both fit 64 bits as signed is the signed compare; of two
;;;; unsigned values the unsigned compare.
;;;;
;;;; The system call: sys 2 (write) writes its bytes with the output of the
;;;; model ("a -1"), whatever r0 (the descriptor) is, and gives the count;
;;;; sys 0 (exit) halts; any other gives -38 (ENOSYS), as the resolute does
;;;; for a call it does not have. A division by zero leaves rd, as the
;;;; definsn does; its trap is not raised.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(cbc-sq-program *cs-stats* *cs-refused*))

  (defconstant +cs-mem+ #x100000)
  (defconstant +cs-stop+ #x8000)
  (defconstant +cs-stack+ #x80000)

  (defvar *cs-regs* nil "register number -> its cell")
  (defvar *cs-fields* nil "field name -> its value, for the instruction being lowered")
  (defvar *cs-pc* 0)
  (defvar *cs-pc-labels* nil "bitcode address -> the label of its code")
  (defvar *cs-stats* nil "instruction name -> (count . cells)")
  (defvar *cs-refused* nil "(address why) of the words that did not lower, last first")

  (defun cs-sym (s) (intern (string s) :isa.cbc))
  (defun cs-reg (n)
    (or (gethash n *cs-regs*) (setf (gethash n *cs-regs*) (sq-cell (if (= n 255) +cs-stack+ 0)))))
  (defun cs-pc-label (pc)
    (or (gethash pc *cs-pc-labels*) (setf (gethash pc *cs-pc-labels*) (sq-label "P"))))

  (defun cs-decode (word)
    "the cbc instruction of WORD and its fields ((name . value) ...)"
    (let ((best nil))
      (dolist (i (isa-insn-list (cs-sym 'cbc)))
        (when (and (= (logand word (insn-mask i)) (insn-match i))
                   (or (null best) (> (logcount (insn-mask i)) (logcount (insn-mask best)))))
          (setq best i)))
      (and best
           (values best (mapcar (lambda (f) (cons (first f) (ldb (byte (third f) (second f)) word)))
                                (insn-fields best))))))

  (defun cs-refuse (x why) (throw 'cs-refused (format nil "~A: ~S" why x)))

  (defun cs-width (k) (second k))
  (defun cs-fits-signed (k) (if (eq (first k) :u) (< (cs-width k) 64) (<= (cs-width k) 64)))
  (defun cs-kind-of (n) (if (>= n 0) (list :u (max 1 (integer-length n))) (list :s (1+ (integer-length n)))))

  (defun cs-static (x)
    "X's value when it is known while lowering (the pc, a field, a constant), else nil"
    (cond ((integerp x) x)
          ((and (symbolp x) (assoc x *cs-fields*)) (cdr (assoc x *cs-fields*)))
          ((and (symbolp x) (boundp x) (constantp x) (integerp (symbol-value x))) (symbol-value x))
          ((equal x `(,(cs-sym 'cbc-pc) cpu)) *cs-pc*)
          ((equal x `(,(cs-sym 'cbc-npc) cpu)) (+ *cs-pc* 8))
          ((atom x) nil)
          (t (let ((args (mapcar #'cs-static (rest x))))
               (and (every #'integerp args)
                    (case (first x)
                      (+ (apply #'+ args)) (- (apply #'- args)) (* (apply #'* args))
                      (wrap (wrap (first args) (second args))) (sext (sext (first args) (second args)))
                      (logand (apply #'logand args)) (logior (apply #'logior args))
                      (ash (ash (first args) (second args)))
                      (t nil)))))))

  (defun cs-value (x)
    "-> a cell holding X, and X's range (the header)"
    (let ((k (cs-static x)))
      (when k (return-from cs-value (values (sq-const k) (cs-kind-of k)))))
    (when (and (consp x) (eq (first x) :reg))
      (let ((n (cs-static (second x))))
        (unless n (cs-refuse x "a register not known while lowering"))
        (return-from cs-value (values (cs-reg n) '(:u 64)))))
    (unless (consp x) (cs-refuse x "an unknown leaf"))
    (let ((d (sq-temp)))
      (flet ((arg (y) (multiple-value-list (cs-value y))))
        (case (first x)
          (wrap
           (let ((w (cs-static (second x))))
             (destructuring-bind (c k) (arg (third x))
               (cond ((and (eq (first k) :u) (<= (cs-width k) w) (<= w 64)) (values c k))
                     ((>= w 64) (values c '(:u 64)))
                     (t (sq-lowbits d c w) (values d (list :u w)))))))
          (sext
           (let ((w (cs-static (second x))))
             (destructuring-bind (c k) (arg (third x))
               (cond ((or (and (eq (first k) :s) (<= (cs-width k) w)) (and (eq (first k) :u) (< (cs-width k) w)))
                      (values c k))
                     ((>= w 64) (values c '(:s 64)))
                     (t (sq-sext d c w) (values d (list :s w)))))))
          ((+ -)
           (if (null (cddr x))
               (destructuring-bind (c k) (arg (second x))
                 (sq-neg d c) (values d (list :s (1+ (cs-width k)))))
               (let ((parts (mapcar #'arg (rest x))))
                 (sq-mov d (first (first parts)))
                 (dolist (p (rest parts)) (if (eq (first x) '+) (sq-add d (first p)) (sq-sub d (first p))))
                 (let ((w (1+ (reduce #'max (mapcar (lambda (p) (+ (cs-width (second p)) (if (eq (first (second p)) :u) 1 0))) parts)))))
                   (values d (if (and (eq (first x) '+) (every (lambda (p) (eq (first (second p)) :u)) parts))
                                 (list :u (1- w)) (list :s w)))))))
          (*
           (destructuring-bind ((ca ka) (cb kb)) (mapcar #'arg (rest x))
             (sq-mul d ca cb)
             (values d (list (if (and (eq (first ka) :u) (eq (first kb) :u)) :u :s) (+ (cs-width ka) (cs-width kb))))))
          ((truncate rem)
           (destructuring-bind ((ca ka) (cb kb)) (mapcar #'arg (rest x))
             (let ((q (if (eq (first x) 'truncate) d nil)) (r (if (eq (first x) 'rem) d nil)))
               (cond ((and (eq (first ka) :u) (eq (first kb) :u) (<= (cs-width ka) 64) (<= (cs-width kb) 64))
                      (sq-divu q r ca cb) (values d ka))
                     ((and (cs-fits-signed ka) (cs-fits-signed kb))
                      (sq-divs q r ca cb) (values d (list :s (1+ (max (cs-width ka) (cs-width kb))))))
                     (t (cs-refuse x "a quotient of values of mixed ranges"))))))
          ((logand logior logxor)
           (let ((mask (and (eq (first x) 'logand) (or (cs-static (second x)) (cs-static (third x))))))
             (if (and mask (> mask 0) (= mask (1- (ash 1 (integer-length mask)))))
                 (destructuring-bind (c k) (arg (if (cs-static (second x)) (third x) (second x)))
                   (sq-lowbits d c (integer-length mask))
                   (values d (list :u (min (integer-length mask) (if (eq (first k) :u) (cs-width k) 64)))))
                 (destructuring-bind ((ca ka) (cb kb)) (mapcar #'arg (rest x))
                   (sq-bitwise d ca cb (ecase (first x) (logand :and) (logior :or) (logxor :xor)))
                   (values d (if (and (eq (first ka) :u) (eq (first kb) :u))
                                 (list :u (max (cs-width ka) (cs-width kb))) '(:s 64)))))))
          (ash
           (destructuring-bind (c k) (arg (second x))
             (let ((n (cs-static (third x))))
               (cond ((and n (>= n 0)) (sq-mov d c) (sq-loop n (lambda () (sq-dbl d)))
                      (values d (list (first k) (+ (cs-width k) n))))
                     (n (when (> (cs-width k) 64) (cs-refuse x "a shift right of a value wider than 64 bits"))
                        (if (eq (first k) :u) (sq-extract d c 0 (max 0 (- 64 (- n)))) (sq-shr-s d c (- n)))
                        (values d k))
                     ((and (consp (third x)) (eq (first (third x)) '-) (null (cddr (third x))))
                      (when (> (cs-width k) 64) (cs-refuse x "a shift right of a value wider than 64 bits"))
                      (sq-shr-var d c (cs-value (second (third x))) (eq (first k) :s))
                      (values d k))
                     (t (sq-shl-var d c (cs-value (third x))) (values d (list (first k) 128)))))))
          (bswap
           (let ((inner (third x)))
             (unless (and (consp inner) (eq (first inner) 'mem-read))
               (cs-refuse x "a byte swap that is not of a load"))
             (sq-load d (cs-value (third inner)) (floor (cs-static (second x)) 8))
             (values d (list :u (cs-static (second x))))))
          (mem-read
           (unless (= (cs-static (second x)) 8) (cs-refuse x "a big-endian load"))
           (sq-load d (cs-value (third x)) 1)
           (values d '(:u 8)))
          (if
           (let ((no (sq-label)) (end (sq-label)))
             (cs-test (second x) no)
             (multiple-value-bind (c k) (cs-value (third x))
               (sq-mov d c)
               (sq-jmp end)
               (sq-mark no)
               (multiple-value-bind (c2 k2) (cs-value (fourth x))
                 (sq-mov d c2)
                 (sq-mark end)
                 (values d (if (and (eq (first k) :u) (eq (first k2) :u))
                               (list :u (max (cs-width k) (cs-width k2)))
                               (list :s (1+ (max (cs-width k) (cs-width k2))))))))))
          ((= /= < <=)
           (sq-bool d (lambda (yes) (let ((no (sq-label))) (cs-test x no) (sq-jmp yes) (sq-mark no))))
           (values d '(:u 1)))
          (t (cs-refuse x "an operation SUBLEQ's lowering does not have"))))))

  (defun cs-test (x no)
    "jump to NO when test X is false; fall through when it holds"
    (unless (and (consp x) (member (first x) '(= /= < <= not)))
      (cs-refuse x "a test that is not a compare"))
    (when (eq (first x) 'not)
      (let ((yes (sq-label))) (cs-test (second x) yes) (sq-jmp no) (sq-mark yes))
      (return-from cs-test nil))
    (multiple-value-bind (ca ka) (cs-value (second x))
      (multiple-value-bind (cb kb) (cs-value (third x))
        (let ((tm (sq-temp)))
          (flet ((compare (lt-a lt-b)
                   ;; TM := 1 when LT-A < LT-B, in the right order
                   (cond ((and (cs-fits-signed ka) (cs-fits-signed kb)) (sq-lts tm lt-a lt-b))
                         ((and (eq (first ka) :u) (eq (first kb) :u) (<= (cs-width ka) 64) (<= (cs-width kb) 64))
                          (sq-ltu tm lt-a lt-b))
                         (t (cs-refuse x "a compare of values of mixed ranges")))))
            (ecase (first x)
              (= (sq-mov tm ca) (sq-sub tm cb) (sq-jnz tm no))
              (/= (sq-mov tm ca) (sq-sub tm cb) (sq-jz tm no))
              (< (compare ca cb) (sq-jz tm no))
              (<= (compare cb ca) (sq-jnz tm no))))))))

  (defun cs-npc-target (x)
    "the static target of a pc expression, or nil"
    (let ((v (cs-static x))) (and v (wrap 64 v))))

  (defun cs-lower-insn (word)
    "the code of the bitcode instruction WORD at *CS-PC*"
    (multiple-value-bind (insn fields) (cs-decode word)
      (unless insn (cs-refuse word "no instruction"))
      (let* ((name (insn-name insn)) (*cs-fields* fields) (start (sq-here))
             (npc-place `(:place (,(cs-sym 'cbc-npc) cpu))))
        (sq-temps-free)
        (cond
          ((string= name "SYS") (cs-sys (cs-static (sext 32 (cdr (assoc (cs-sym 'imm) fields))))))
          ((string= name "HALT") (sq-op *sq-z* *sq-z* -1))
          (t
           (let* ((writes (reverse (guest-writes insn nil)))
                  (regs (remove-if-not (lambda (w) (and (consp (car w)) (eq (first (car w)) :reg))) writes))
                  (stores (remove-if-not (lambda (w) (equal (car w) '(:effect mem-write))) writes))
                  (npc (cdr (assoc npc-place writes :test #'equal)))
                  (other (remove-if (lambda (w) (or (member w regs) (member w stores) (equal (car w) npc-place)
                                                    (member (car w) `((:effect raise) (:effect ,(cs-sym 'cbc-pc)))
                                                            :test #'equal)))
                                    writes))
                  (vals nil))
             (when other (cs-refuse (car (first other)) (format nil "~A writes a place SUBLEQ's lowering does not have" name)))
             (dolist (s stores)
               (destructuring-bind (op n addr v) (cdr s)
                 (declare (ignore op))
                 (let ((n (cs-static n)))
                   (sq-store (cs-value addr)
                             (cs-value (if (and (consp v) (eq (first v) 'bswap)) (third v) v))
                             (floor n 8)))))
             ;; every value first, then the writes: they read the old registers
             (dolist (r regs)
               (let ((c (cs-value (cdr r))) (tm (sq-temp)))
                 (sq-mov tm c)
                 (push (cons (cs-static (second (car r))) tm) vals)))
             (let ((jump nil))
               (when npc
                 (if (and (consp npc) (eq (first npc) 'if) (equal (fourth npc) `(,(cs-sym 'cbc-npc) cpu)))
                     (let ((to (cs-npc-target (third npc))) (no (sq-label)))
                       (unless to (cs-refuse npc "a conditional jump to a computed address"))
                       (cs-test (second npc) no)
                       (dolist (v vals) (sq-mov (cs-reg (car v)) (cdr v)))
                       (sq-jmp (cs-pc-label to))
                       (sq-mark no))
                     (setq jump npc)))
               (dolist (v vals) (sq-mov (cs-reg (car v)) (cdr v)))
               (when jump
                 (let ((to (cs-npc-target jump)))
                   (if to
                       (sq-jmp (cs-pc-label to))
                       (sq-jump-ind (cs-value jump) (- +cs-mem+ +cs-stop+)))))))))
        (let ((e (or (assoc name *cs-stats*) (car (push (list name 0 0) *cs-stats*)))))
          (incf (second e)) (incf (third e) (- (sq-here) start))))))

  (defun cs-sys (k)
    "the system call K (the header)"
    (let ((r0 (cs-reg 0)) (r1 (cs-reg 1)) (r2 (cs-reg 2)))
      (cond ((= k 0) (sq-op *sq-z* *sq-z* -1))
            ((= k 2)
             (let ((a (sq-temp)) (b (sq-temp)))
               (sq-mov a r1)
               (sq-loop-cell r2 (lambda ()
                                  (sq-clr b) (sq-deref-add b a) (sq-op b -1)
                                  (sq-add a *sq-one*)))
               (sq-mov r0 r2)))
            (t (sq-mov r0 (sq-const -38))))))

  (defun cbc-sq-program (image base entry &key (arg 0))
    "the cells of a SUBLEQ program (sq64, from cell 0) that runs the bitcode IMAGE (64-bit words from
     address BASE) from address ENTRY, r0 ARG, until the entry returns or calls exit"
    (let* ((end (+ base (* 8 (length image))))
           (table-size (- end +cs-stop+))
           (*cs-regs* (make-hash-table)) (*cs-pc-labels* (make-hash-table)))
      (setq *cs-stats* nil *cs-refused* nil)
      (sq-reset (+ +cs-mem+ table-size))
      (let ((start (sq-here)))
        (sq-mov (cs-reg 255) (sq-const +cs-stack+))
        (sq-mov (cs-reg 254) (sq-const +cs-stop+))
        (sq-mov (cs-reg 0) (sq-const arg))
        (sq-jmp (cs-pc-label entry))
        (sq-mark (cs-pc-label +cs-stop+))
        (sq-op *sq-z* *sq-z* -1)
        ;; every word as code; a word that is data, or is never reached, costs only its cells
        (loop for w across image for pc from base by 8
              do (let ((*cs-pc* pc))
                   (sq-mark (cs-pc-label pc))
                   ;; a word that does not lower (data, or an operation refused) halts at -2 when
                   ;; it runs: its partial code is taken back
                   (let ((n *sq-n*))
                     (unless (and (cs-decode w)
                                  (let ((r (catch 'cs-refused (cs-lower-insn w) t)))
                                    (or (eq r t) (progn (push (list pc r) *cs-refused*) nil))))
                       (setq *sq-n* n)
                       (sq-op *sq-z* *sq-z* -2)))))
        (let* ((code (sq-link))
               (mem (make-array +cs-mem+ :initial-element 0)))
          (setf (aref mem 0) 0 (aref mem 1) 0 (aref mem 2) start)
          (loop for w across image for i from 0
                do (dotimes (b 8) (setf (aref mem (+ base (* 8 i) b)) (ldb (byte 8 (* 8 b)) w))))
          (let ((table (make-array table-size :initial-element (gethash (cs-pc-label +cs-stop+) *sq-labels*))))
            (maphash (lambda (pc l)
                       (when (and (>= pc +cs-stop+) (< pc end))
                         (setf (aref table (- pc +cs-stop+)) (gethash l *sq-labels*))))
                     *cs-pc-labels*)
            (append (coerce mem 'list) (coerce table 'list) code)))))))
