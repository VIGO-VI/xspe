;;;; object.lisp - AVM2 scope stack, objects, arrays, properties, and calls.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(defavm2 pushscope
  (let ((tg (stack-tag -1)) (vl (stack-val -1)))
    (move-sp -1)
    (push-scope tg vl)))

(defavm2 pushwith
  (let ((tg (stack-tag -1)) (vl (stack-val -1)))
    (move-sp -1)
    (push-scope tg vl)))

(defavm2 popscope
  (when (> (avm2-sc cpu) (avm2-sb cpu))
    (setf (avm2-sc cpu) (wrap 12 (- (avm2-sc cpu) 1)))))

(defun avm2-global-scope (cpu)
  "read the outermost scope, the global object of the running script, into *AVM2-RES-...*"
  (declare (type avm2 cpu))
  (cond ((= (avm2-chain-get (avm2-chain cpu) 0) 1) 1)
        ((> (avm2-sc cpu) (avm2-sb cpu))
         (setq *avm2-res-tag* (aref (avm2-stags cpu) (avm2-sb cpu))
               *avm2-res-val* (aref (avm2-svals cpu) (avm2-sb cpu)))
         1)
        (t (setq *avm2-res-tag* +t-obj+ *avm2-res-val* (wrap 64 (avm2-globals cpu))) 1)))

(defavm2 getglobalscope
  (avm2-global-scope cpu)
  (push-tv *avm2-res-tag* *avm2-res-val*))

(defavm2 getscopeobject
  ;; the index counts the scopes that this frame pushed
  (let ((a (+ (avm2-sb cpu) (op-u8))))
    (declare (type u32 a))
    (if (< a (avm2-sc cpu))
        (push-tv (scope-tag a) (scope-val a))
        (push-tv +t-undef+ 0))))

(defavm2 getouterscope
  ;; the index counts the captured scopes from the outermost one
  (let ((idx (op-u30)))
    (avm2-chain-get (avm2-chain cpu) idx)
    (push-tv *avm2-res-tag* *avm2-res-val*)))

(defavm2 newobject
  (let* ((n (op-u30))
         (obj (avm2-make-obj cpu 0 n))
         (base (wrap 16 (- (avm2-sp cpu) (* 2 n))))
         (ok (b2i (/= obj 0))))
    (declare (type u32 n obj ok) (type u16 base))
    (when (= ok 1)
      (dotimes (i n)
        (let* ((k (wrap 16 (+ base (* 2 i)))) (v (wrap 16 (+ k 1))))
          (declare (type u16 k v))
          (when (= (avm2-obj-set cpu obj (avm2-prim-str cpu (aref (avm2-tags cpu) k) (aref (avm2-vals cpu) k))
                                 (aref (avm2-tags cpu) v) (aref (avm2-vals cpu) v))
                   0)
            (setq ok 0)))))
    (if (= ok 0)
        (raise :refused :address 1)
        (progn (setf (avm2-sp cpu) base)
               (push-tv +t-obj+ obj)))))

(defavm2 newarray
  (let* ((n (op-u30))
         (base (wrap 16 (- (avm2-sp cpu) n)))
         (arr (avm2-args-array cpu base (avm2-sp cpu))))
    (declare (type u32 n arr) (type u16 base))
    (if (= arr 0)
        (raise :refused :address 1)
        (progn (setf (avm2-sp cpu) base)
               (push-tv +t-arr+ arr)))))

