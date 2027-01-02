;;;; stackexp.lisp - a stack machine's writes read as stack slots and byte-stack tiles, for a tile builder.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A stack host's description is read here as data: which register file is the pointer, which places are
;;;; slots, what an instruction pushes and what it removes. The tile builder (isel's host-stack.lisp) gives
;;;; the writes, and as functions its own simplifier and its test for state that no operand carries.
;;;;
;;;; A byte stack is bytes of a memory below a pointer of 8 bits: STACKS is ((pointer-name base-constant) ...),
;;;; the first one the primary stack. A value is one byte, or two with the high one below.

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(stack-host-spec stack-host-sym stack-rf-p stack-slot-place stack-normal stack-sp-delta
            stack-value-writes stack-other-state-p stack-operands stack-top-p stack-writes-why-not
            byte-stack-offset byte-stack-tile byte-stack-cover-tiles))

  ;;; ---- slot stacks --------------------------------------------------------------------------------

  (defun stack-host-spec (&key package (sp "SP") bases (default-width 32) stacks tag coercions)
    "Create a stack-host descriptor with its own per-ISA tile caches."
    (list :package package
          :sp sp
          :tag tag
          :coercions coercions
          :bases bases
          :default-width default-width
          :stacks stacks
          :tiles (make-hash-table :test 'eq)
          :tile-index (make-hash-table :test 'eq)))

  (defun stack-top-p (spec key delta)
    "True when KEY writes slot[sp + DELTA - 1] (the new top of stack)."
    (and (eq (car key) :reg)
         (eq (second key)
             (let ((k (+ delta -1)))
               (stack-host-sym spec (if (< k 0) (format nil "S~D" (- k)) (format nil "P~D" k)))))))

  (defun stack-writes-why-not (spec w traps)
    "Return nil when writes W and TRAPS form a slot-stack tile or move for SPEC, else reason keyword."
    (let* ((sp (getf spec :sp))
           (d (stack-sp-delta spec w))
           (rest (stack-value-writes spec w))
           (key (car (first rest)))
           (e (cdr (first rest))))
      (cond ((some (lambda (x) (or (eq (cdr x) :unknown)
                                   (and (consp (car x)) (eq (caar x) :effect)
                                        (not (eq (second (car x)) 'mem-write)))))
                   rest)
             (if (some (lambda (x) (and (consp (car x)) (eq (caar x) :effect)
                                        (not (eq (second (car x)) 'mem-write))))
                       rest)
                 :control :unknown))
            ((some (lambda (x) (and (consp (car x)) (eq (caar x) :place)
                                    (not (stack-rf-p (second (car x)) sp))))
                   rest)
             :control)
            ((null d) :sp)
            ((/= (length rest) 1) :writes)
            ((member :unknown traps) :unknown)
            ((or (stack-other-state-p spec (stack-normal spec e))
                 (some (lambda (tr) (stack-other-state-p spec (stack-normal spec tr))) traps)
                 (and (eq (car key) :reg) (not (stack-slot-place spec (second key)))))
             :state)
            ((not (or (eq (car key) :reg)
                      (and (eq (car key) :effect) (eq (second key) 'mem-write) (consp e))))
             :writes)
            (t nil))))

  (defun stack-host-sym (spec name)
    (intern name (getf spec :package)))

  (defun stack-rf-p (x name)
    (and (consp x) (eq (car x) :rf) (string= (symbol-name (second x)) name)))

  (defun stack-slot-place (spec idx)
    "Map (wrap 16 (+ (:rf SP/base) k)) or bare (:rf SP/base) to Sk, Pk, prefix<k>, or field symbol; nil otherwise."
    (let ((y (if (and (consp idx) (eq (car idx) 'wrap) (eql (second idx) 16)) (third idx) idx)))
      (when (and (consp y) (eq (car y) :rf))
        (setq y `(+ ,y 0)))
      (when (and (consp y) (eq (car y) '+) (= (length y) 3))
        (let ((base (second y)) (k (third y)))
          (when (and (consp base) (eq (car base) 'wrap) (eql (second base) 16))
            (return-from stack-slot-place nil))
          (if (stack-rf-p base (getf spec :sp))
              (when (integerp k)
                (stack-host-sym spec (if (< k 0) (format nil "S~D" (- k)) (format nil "P~D" k))))
              (loop for entry in (getf spec :bases)
                    when (stack-rf-p base (car entry))
                      return (cond ((integerp k)
                                    (stack-host-sym spec (format nil "~A~D" (cdr entry) k)))
                                   ((symbolp k) k)
                                   (t nil))))))))

  (defun stack-normal (spec x)
    "Rewrite fixed stack/slot expressions in X as (:reg NAME), normalized :tag slots,
     and declared :coercions per SPEC."
    (let ((tg (getf spec :tag))
          (co (getf spec :coercions)))
      (cond ((atom x) x)
            ((eq (car x) 'quote) x)
            ((and (eq (car x) :reg) (stack-slot-place spec (second x)))
             (list :reg (stack-slot-place spec (second x))))
            ((and (eq (car x) :rf) tg (string= (symbol-name (second x)) tg)
                  (third x) (stack-slot-place spec (third x)))
             (list 'core::dyn-tag (list :reg (stack-slot-place spec (third x)))))
            ((and co (symbolp (car x)) (assoc (symbol-name (car x)) co :test #'string=))
             (cons (cdr (assoc (symbol-name (car x)) co :test #'string=))
                   (mapcar (lambda (sub) (stack-normal spec sub)) (cdr x))))
            (t (cons (car x) (mapcar (lambda (sub) (stack-normal spec sub)) (cdr x)))))))

  (defun stack-other-state-p (spec x)
    "True when X reads (:rf ...) or (:flag ...) other than SPEC's parallel :tag file."
    (let ((tg (getf spec :tag)))
      (labels ((walk (y)
                 (and (consp y) (not (eq (car y) 'quote))
                      (cond ((and (eq (car y) :rf) tg (string= (symbol-name (second y)) tg)) nil)
                            ((member (car y) '(:rf :flag)) t)
                            (t (some #'walk y))))))
        (walk x))))

  (defun stack-sp-offset (sp v)
    "Constant offset added to SP in V (unwrapping nested 16-bit WRAP/+), or nil."
    (cond ((stack-rf-p v sp) 0)
          ((and (consp v) (eq (car v) 'wrap) (eql (second v) 16))
           (stack-sp-offset sp (third v)))
          ((and (consp v) (eq (car v) '+) (integerp (third v)))
           (let ((inner (stack-sp-offset sp (second v))))
             (when inner (+ inner (third v)))))
          (t nil)))

  (defun stack-value-writes (spec w)
    "Filter out writes to SPEC's stack pointer and optional parallel tag register file."
    (let ((sp (getf spec :sp))
          (tg (getf spec :tag)))
      (remove-if (lambda (x) (and (consp (car x)) (eq (caar x) :place)
                                  (or (stack-rf-p (second (car x)) sp)
                                      (and tg (stack-rf-p (second (car x)) tg)))))
                 w)))

  (defun stack-sp-delta (spec w)
    "Constant delta of SPEC's stack pointer in writes W; 0 if unwritten, nil if dynamic."
    (let* ((sp (getf spec :sp))
           (s (find-if (lambda (x) (and (consp (car x)) (eq (caar x) :place)
                                        (stack-rf-p (second (car x)) sp)))
                       w)))
      (if (null s)
          0
          (stack-sp-offset sp (cdr s)))))

  (defun stack-operands (x)
    "Stack operands (:reg Sk) read by X, sorted deepest first, then remaining regs."
    (let ((regs nil))
      (labels ((walk (y) (cond ((atom y) nil)
                               ((eq (car y) 'quote) nil)
                               ((eq (car y) :reg) (pushnew (second y) regs))
                               (t (walk (car y)) (walk (cdr y))))))
        (walk x))
      (flet ((depth (r) (let ((n (symbol-name r)))
                          (if (and (> (length n) 1) (char= (char n 0) #\S)
                                   (every #'digit-char-p (subseq n 1)))
                              (parse-integer n :start 1)
                              -1))))
        (sort regs #'> :key #'depth))))

  ;;; ---- byte stacks --------------------------------------------------------------------------------

  (defun byte-stack-signed (k)
    "K mod 256 as an offset from the pointer, -128 to 127"
    (- (mod (+ k 128) 256) 128))

  (defun byte-stack-offset (x sp)
    "K, -128 to 127, when X is SP + K mod 256 (SP the pointer register's name), else nil"
    (cond ((stack-rf-p x sp) 0)
          ((and (consp x) (eq (car x) 'wrap) (eql (second x) 8)) (byte-stack-offset (third x) sp))
          ((and (consp x) (member (car x) '(+ -)) (= (length x) 3) (integerp (third x)))
           (let ((k (byte-stack-offset (second x) sp)))
             (and k (byte-stack-signed (funcall (if (eq (car x) '+) #'+ #'-) k (third x))))))))

  (defun byte-stack-address (a sp base)
    "the offset of address A in the stack at BASE (a constant's name) with pointer SP, else nil"
    (let ((y (if (and (consp a) (eq (car a) 'wrap)) (third a) a)))
      (and (consp y) (eq (car y) '+) (= (length y) 3) (symbolp (second y)) (string= (symbol-name (second y)) base)
           (byte-stack-offset (third y) sp))))

  (defun byte-stack-operands (x sp base package)
    "X with its reads of the bytes below the pointer made operands: -> the expression and
     ((name width offset) ...), deepest first; :no when X reads any other memory"
    (let ((found nil) (other nil))
      (labels ((byte-at (y)
                 (let ((k (and (consp y) (eq (car y) 'mem-read) (eql (second y) 8)
                               (byte-stack-address (third y) sp base))))
                   (and k (< k 0) k)))
               (operand (width off)
                 (let ((hit (find-if (lambda (o) (and (= (second o) width) (= (third o) off))) found)))
                   (unless hit
                     (setq hit (list (intern (format nil "S~D~:[~;W~]" (- off) (= width 16)) package) width off))
                     (push hit found))
                   (list :reg (first hit))))
               (walk (y)
                 (cond ((atom y) y)
                       ((eq (car y) 'quote) y)
                       ((and (eq (car y) 'logior) (= (length y) 3) (consp (second y)) (eq (car (second y)) 'ash)
                             (eql (third (second y)) 8) (byte-at (second (second y))) (byte-at (third y))
                             (= (byte-at (third y)) (1+ (byte-at (second (second y))))))
                        (operand 16 (byte-at (second (second y)))))
                       ((byte-at y) (operand 8 (byte-at y)))
                       ((eq (car y) 'mem-read) (setq other t) y)
                       (t (mapcar #'walk y)))))
        (let ((e (walk x)))
          (if other :no (values e (sort found #'< :key #'third)))))))

  (defun byte-stack-unwrap (x)
    (if (and (consp x) (eq (car x) 'wrap) (eql (second x) 8)) (third x) x))

  (defun byte-stack-result (stacks w)
    "the value writes W push: -> (pointer-name base expression width delta), or nil when W is anything but one
     new value of one or two bytes on top of one stack"
    (let ((stack nil) (delta nil) (bytes nil))
      (dolist (x w)                     ; latest first: the first write of a place or an address stands
        (let ((key (car x)) (e (cdr x)))
          (cond ((and (consp key) (eq (car key) :place))
                 (let ((s (find-if (lambda (s) (stack-rf-p (second key) (first s))) stacks)))
                   (unless (and s (or (null stack) (eq s stack))) (return-from byte-stack-result nil))
                   (setq stack s)
                   (unless delta
                     (setq delta (or (byte-stack-offset e (first s)) (return-from byte-stack-result nil))))))
                ((and (consp key) (eq (car key) :effect) (eq (second key) 'mem-write) (consp e) (eql (second e) 8))
                 (let* ((s (find-if (lambda (s) (byte-stack-address (third e) (first s) (second s))) stacks))
                        (off (and s (byte-stack-address (third e) (first s) (second s)))))
                   (unless (and s (or (null stack) (eq s stack))) (return-from byte-stack-result nil))
                   (setq stack s)
                   (unless (assoc off bytes) (push (cons off (byte-stack-unwrap (fourth e))) bytes))))
                (t (return-from byte-stack-result nil)))))
      (when (and delta (<= 1 (length bytes) 2))
        (let ((lo (cdr (assoc (byte-stack-signed (1- delta)) bytes)))
              (hi (cdr (assoc (byte-stack-signed (- delta 2)) bytes))))
          (cond ((null lo) nil)
                ((= (length bytes) 1) (list (first stack) (second stack) lo 8 delta))
                ((and hi (equal (byte-stack-unwrap hi) `(ash ,lo -8)))
                 (list (first stack) (second stack) lo 16 delta)))))))

  (defun byte-stack-covers-p (operands n)
    "do OPERANDS, deepest first, take each of the N bytes below the pointer once?"
    (let ((at (- n)))
      (dolist (o operands (= at 0))
        (unless (= (third o) at) (return nil))
        (incf at (floor (second o) 8)))))

  (defun byte-stack-unknown-p (x)
    (or (eq x :unknown) (and (consp x) (some #'byte-stack-unknown-p x))))

  (defun byte-stack-tile (stacks op writes traps fields package other-state-p simplify)
    "tile plist of instruction OP on a byte-stack machine from its WRITES and TRAPS, else nil. FIELDS are its
     word's, PACKAGE the operand names'. OTHER-STATE-P says that an expression reads state no operand carries;
     SIMPLIFY takes the expression and ((operand . width) ...). :stack names the pointer, :delta its change,
     :keep that it reads operands and removes none; an operand SnW is the two bytes from n below the pointer,
     Sn the one byte. An instruction that removes a byte it does not read (NIP) is no tile: a tile removes its
     operands, and nothing else"
    (let ((r (and (null traps) (byte-stack-result stacks writes))))
      (when r
        (destructuring-bind (sp base e width delta) r
          (multiple-value-bind (value operands) (byte-stack-operands e sp base package)
            (let ((removed (- (floor width 8) delta)))
              (unless (or (eq value :no)
                          (byte-stack-unknown-p value)
                          (funcall other-state-p value)
                          (< removed 0)
                          (and (> removed 0) (not (byte-stack-covers-p operands removed))))
                (let* ((regs (mapcar #'first operands))
                       (imms (remove-if-not (lambda (f) (mentions-form-p value (first f))) fields))
                       (vars (mapcar (lambda (n) (cons (list :reg n) n)) regs))
                       (raw (list 'wrap width value))
                       (body (funcall simplify raw (mapcar (lambda (o) (cons (first o) (second o))) operands))))
                  (list :op op :insn op
                        :rkind (if (= width 8) :i8 :i16)
                        :params (append regs (mapcar #'first imms))
                        :fields (mapcar #'first imms)
                        :okinds (append (mapcar (lambda (o) (if (= (second o) 8) :i8 :i16)) operands)
                                        (mapcar (lambda (f) (list :field (third f))) imms))
                        :body (sublis vars body :test #'equal)
                        :raw (let-inline (sublis vars raw :test #'equal))
                        :traps nil :stack sp :delta delta
                        :keep (and regs (= removed 0) t))))))))))

  (defun byte-stack-cover-tiles (tiles stacks)
    "the TILES a cover takes: the primary stack's that do not keep what they read. The other stack's and the
     keeping ones have the same value and cost, and only the order of the list would choose among them"
    (remove-if (lambda (tl) (or (getf tl :keep) (string/= (getf tl :stack) (first (first stacks))))) tiles)))
