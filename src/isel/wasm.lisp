;;;; wasm.lisp - WebAssembly as an isel host: stack slots named, from the DEFWASM semantics.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The host layer of src/isa/wasm (docs/isa.md, "As a host"), following the
;;;; JVM's (jvm.lisp): wasm is a stack machine, so an instruction has no
;;;; register fields, and its writes read through symexec are a move of SP and
;;;; of slots at offsets from SP or LP:
;;;;
;;;;   i32.add  sp <- sp - 1, slot[sp - 2] <- slot[sp - 2] + slot[sp - 1]
;;;;   i32.const sp <- sp + 1, slot[sp] <- 42
;;;;   local.get sp <- sp + 1, slot[sp] <- slot[lp + index]
;;;;
;;;; The slot file is the GPR file (state.lisp, :role :gpr). WASM-STACK-NORMAL
;;;; names the slots: the operand k below the top before the instruction
;;;; (slot[sp - k]) is Sk, the one pushed at sp + k is Pk, a local at lp + n is
;;;; Ln, a local at lp + FIELD is that field.
;;;;
;;;; The index arithmetic is wasm's own: a write index is
;;;; (wrap 16 (wrap 32 (- sp k))) and a read one (wrap 16 (- sp k)), so
;;;; WASM-UW strips the wrapping before the place is named.
;;;;
;;;; The pair wasm -> wasm (wasmwasm.lisp) prints the coverings and verifies
;;;; each plan on samples: the emission of a stack host's plan is not checked.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(wasm-stack-normal wasm-slot-place wasm-insn-result wasm-tiles
            wasm-moves wasm-host wasm-why-not))

  ;; the wasm exception slot is the pair's trap place (front.lisp's
  ;; *TRAP-GUESTS*): a trap is a condition of the plan, not a write
  (pushnew 'isa.wasm::wasm *trap-guests*)

  (defun wasm-symexec (insn)
    "INSN's writes and traps, the wasm state viewed as slots, its exception
     as the trap place and its accessors as pure readers"
    (let* ((*sx-state-view* t)
           (*trap-place* *guest-trap-place*)
           (*pure-fns* (guest-readers (insn-isa insn))))
      ;; no exception on entry: the guard of every update and the trap split
      (guest-writes insn (append (guest-assumptions insn) '(((isa.wasm:wasm-exc cpu) . 0))) :traps t)))

  (defun wasm-sym (name) (intern name :isa.wasm))

  (defun wasm-rf-p (x name)
    (and (consp x) (eq (car x) :rf) (string= (symbol-name (second x)) name)))

  (defun wasm-uw (x)
    "X with the (wrap N ...) layers of an index removed"
    (if (and (consp x) (eq (car x) 'wrap) (integerp (second x)))
        (wasm-uw (third x))
        x))

  (defun wasm-slot-place (idx)
    "the register a stack slot index names: Sk (operand k below the top), Pk
     (the k-th pushed), Ln or a local's field; nil for another index"
    (let ((y (wasm-uw idx)))
      (cond
        ((wasm-rf-p y "SP") (wasm-sym "P0"))
        ((and (consp y) (eq (car y) '+))
         (let ((base (wasm-uw (second y))) (k (wasm-uw (third y))))
           (cond ((wasm-rf-p base "SP")
                  (if (integerp k)
                      (if (< k 0) (wasm-sym (format nil "S~D" (- k))) (wasm-sym (format nil "P~D" k)))
                      nil))
                 ((wasm-rf-p base "LP")
                  (if (integerp k)
                      (wasm-sym (format nil "L~D" k))
                      (if (symbolp k) k nil)))
                 (t (let ((o (wasm-sp-expr y)))
                      (and o (if (< o 0) (wasm-sym (format nil "S~D" (- o))) (wasm-sym (format nil "P~D" o)))))))))
        ((and (consp y) (eq (car y) '-) (wasm-rf-p (second y) "SP") (integerp (third y)))
         (wasm-sym (format nil "S~D" (third y))))
        (t (let ((o (wasm-sp-expr y)))
             (and o (if (< o 0) (wasm-sym (format nil "S~D" (- o))) (wasm-sym (format nil "P~D" o)))))))))

  (defun wasm-stack-normal (x)
    "X with every slot read or written at a fixed offset from sp or lp
     written (:reg NAME) (WASM-SLOT-PLACE)"
    (cond ((atom x) x)
          ((eq (car x) 'quote) x)
          ((and (eq (car x) :reg) (wasm-slot-place (second x)))
           (list :reg (wasm-slot-place (second x))))
          (t (cons (car x) (mapcar #'wasm-stack-normal (cdr x))))))

  (defun wasm-sp-expr (x)
    "the constant offset of SP in X, nil when it is not constant"
    (let ((y (if (and (consp x) (eq (car x) 'wrap)) (third x) x)))
      (cond ((wasm-rf-p y "SP") 0)
            ((integerp y) y)
            ((and (consp y) (eq (car y) '+))
             (let ((a (wasm-sp-expr (second y))) (b (wasm-sp-expr (third y))))
               (if (and a b) (+ a b) nil)))
            ((and (consp y) (eq (car y) '-))
             (let ((a (wasm-sp-expr (second y))) (b (wasm-sp-expr (third y))))
               (if (and a b) (- a b) nil)))
            ((and (consp y) (eq (car y) '1+))
             (let ((a (wasm-sp-expr (second y)))) (and a (+ a 1))))
            ((and (consp y) (eq (car y) '1-))
             (let ((a (wasm-sp-expr (second y)))) (and a (- a 1))))
            (t nil))))

  (defun wasm-sp-delta (w)
    "the move of sp among the writes W ((place . value) ...): its delta, 0
     when sp is not written, nil when it is not a constant move"
    (let ((s (find-if (lambda (x) (and (consp (car x)) (eq (caar x) :place) (wasm-rf-p (second (car x)) "SP")))
                      w)))
      (if s (wasm-sp-expr (cdr s)) 0)))

  (defun wasm-other-state-p (x)
    "READS-OTHER-STATE-P, but the stack pointer is the plan's own stack
     discipline (:pops and :delta), not state it does not name"
    (let ((y (wasm-stack-normal x)))
      (and (consp y)
           (not (eq (car y) 'quote))
           (not (wasm-rf-p y "SP"))
           (or (member (car y) '(:rf :flag))
               (some #'wasm-other-state-p y)))))

  (defun wasm-why-not (insn)
    "-> nil when INSN gives a tile or a move (WASM-INSN-RESULT), else why not:
     :sp (sp moves by an amount not constant), :writes (more than one place),
     :control (npc or pc), :state (it reads state the plan does not name),
     :unknown (symexec cannot see it)"
    (multiple-value-bind (w traps) (wasm-symexec insn)
      (let* ((d (wasm-sp-delta w))
             (rest (remove-if (lambda (x) (and (consp (car x)) (eq (caar x) :place) (wasm-rf-p (second (car x)) "SP")))
                              w))
             (key (car (first rest))) (e (cdr (first rest))))
        (cond ((some (lambda (x) (or (eq (cdr x) :unknown)
                                    (and (consp (car x)) (eq (caar x) :effect) (not (eq (second (car x)) 'mem-write)))))
                     rest)
               (if (some (lambda (x) (and (consp (car x)) (eq (caar x) :effect) (not (eq (second (car x)) 'mem-write))))
                         rest)
                   :control :unknown))
              ((some (lambda (x) (and (consp (car x)) (eq (caar x) :place) (not (wasm-rf-p (second (car x)) "SP")))) rest)
               :control)
              ((null d) :sp)
              ((/= (length rest) 1) :writes)
              ((member :unknown traps) :unknown)
              ((or (reads-other-state-p (wasm-stack-normal e))
                   (some #'wasm-other-state-p traps)
                   (and (eq (car key) :reg) (not (wasm-slot-place (second key)))))
               :state)
              ((not (or (eq (car key) :reg)
                        (and (eq (car key) :effect) (eq (second key) 'mem-write) (consp e))))
               :writes)
              (t nil)))))

  (defun wasm-insn-result (insn)
    "-> the key of INSN's one write besides sp ((:reg NAME) or
     (:effect mem-write)), its value and trap conditions with the slots named,
     and sp's delta; nil when WASM-WHY-NOT says why not"
    (unless (wasm-why-not insn)
      (multiple-value-bind (w traps) (wasm-symexec insn)
        (let* ((rest (remove-if (lambda (x) (and (consp (car x)) (eq (caar x) :place)
                                                  (wasm-rf-p (second (car x)) "SP")))
                                w))
               (key (car (first rest))))
          (values (if (eq (car key) :reg) (list :reg (wasm-slot-place (second key))) key)
                  (wasm-stack-normal (cdr (first rest)))
                  (mapcar #'wasm-stack-normal traps)
                  (wasm-sp-delta w))))))

  (defun wasm-slot-offset (name)
    "the offset from sp a slot name means: Sk is -k, Pk is +k"
    (let* ((n (symbol-name name)) (k (parse-integer n :start 1)))
      (if (char= (char n 0) #\S) (- k) k)))

  (defun wasm-top-p (key delta)
    "does the write KEY, with sp moved by DELTA, leave its value as the new
     top of the stack (slot[sp + delta - 1])? The names are one view: S0 is P0."
    (and (eq (car key) :reg)
         (= (wasm-slot-offset (second key)) (- delta 1))))

  (defun wasm-operands (x)
    "the stack operands (:reg Sk) X reads, deepest first, then the others"
    (let ((regs nil))
      (labels ((walk (y) (cond ((atom y) nil)
                               ((eq (car y) 'quote) nil)
                               ((eq (car y) :reg) (pushnew (second y) regs))
                               (t (mapc #'walk (cdr y))))))
        (walk x))
      (flet ((depth (r) (let ((n (symbol-name r)))
                          (if (char= (char n 0) #\S) (parse-integer n :start 1) -1))))
        (sort regs #'> :key #'depth))))

  (defun wasm-tile (insn)
    "the tile of INSN: an operation whose result is the new top, or a store;
     nil for others (WASM-MOVES has the writes of a local)"
    (multiple-value-bind (key e traps delta) (wasm-insn-result insn)
      (when (and key (or (eq (car key) :effect) (wasm-top-p key delta)))
        (let* ((store (eq (car key) :effect))
               (*uwidth-leaf* (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) 128)
                                                ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                                (t nil))))
               (body (if store
                         (list (first e) (second e) (simp (third e)) (simp `(wrap ,(second e) ,(fourth e))))
                         (simp `(wrap 128 ,e))))
               (tr (mapcar (lambda (x) (simp `(b2i ,x))) traps))
               (regs (wasm-operands (list body tr)))
               (imms (loop for f in (insn-fields insn)
                           when (or (tree-has (first f) body) (tree-has (first f) tr)) collect f))
               (vars (mapcar (lambda (r) (cons (list :reg r) r)) regs)))
          (list :op (insn-name insn)
                :rkind (if store :effect :v128)
                :params (append regs (mapcar #'first imms))
                :okinds (append (mapcar (lambda (r) (declare (ignore r)) :v128) regs)
                                (mapcar (lambda (f) (list :field (third f))) imms))
                :body (sublis vars body :test #'equal)
                :traps (sublis vars tr :test #'equal)
                :pops (count-if (lambda (r) (char= (char (symbol-name r) 0) #\S)) regs)
                :delta delta)))))

  (defvar *wasm-tiles* (make-hash-table :test 'eq) "a model's ISA -> its tiles")

  (defun wasm-tiles (isa)
    "the stack tiles of wasm model ISA"
    (or (gethash isa *wasm-tiles*)
        (setf (gethash isa *wasm-tiles*) (remove nil (mapcar #'wasm-tile (isa-insn-list isa))))))

  (defun wasm-moves (isa)
    "the instructions of ISA whose one write is a local: (name local value)"
    (loop for i in (isa-insn-list isa)
          for (key e) = (multiple-value-list (wasm-insn-result i))
          when (and key (eq (car key) :reg) (not (wasm-tile i)))
            collect (list (insn-name i) (second key) e)))

  (defun wasm-result-width (insn)
    "the bit width a wasm instruction's result is declared at: 32, 64 or 128"
    (let* ((row (gethash (string-downcase (symbol-name (insn-name insn))) isa.wasm::*by-name*))
           (key (and row (fifth row)))
           (fam (and key (first key)))
           (ty (and key (second key))))
      (cond
        ;; the vector families' result types ([WASM3] 3.0, the Instr_ok rules
        ;; of specification/wasm-3.0/2.3-validation.instructions.spectec): a
        ;; shape operation gives v128, a test or bitmask gives i32, an extract
        ;; gives its lane's scalar
        ((member fam '(:vvunop :vvbinop :vvternop :vunop :vbinop :vternop :vrelop :vshiftop
                       :vswizzlop :vshuffle :vcvtop :vnarrow :vextbinop :vextunop :vextternop
                       :vsplat :vreplace_lane :vload :vload_lane :vconst :vload_splat))
         128)
        ((member fam '(:vvtestop :vtestop :vbitmask)) 32)
        ((eq fam :vextract_lane) (if (member ty '(:i64 :f64)) 64 32))
        ((member ty '(:i32 :f32)) 32)
        ((member ty '(:i64 :f64)) 64)
        (t 128))))

  (defun wasm-narrow (e w)
    "E viewed at W bits: the wraps wider than W stripped, then one W-bit wrap.
     The upper bits of a wasm slot are unspecified for a narrower result
     [WASMSPEC], so this is the view a narrower host computation fills"
    (let ((x e) (done nil))
      (loop while (and (not done) (consp x) (eq (car x) 'wrap) (integerp (second x)))
            do (if (>= (second x) w) (setq x (third x)) (setq done t)))
      (simp `(wrap ,w ,x))))

  (defun wasm-host-result (insn)
    "-> the register INSN writes (nil for a store), its value at the declared
     result width, and trap conditions; nil when it has no such result"
    (multiple-value-bind (key e traps) (wasm-insn-result insn)
      (when key
        (let* ((w (wasm-result-width insn))
               ;; the slots this instruction reads are W-bit values here
               (*uwidth-leaf* (lambda (x) (cond ((and (consp x) (eq (car x) :reg)) w)
                                               ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                               (t nil)))))
          (values (if (eq (car key) :reg) (second key) nil)
                  (if (eq (car key) :reg)
                      (wasm-narrow e w)
                      (list (first e) (second e) (simp (third e)) (simp `(wrap ,(second e) ,(fourth e)))))
                  (mapcar (lambda (tr) (simp `(b2i ,tr))) traps))))))

  (defun wasm-host-tilings (guest host)
    "for each instruction of model GUEST with one result: (name cost plan dest
     guards traps), cost and plan nil when the tiles of host layer HOST cover none"
    (insn-pair-tilings guest (isel-host host) :result #'wasm-host-result
                       :uwidth (lambda (insn)
                                 (lambda (x)
                                   (cond ((and (consp x) (eq (car x) :reg))
                                          (wasm-result-width insn))
                                         ((symbolp x) (third (find x (insn-fields insn) :key #'first)))
                                         (t nil))))))

  (defun print-wasm-host (guest host)
    "every plan of GUEST on HOST (a host layer), and why the others have none"
    (let ((ts (wasm-host-tilings guest host)) (*print-pretty* nil))
      (format t "~(~A -> ~A~):~%" guest host)
      (dolist (x ts)
        (when (second x)
          (format t "~(~A~) [~D] -> ~(~A~): ~{ ~(~A~)~}~@[ when~{ ~(~A~)~}~]~%"
                  (first x) (second x) (or (fourth x) "memory") (plan-ssa (third x)) (fifth x))))
      (format t "~(~A~): ~D instructions with one result, ~D covered, none verified~%"
              guest (length ts) (count-if #'second ts))
      (format t "not covered:~{ ~(~A~)~}~%" (mapcar #'first (remove-if #'second ts)))))

  (defun wasm-host (isa)
    "the host table (tile.lisp) of wasm model ISA: its stack tiles, every
     tile 1 (2 for one that can trap)"
    (list :tiles (lambda () (wasm-tiles isa)) :leaf-p #'insn-leaf-p
          :cost (lambda (op kind)
                  (declare (ignore kind))
                  (let ((tl (find op (wasm-tiles isa) :key (lambda (x) (getf x :op)))))
                    (if (and tl (getf tl :traps)) 2 1)))
          :operand #'insn-operand-value)))