;;; Operations that resolve multinames, traits, or host Flash APIs delegate cleanly to sys/flash via :unresolved / :native
(defavm2 findpropstrict (raise :unresolved :address (insn-pc)))
(defavm2 findproperty (raise :unresolved :address (insn-pc)))
(defavm2 finddef (raise :unresolved :address (insn-pc)))
(defavm2 getlex (raise :unresolved :address (insn-pc)))
(defavm2 getproperty (raise :unresolved :address (insn-pc)))
(defavm2 setproperty (raise :unresolved :address (insn-pc)))
(defavm2 initproperty (raise :unresolved :address (insn-pc)))
(defavm2 deleteproperty (raise :native :address (insn-pc)))
(defavm2 getdescendants (raise :unresolved :address (insn-pc)))
(defavm2 getsuper (raise :unresolved :address (insn-pc)))
(defavm2 setsuper (raise :unresolved :address (insn-pc)))
(defavm2 callproperty (raise :unresolved :address (insn-pc)))
(defavm2 callpropvoid (raise :unresolved :address (insn-pc)))
(defavm2 callproplex (raise :unresolved :address (insn-pc)))
(defavm2 callsuper (raise :native :address (insn-pc)))
(defavm2 callsupervoid (raise :native :address (insn-pc)))
(defavm2 constructprop (raise :unresolved :address (insn-pc)))
(defavm2 call (raise :native :address (insn-pc)))
(defavm2 construct (raise :native :address (insn-pc)))
(defavm2 constructsuper (raise :native :address (insn-pc)))
(defavm2 callmethod (raise :native :address (insn-pc)))
(defavm2 callstatic (raise :native :address (insn-pc)))
(defavm2 newclass (raise :native :address (insn-pc)))

(defavm2 newfunction
  (let ((f (avm2-make-fn cpu (avm2-abc cpu) (op-u30) (avm2-chain-capture cpu) (avm2-cls cpu) 0 0)))
    (declare (type u32 f))
    (if (= f 0) (raise :refused :address 1) (push-tv +t-fn+ f))))

(defavm2 newactivation
  ;; the body record keeps the class of its activation objects
  (let* ((b (avm2-mth cpu)) (rec (if (= b 0) 0 (mem-read 32 (+ b abc-b-run)))) (o 0))
    (declare (type u32 b rec o))
    (when (and (/= b 0) (= rec 0))
      (setq rec (avm2-traits-class cpu (avm2-abc cpu) (mem-read 32 (+ b abc-b-traits)) (mem-read 32 (+ b abc-b-ntraits))))
      (mem-write 32 (+ b abc-b-run) rec))
    (setq o (avm2-make-obj cpu rec 0))
    (if (or (= rec 0) (= o 0))
        (raise :refused :address 1)
        (push-tv +t-obj+ o))))

