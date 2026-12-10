;;;; devirt.lisp - virtual calls made known: a fold over any ISA's description, the RTTI reader's facts.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The solver strategy "devirtualisation" (docs/rec.md, "Solver
;;;; strategies"), the same for every guest. A virtual call loads the vptr
;;;; from an object, loads a slot from the vptr, and branches to it; where the
;;;; vptr is known the target is, as the vtable is read-only data
;;;; (docs/relaxations.md). Nothing here names an ISA, a compiler or a
;;;; console: what an instruction does is its description's (isel's
;;;; GUEST-WRITES, the symexec of its semantics: which register it writes,
;;;; from which registers, fields and memory reads), and what a vtable is the
;;;; ABI's object model's (src/core/abi.lisp, read by the RTTI reader of
;;;; src/core/rtti.lisp).
;;;;
;;;;   (define-rec-devirt PREFIX :isa ISA :decode DECODER :rtti RT :abi ABI)
;;;;
;;;; makes a forward fold over instructions as a translator's first pass
;;;; reads them, named from PREFIX: (PREFIX-BEGIN) at a block's start,
;;;; (PREFIX-STEP INSN PC) for each instruction -> the decision at an
;;;; indirect branch through a slot (0 none, else RT-DEVIRT's: 1 direct, 2
;;;; guarded on the vptr, 3 guarded on the slot's value; the target and the
;;;; guard in RT-TARGET, RT-GUARD), and counts. RT is the prefix of the
;;;; machine's DEFINE-RTTI. What the fold keeps, for each GPR:
;;;;
;;;;   - a value known at translation time (an instruction whose one result
;;;;     is an expression of its fields, the pc and known GPRs; a load from
;;;;     read-only data at a known address: its word);
;;;;   - a vptr: a load of a pointer at the object model's :vptr offset from a
;;;;     GPR, its value proven (a constructor's store of a vtable's address
;;;;     to that object in the block, or a word of read-only data) or seen
;;;;     (the object's address known: its word read now; the call guarded);
;;;;   - a slot: a load of a pointer at an offset from a vptr (or from a known
;;;;     vtable address), with that vptr's fact.
;;;;
;;;; A store of a known vtable address at the :vptr offset from a GPR is a
;;;; constructor's: a later vptr load from that GPR has the value, proven,
;;;; until the GPR is written or a store through another GPR (which may alias
;;;; it). Any other instruction makes the GPRs it writes unknown, all of them
;;;; when what it writes is not known. A register field holding a value the
;;;; description tests for (A64's 31 as XZR, PowerPC's r0 as 0: isel's
;;;; GUEST-REGISTER-SPECIALS) makes the result unknown.
;;;;
;;;; The decision then feeds the same call decision as any statically known
;;;; call (dethunking, an :inline hook's plan, a :via :vtable hook's slot):
;;;; the target is a guest address like a BL's. The host code of a guarded
;;;; call (compare, direct call, the indirect one where it differs) is each
;;;; host's emitter's (docs/todo.md, "Shared hooks").

(in-package :rec)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun dv-name (prefix s) (intern (format nil "~A-~A" (symbol-name prefix) s) :rec))

  (defun dv-mem-read-p (x)
    "is X a read of guest memory in core's vocabulary, (WMEM-READ n a) or (MEM-READ n a)?"
    (and (consp x) (symbolp (car x)) (member (symbol-name (car x)) '("WMEM-READ" "MEM-READ") :test #'string=)))

  (defun dv-mem-write-key-p (k)
    (and (consp k) (eq (car k) :effect) (symbolp (second k))
         (member (symbol-name (second k)) '("WMEM-WRITE" "MEM-WRITE") :test #'string=)))

  (defun dv-state-read-p (x pc)
    "does X read state other than GPRs and the pc (a form (accessor cpu)), a function's result unknown?"
    (cond ((atom x) nil)
          ((equal x pc) nil)
          ((eq (car x) :reg) nil)
          ((eq (car x) 'quote) nil)
          ((and (= (length x) 2) (symbolp (second x)) (string= (symbol-name (second x)) "CPU")) t)
          ((member (car x) '(:rf :flag :unknown)) t)
          (t (some (lambda (y) (dv-state-read-p y pc)) (cdr x)))))

  (defun dv-regs (x)
    "the GPRs X reads ((:reg F) -> F, a field or a number)"
    (cond ((atom x) nil)
          ((eq (car x) :reg) (list (second x)))
          (t (remove-duplicates (append (dv-regs (car x)) (dv-regs (cdr x))) :test #'equal))))

  (defun dv-sub (x pc kv &optional zero)
    "X with each (:reg F) the fold's value (ZERO's register 0), the pc form PC as the variable pc"
    (cond ((atom x) x)
          ((equal x pc) 'pc)
          ((eq (car x) :reg) (if (equal (second x) zero) 0 `(aref ,kv ,(second x))))
          ((eq (car x) 'quote) x)
          (t (cons (dv-sub (car x) pc kv zero) (dv-sub (cdr x) pc kv zero)))))

  (defun dv-find-read (x)
    "the memory reads in X"
    (cond ((atom x) nil)
          ((dv-mem-read-p x) (list x))
          (t (append (dv-find-read (car x)) (dv-find-read (cdr x))))))

  (defun dv-classify (insn pc)
    "what the fold makes of INSN (header), from its description: (:value F E) (:load F BITS ADDR BASE)
     (:store BITS ADDR BASE VALUE-REG) (:branch F) with :also (the other GPRs written), or (:other GPRS ALL)"
    (let* ((w (ignore-errors (isel::guest-writes insn (isel::guest-assumptions insn))))
           (w (remove-if (lambda (x) (and (consp (car x)) (eq (car (car x)) :effect) (consp (cdr x))
                                          (= (length (cdr x)) 2) (symbolp (second (cdr x)))
                                          (string= (symbol-name (second (cdr x))) "CPU")))
                         w))
           (regw (remove-if-not (lambda (x) (and (consp (car x)) (eq (car (car x)) :reg))) w))
           (npc-place (list :place (getf (find-control (insn-isa insn) nil) :npc)))
           (npc (find npc-place w :key #'car :test #'equal))
           (mw (remove-if-not (lambda (x) (dv-mem-write-key-p (car x))) w))
           (rest (remove-if (lambda (x) (or (member x regw) (eq x npc) (member x mw))) w))
           (gprs (remove-duplicates (mapcar (lambda (x) (second (car x))) regw) :test #'equal))
           (all (or (null w) (some (lambda (x) (eq (cdr x) :unknown)) w) rest)))
      (flet ((strip (e) (loop while (and (consp e) (member (car e) '(wrap ldb)) (= (length e) 3)
                                         (or (integerp (second e)) (consp (second e))))
                              do (setq e (third e)))
                         e)
             (other () (list :other gprs (and all t))))
        (cond
          (all (other))
          ;; an indirect branch: the next pc a GPR's value
          ((and npc (let ((e (strip (cdr npc)))) (and (consp e) (eq (car e) :reg) (null mw))))
           (list :branch (second (strip (cdr npc))) :also gprs))
          (npc (other))
          ;; a store of one GPR's value at an address of one GPR (a writeback of the base besides)
          ((and (= (length mw) 1) (<= (length regw) 1))
           (let* ((e (cdr (first mw))) (bits (second e)) (addr (third e)) (val (strip (fourth e)))
                  (base (dv-regs addr)))
             (if (and (integerp bits) (= (length base) 1) (consp val) (eq (car val) :reg)
                      (not (dv-state-read-p addr pc)) (null (dv-find-read addr)))
                 (list :store bits addr (first base) (second val) :also gprs)
                 (other))))
          (mw (other))
          ;; one GPR's value from one memory read at an address of one GPR (a writeback besides)
          ((and regw (<= (length regw) 2)
                (let ((loads (remove-if-not (lambda (x) (dv-find-read (cdr x))) regw)))
                  (and (= (length loads) 1)
                       (let* ((x (first loads)) (rd (dv-find-read (cdr x))))
                         (and (= (length rd) 1) (integerp (second (first rd)))
                              (= (length (dv-regs (third (first rd)))) 1)
                              (null (dv-regs (subst 0 (first rd) (cdr x) :test #'equal)))
                              (not (dv-state-read-p (third (first rd)) pc)))))))
           (let* ((x (find-if (lambda (x) (dv-find-read (cdr x))) regw)) (rd (first (dv-find-read (cdr x)))))
             (list :load (second (car x)) (second rd) (third rd) (first (dv-regs (third rd)))
                   :also (remove (second (car x)) gprs :test #'equal))))
          ;; one GPR's value, an expression of the fields, the pc and GPRs
          ((and (= (length regw) 1) (not (dv-state-read-p (cdr (first regw)) pc)) (null (dv-find-read (cdr (first regw)))))
           (list :value (second (car (first regw))) (cdr (first regw))))
          (t (other)))))))

(defmacro define-rec-devirt (prefix &key isa decode rtti abi (gprs 32))
  (let* ((isa-sym isa)
         (pc (getf (find-control isa-sym nil) :pc))
         (om (or (abi-object-model abi) (error "define-rec-devirt: the ABI ~(~A~) has no C++ object model" abi)))
         (vptr-off (getf om :vptr)) (pbits (* 8 (getf om :pointer-bytes)))
         (kn (dv-name prefix "KN")) (kv (dv-name prefix "KV")) (vp (dv-name prefix "VP")) (vf (dv-name prefix "VF"))
         (vv (dv-name prefix "VV")) (sl (dv-name prefix "SL")) (so (dv-name prefix "SO")) (sf (dv-name prefix "SF"))
         (sv (dv-name prefix "SV")) (cs (dv-name prefix "CS")) (cv (dv-name prefix "CV"))
         (counts (dv-name prefix "COUNTS"))
         (rt (lambda (s) (intern (format nil "~A-~A" (symbol-name rtti) s) (symbol-package rtti))))
         (cases nil))
    (flet ((bit (r) `(ash 1 ,r))
           (fields-of (i) (mapcar (lambda (f) `(,(first f) (ldb (byte ,(third f) ,(second f)) insn))) (insn-fields i)))
           (clear (r) `(setq ,kn (logand ,kn (lognot (ash 1 ,r))) ,vp (logand ,vp (lognot (ash 1 ,r)))
                             ,sl (logand ,sl (lognot (ash 1 ,r))) ,cs (logand ,cs (lognot (ash 1 ,r))))))
      (dolist (i (isa-insn-list isa-sym))
        (let* ((c (dv-classify i pc))
               (specials (ignore-errors (isel::guest-register-specials i)))
               (hit `(or ,@(loop for (f . ks) in specials when (symbolp f) append (mapcar (lambda (k) `(= ,f ,k)) ks))))
               (also (getf (cddr (member :also c)) :also))
               (also (if (member :also c) (second (member :also c)) nil))
               (body
                 (ecase (first c)
                   (:other (if (third c)
                               `((setq ,kn 0 ,vp 0 ,sl 0 ,cs 0))
                               (mapcar #'clear (second c))))
                   (:value
                    (destructuring-bind (f e) (rest c)
                      (let ((regs (dv-regs e)))
                        `((if (and (not ,hit) ,@(mapcar (lambda (r) `(logbitp ,r ,kn)) regs))
                              (let ((v (wrap 64 ,(dv-sub e pc kv))))
                                ,(clear f)
                                (setf (aref ,kv ,f) v)
                                (setq ,kn (logior ,kn ,(bit f))))
                              ,(clear f))))))
                   (:load
                    (destructuring-bind (f bits addr base) (subseq c 1 5)
                      `((let ((off (wrap 64 ,(dv-sub addr pc kv base))) (bk (logbitp ,base ,kn)) (bv (aref ,kv ,base))
                              (bvp (logbitp ,base ,vp)) (bvf (aref ,vf ,base)) (bvv (aref ,vv ,base))
                              (bcs (logbitp ,base ,cs)) (bcv (aref ,cv ,base)))
                          (declare (ignorable off bk bv bvp bvf bvv bcs bcv))
                          ,@(mapcar #'clear also)
                          ,(clear f)
                          (unless ,hit
                            (let ((a (wrap 64 (+ bv off))))
                              ;; a word of read-only data at a known address: a constant
                              (when (and bk (= ,bits ,pbits) (= (,(funcall rt "IN") a ,(funcall rt "RO-LO") ,(funcall rt "RO-HI") ,(floor bits 8)) 1))
                                (setf (aref ,kv ,f) (,(funcall rt "WORD") a))
                                (setq ,kn (logior ,kn ,(bit f))))
                              (when (= ,bits ,pbits)
                                (cond
                                  ;; the vptr: from the object's constructor store, or its word read now
                                  ((and (= off ,vptr-off) (or bcs bk))
                                   (let ((v (if bcs bcv (,(funcall rt "WORD") a))))
                                     (unless (= (,(funcall rt "VTABLE-OF") v) #xFFFFFFFF)
                                       (setf (aref ,vf ,f) (cond (bcs 1)
                                                                 ((= (,(funcall rt "IN") a ,(funcall rt "RO-LO") ,(funcall rt "RO-HI") ,(floor pbits 8)) 1) 1)
                                                                 (t 2))
                                             (aref ,vv ,f) v)
                                       (setq ,vp (logior ,vp ,(bit f))))))
                                  ;; a slot: from a vptr, or from a known vtable's address
                                  ((or bvp (and bk (/= (,(funcall rt "VTABLE-OF") bv) #xFFFFFFFF)))
                                   (setf (aref ,so ,f) off
                                         (aref ,sf ,f) (if bvp bvf 1)
                                         (aref ,sv ,f) (if bvp bvv bv))
                                   (setq ,sl (logior ,sl ,(bit f))))
                                  ;; a vptr through an object whose vptr is not known: the slot's vptr unknown
                                  ((= off ,vptr-off)
                                   (setf (aref ,vf ,f) 0 (aref ,vv ,f) 0)
                                   (setq ,vp (logior ,vp ,(bit f))))))))))))
                   (:store
                    (destructuring-bind (bits addr base val) (subseq c 1 5)
                      `((let ((off (wrap 64 ,(dv-sub addr pc kv base))))
                          (declare (ignorable off))
                          (if (and (not ,hit) (= ,bits ,pbits) (= off ,vptr-off) (logbitp ,val ,kn)
                                   (/= (,(funcall rt "VTABLE-OF") (aref ,kv ,val)) #xFFFFFFFF))
                              (progn (setf (aref ,cv ,base) (aref ,kv ,val)) (setq ,cs (logior ,cs ,(bit base))))
                              ;; a store through another GPR may be to the object
                              (setq ,cs (logand ,cs ,(bit base))))
                          ,@(mapcar #'clear also)))))
                   (:branch
                    (destructuring-bind (f) (subseq c 1 2)
                      `((let ((k 0))
                          (when (and (not ,hit) (logbitp ,f ,sl))
                            (setq k (,(funcall rt "DEVIRT") (aref ,sf ,f) (aref ,sv ,f) (aref ,so ,f)))
                            (setf (aref ,counts 0) (+ (aref ,counts 0) 1)
                                  (aref ,counts (+ k 1)) (+ (aref ,counts (+ k 1)) 1)))
                          ,@(mapcar #'clear also)
                          (setq result k))))))))
          (push `(,(insn-index i) (let ,(fields-of i) (declare (ignorable ,@(mapcar #'first (insn-fields i)))) ,@body))
                cases)))
      `(progn
         (declaim (type u64 ,kn ,vp ,sl ,cs) (type (simple-array u64 (,gprs)) ,kv ,vv ,so ,sv ,cv)
                  (type (simple-array u8 (,gprs)) ,vf ,sf) (type (simple-array u64 (6)) ,counts))
         (defparameter ,kn 0 "a bit for each GPR whose value is known")
         (defparameter ,kv (make-array ,gprs :element-type '(unsigned-byte 64) :initial-element 0))
         (defparameter ,vp 0 "a bit for each GPR that holds a vptr")
         (defparameter ,vf (make-array ,gprs :element-type '(unsigned-byte 8) :initial-element 0) "its fact (0 1 2)")
         (defparameter ,vv (make-array ,gprs :element-type '(unsigned-byte 64) :initial-element 0) "its value")
         (defparameter ,sl 0 "a bit for each GPR that holds a slot loaded from a vptr")
         (defparameter ,so (make-array ,gprs :element-type '(unsigned-byte 64) :initial-element 0) "its offset")
         (defparameter ,sf (make-array ,gprs :element-type '(unsigned-byte 8) :initial-element 0) "its vptr's fact")
         (defparameter ,sv (make-array ,gprs :element-type '(unsigned-byte 64) :initial-element 0) "its vptr's value")
         (defparameter ,cs 0 "a bit for each GPR an object's vptr was stored through")
         (defparameter ,cv (make-array ,gprs :element-type '(unsigned-byte 64) :initial-element 0) "that vptr")
         (defparameter ,counts (make-array 6 :element-type '(unsigned-byte 64) :initial-element 0)
           "indirect branches through a slot; of them none, direct, guarded on the vptr, guarded on the slot")
         (defun ,(dv-name prefix "BEGIN") () (setq ,kn 0 ,vp 0 ,sl 0 ,cs 0) nil)
         (defun ,(dv-name prefix "STEP") (insn pc)
           "the fold after INSN at PC (header) -> the decision at an indirect branch through a slot, 0 none"
           (declare (type u32 insn) (type u64 pc) (ignorable pc))
           (let ((result 0))
             (declare (type u8 result))
             (case (,decode insn)
               ,@(sort cases #'< :key #'car)
               (t (setq ,kn 0 ,vp 0 ,sl 0 ,cs 0)))
             result))))))