(defavm2 newcatch
  ;; a scope with one slot, the variable of handler I
  (let* ((i (op-u30)) (b (avm2-mth cpu)) (p (mem-read 32 (+ b abc-b-excs)))
         (rec (avm2-alloc cpu +avm2-cls-header+)) (vt (avm2-vt-new cpu 4))
         (defs (avm2-alloc-vals cpu 16)) (o 0))
    (declare (type u32 i b p rec vt defs o))
    (when (and (/= rec 0) (/= vt 0) (/= defs 0))
      (dotimes (k (+ (* 5 i) 4)) (abc-u30-at p #xFFFFFFFF) (setq p *abc-pos*))
      (avm2-mn-static cpu (avm2-abc cpu) (abc-u30-at p #xFFFFFFFF))
      (mem-write 32 (+ rec +avm2-cls-unit+) (avm2-abc cpu))
      (mem-write 32 (+ rec +avm2-cls-vt+) vt)
      (mem-write 32 (+ vt +vt-nslots+) 1)
      (mem-write 32 (+ vt +vt-defs+) defs)
      (when (/= *mn-atom* 0)
        (let ((e (avm2-vt-add cpu vt *mn-atom* *mn-ns*)))
          (declare (type u32 e))
          (mem-write 32 (+ e +ve-kind+) +vk-slot+)
          (mem-write 32 (+ e +ve-slot+) 1)
          (mem-write 32 (+ e +ve-own+) rec)))
      (setq o (avm2-make-obj cpu rec 0)))
    (if (= o 0) (raise :refused :address 1) (push-tv +t-obj+ o))))

(defavm2 getslot
  (let* ((slot (op-u30)) (tg (stack-tag -1)) (o (avm2-holder cpu tg (stack-val -1))))
    (declare (type u32 slot o))
    (cond ((= (avm2-obj-slot o slot) 1)
           (setf (stack-tag -1) *avm2-res-tag* (stack-val -1) *avm2-res-val*))
          ((or (= tg +t-undef+) (= tg +t-null+))
           (raise :type-error :address (if (= tg +t-null+) 1009 1010)))
          (t (setf (stack-tag -1) +t-undef+ (stack-val -1) 0)))))

(defmacro store-slot (o vt slot n)
  "store the top operand in slot SLOT of O and drop N operands"
  `(case (avm2-slot-store cpu ,o ,vt ,slot (stack-tag -1) (stack-val -1))
     (0 (raise :native :address (if (= (avm2-slot-type cpu ,vt ,slot) +ty-str+) 3 1)))
     (2 (raise :type-error :address 1034))
     (otherwise (move-sp ,(- n)))))

(defavm2 setslot
  (let* ((slot (op-u30)) (tg (stack-tag -2)) (vl (stack-val -2)) (o (avm2-holder cpu tg vl))
         (vt (avm2-table-of cpu tg vl)))
    (declare (type u32 slot o vt))
    (if (or (= tg +t-undef+) (= tg +t-null+))
        (raise :type-error :address (if (= tg +t-null+) 1009 1010))
        (store-slot o vt slot 2))))

(defavm2 getglobalslot
  (let ((slot (op-u30)))
    (avm2-global-scope cpu)
    (avm2-obj-slot (avm2-holder cpu *avm2-res-tag* *avm2-res-val*) slot)
    (push-tv *avm2-res-tag* *avm2-res-val*)))

(defavm2 setglobalslot
  (let ((slot (op-u30)))
    (avm2-global-scope cpu)
    (let ((o (avm2-holder cpu *avm2-res-tag* *avm2-res-val*))
          (vt (avm2-table-of cpu *avm2-res-tag* *avm2-res-val*)))
      (declare (type u32 o vt))
      (store-slot o vt slot 1))))

(defavm2 nextname
  (let ((i (avm2-to-u32 (stack-tag -1) (stack-val -1)))
        (o (avm2-holder cpu (stack-tag -2) (stack-val -2))))
    (declare (type u32 i o))
    (move-sp -2)
    (avm2-iter-name o i)
    (push-tv *avm2-res-tag* *avm2-res-val*)))

(defavm2 nextvalue
  (let ((i (avm2-to-u32 (stack-tag -1) (stack-val -1)))
        (o (avm2-holder cpu (stack-tag -2) (stack-val -2))))
    (declare (type u32 i o))
    (move-sp -2)
    (avm2-iter-value o i)
    (push-tv *avm2-res-tag* *avm2-res-val*)))

(defavm2 hasnext
  (let ((i (avm2-iter-next (avm2-holder cpu (stack-tag -2) (stack-val -2))
                           (avm2-to-u32 (stack-tag -1) (stack-val -1)))))
    (declare (type u32 i))
    (move-sp -2)
    (push-tv +t-int+ i)))

(defavm2 hasnext2
  ;; after the last property of an object come those of its prototype
  (let* ((oreg (op-u30-at (+ (insn-pc) 1)))
         (ireg (op-u30-at *abc-pos*))
         (o (avm2-holder cpu (local-tag oreg) (local-val oreg)))
         (i (avm2-iter-next o (avm2-to-u32 (local-tag ireg) (local-val ireg)))))
    (declare (type u32 oreg ireg o i))
    (loop while (and (= i 0) (/= o 0) (/= (mem 32 (+ o +avm2-obj-proto+)) 0)) do
      (setq o (mem 32 (+ o +avm2-obj-proto+)))
      (setf (local-tag oreg) +t-obj+ (local-val oreg) (wrap 64 o))
      (setq i (avm2-iter-next o 0)))
    (setf (local-tag ireg) +t-int+ (local-val ireg) i)
    (when (= i 0) (setf (local-tag oreg) +t-null+ (local-val oreg) 0))
    (push-tv +t-bool+ (b2i (/= i 0)))))

(defavm2 dxns (raise :native :address (insn-pc)))
(defavm2 dxnslate (raise :native :address (insn-pc)))
(defavm2 applytype (raise :native :address (insn-pc)))
