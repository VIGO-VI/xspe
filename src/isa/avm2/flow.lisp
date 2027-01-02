;;;; flow.lisp - AVM2 control flow, branches, lookupswitch, returns and exceptions.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(defavm2 jump (branch-to (pc-rel (op-s24))))

(defavm2 iftrue
  (let ((b (avm2-to-bool (stack-tag -1) (stack-val -1)))
        (off (op-s24)))
    (move-sp -1)
    (when (/= b 0) (branch-to (pc-rel off)))))

(defavm2 iffalse
  (let ((b (avm2-to-bool (stack-tag -1) (stack-val -1)))
        (off (op-s24)))
    (move-sp -1)
    (when (= b 0) (branch-to (pc-rel off)))))

(defmacro def-avm2-if2 (name test &optional (prim '(avm2-any-obj ta tb)))
  `(defavm2 ,name
     (let ((tb (stack-tag -1)) (vb (stack-val -1))
           (ta (stack-tag -2)) (va (stack-val -2))
           (off (op-s24)))
       (if (= ,prim 1)
           (raise :native :address 2)
           (progn
             (move-sp -2)
             (when ,test (branch-to (pc-rel off))))))))

(def-avm2-if2 ifeq (= (avm2-eq ta va tb vb) 1) (avm2-eq-outside ta va tb vb))
(def-avm2-if2 ifne (= (avm2-eq ta va tb vb) 0) (avm2-eq-outside ta va tb vb))
(def-avm2-if2 iflt (= (avm2-lt ta va tb vb) 1))
(def-avm2-if2 ifle (= (avm2-le ta va tb vb) 1))
(def-avm2-if2 ifgt (= (avm2-lt tb vb ta va) 1))
(def-avm2-if2 ifge (= (avm2-le tb vb ta va) 1))
(def-avm2-if2 ifstricteq (= (avm2-strict-eq ta va tb vb) 1) 0)
(def-avm2-if2 ifstrictne (= (avm2-strict-eq ta va tb vb) 0) 0)
(def-avm2-if2 ifnlt (= (avm2-lt ta va tb vb) 0))
(def-avm2-if2 ifnle (= (avm2-le ta va tb vb) 0))
(def-avm2-if2 ifngt (= (avm2-lt tb vb ta va) 0))
(def-avm2-if2 ifnge (= (avm2-le tb vb ta va) 0))

(defavm2 lookupswitch
  (let* ((idx (avm2-to-i32 (stack-tag -1) (stack-val -1)))
         (si (sext 32 idx))
         (p (+ (insn-pc) 1))
         (def-off (abc-s24 p))
         (cnt (op-u30-at (+ p 3)))
         (tab *abc-pos*))
    (move-sp -1)
    (if (and (>= si 0) (<= si cnt))
        (branch-to (+ (insn-pc) (abc-s24 (wrap 32 (+ tab (* 3 si))))))
        (branch-to (+ (insn-pc) def-off)))))

;;; ---- frames ---------------------------------------------------------------

(defmacro link-val (slot)
  `(aref (avm2-vals cpu) (wrap 16 (+ (avm2-fl cpu) ,slot))))

(defun avm2-pop-frame (cpu)
  "restore the caller's frame from the link slots; PC is where the caller goes on"
  (declare (type avm2 cpu))
  (let ((pc (wrap 32 (link-val +link-pc+))) (fl (wrap 16 (link-val +link-fl+))))
    (declare (type u32 pc) (type u16 fl))
    (setf (avm2-depth cpu) (wrap 16 (- (avm2-depth cpu) 1))
          (avm2-lp cpu) (wrap 16 (link-val +link-lp+))
          (avm2-sp cpu) (wrap 16 (link-val +link-sp+))
          (avm2-sc cpu) (wrap 16 (link-val +link-sc+))
          (avm2-sb cpu) (wrap 16 (link-val +link-sb+))
          (avm2-chain cpu) (wrap 32 (link-val +link-chain+))
          (avm2-cls cpu) (wrap 32 (link-val +link-cls+))
          (avm2-cb cpu) (wrap 32 (link-val +link-cb+))
          (avm2-cend cpu) (wrap 32 (link-val +link-cend+))
          (avm2-mth cpu) (wrap 32 (link-val +link-mth+))
          (avm2-abc cpu) (wrap 32 (link-val +link-abc+))
          (avm2-pc cpu) pc
          (avm2-npc cpu) pc
          (avm2-fl cpu) fl)
    nil))

(defun avm2-leave-frame (cpu rv-tag rv-val)
  (declare (type avm2 cpu) (type (unsigned-byte 8) rv-tag) (type (unsigned-byte 64) rv-val))
  (if (= (avm2-depth cpu) 0)
      (setf (aref (avm2-tags cpu) (avm2-lp cpu)) rv-tag
            (aref (avm2-vals cpu) (avm2-lp cpu)) rv-val
            (avm2-halt cpu) +halt-return+)
      ;; a constructor's result is its instance unless it returns an object, and a setter has none
      (let ((o (wrap 32 (link-val +link-ctor+)))
            (dr (wrap 32 (link-val +link-drop+))))
        (declare (type u32 o dr))
        (avm2-pop-frame cpu)
        (with-isa (avm2)
          (cond ((/= o 0)
                 (if (or (= rv-tag +t-obj+) (= rv-tag +t-arr+)) (push-tv rv-tag rv-val) (push-tv +t-obj+ o)))
                ((/= dr 0) nil)
                (t (push-tv rv-tag rv-val))))
        nil))
  nil)

(defun avm2-method-body (unit midx)
  "the body record of method MIDX of UNIT, or 0"
  (declare (type u32 unit midx))
  (if (or (= unit 0) (>= midx (mem-read 32 (+ unit abc-ix-nmethod))))
      0
      (let ((bidx (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-methods)) (* midx abc-m-size) abc-m-body))))
        (declare (type u32 bidx))
        (if (= bidx #xFFFFFFFF)
            0
            (wrap 32 (+ (mem-read 32 (+ unit abc-ix-bodies)) (* bidx abc-body-size)))))))

(defun avm2-opt-value (cpu unit mrec i)
  "read the default value of the optional parameter I, from 0, of method record MREC"
  (declare (type avm2 cpu) (type u32 unit mrec i))
  (let ((p (mem-read 32 (+ mrec abc-m-opts))))
    (declare (type u32 p))
    (dotimes (k i)
      (abc-u30-at p #xFFFFFFFF)
      (setq p (+ *abc-pos* 1)))
    (let ((v (abc-u30-at p #xFFFFFFFF)))
      (declare (type u32 v))
      (avm2-const-val cpu unit v (mem-read 8 *abc-pos*)))))

(defun avm2-args-array (cpu from to)
  "an array of the stack values from FROM up to TO -> its address, or 0"
  (declare (type avm2 cpu) (type u16 from to))
  (let ((a (avm2-make-obj cpu (avm2-array-class cpu) 0)) (i 0))
    (declare (type u32 a i))
    (when (= a 0) (return-from avm2-args-array 0))
    (with-isa (avm2)
      (set-mem 32 (+ a +avm2-obj-flags+) +of-indexed+))
    (loop while (< (+ from i) to) do
      (when (= (avm2-elem-set cpu a i (aref (avm2-tags cpu) (wrap 16 (+ from i)))
                              (aref (avm2-vals cpu) (wrap 16 (+ from i))))
               0)
        (return-from avm2-args-array 0))
      (setq i (+ i 1)))
    a))

(defun avm2-enter-frame (cpu unit midx cls chain nargs)
  "enter method MIDX of UNIT, which class record CLS (or 0) owns, with the receiver and NARGS
   arguments on the stack and the captured scopes CHAIN -> 1, 0 if it has no body, 2 for a
   wrong number of arguments, 3 for a full stack"
  (declare (type avm2 cpu) (type u32 unit midx cls chain nargs))
  (let ((b (avm2-method-body unit midx)))
    (declare (type u32 b))
    (when (= b 0) (return-from avm2-enter-frame 0))
    (let* ((mrec (+ (mem-read 32 (+ unit abc-ix-methods)) (* midx abc-m-size)))
           (np (mem-read 32 (+ mrec abc-m-nparams)))
           (nopt (mem-read 32 (+ mrec abc-m-nopts)))
           (flags (mem-read 32 (+ mrec abc-m-flags)))
           (cea (mem-read 32 (+ b abc-b-code)))
           (locs (max (mem-read 32 (+ b abc-b-locals)) (+ np 2)))
           (sp (avm2-sp cpu))
           (lp (wrap 16 (- sp nargs 1)))
           (nfl (+ lp (max locs (+ nargs 2))))
           (extra 0))
      (declare (type u32 mrec np nopt flags cea locs nfl extra) (type u16 sp lp))
      (when (or (> (+ nfl +link-slots+ (mem-read 32 (+ b abc-b-maxstack)) 512) 65535)
                (> (+ (avm2-sc cpu) (mem-read 32 (+ b abc-b-maxscope)) 64) 4095))
        (return-from avm2-enter-frame 3))
      (when (< (+ nargs nopt) np)
        (when (= (avm2-method-typed unit mrec) 1) (return-from avm2-enter-frame 2)))
      (cond ((/= (logand flags 4) 0)    ; NEED_REST
             (setq extra (avm2-args-array cpu (wrap 16 (+ lp 1 (min np nargs))) sp)))
            ((/= (logand flags 1) 0)    ; NEED_ARGUMENTS
             (setq extra (avm2-args-array cpu (wrap 16 (+ lp 1)) sp)))
            ((> nargs np)
             (when (= (avm2-method-typed unit mrec) 1) (return-from avm2-enter-frame 2))))
      ;; the parameters without an argument, then the locals
      (let ((k (min nargs np)))
        (declare (type u32 k))
        (loop while (< (+ lp 1 k) nfl) do
          (if (and (< k np) (>= (+ k nopt) np))
              (avm2-opt-value cpu unit mrec (- (+ k nopt) np))
              (setq *avm2-res-tag* +t-undef+ *avm2-res-val* 0))
          (let ((at (wrap 16 (+ lp 1 k))))
            (setf (aref (avm2-tags cpu) at) *avm2-res-tag*
                  (aref (avm2-vals cpu) at) *avm2-res-val*))
          (setq k (+ k 1))))
      (when (/= extra 0)
        (setf (aref (avm2-tags cpu) (wrap 16 (+ lp 1 np))) +t-arr+
              (aref (avm2-vals cpu) (wrap 16 (+ lp 1 np))) (wrap 64 extra)))
      ;; the caller's frame goes in the callee's link slots
      (macrolet ((link (slot v)
                   `(setf (aref (avm2-vals cpu) (wrap 16 (+ nfl ,slot))) (wrap 64 ,v))))
        (link +link-pc+ (avm2-npc cpu))
        (link +link-lp+ (avm2-lp cpu))
        (link +link-fl+ (avm2-fl cpu))
        (link +link-sp+ lp)
        (link +link-sc+ (avm2-sc cpu))
        (link +link-sb+ (avm2-sb cpu))
        (link +link-chain+ (avm2-chain cpu))
        (link +link-cls+ (avm2-cls cpu))
        (link +link-cb+ (avm2-cb cpu))
        (link +link-cend+ (avm2-cend cpu))
        (link +link-abc+ (avm2-abc cpu))
        (link +link-mth+ (avm2-mth cpu))
        (link +link-ctor+ 0)
        (link +link-drop+ 0)
        ;; a method without a dxns instruction (SET_DXNS) has the namespace of its caller
        (link +link-dxns+ (if (/= (logand flags #x40) 0)
                              0
                              (aref (avm2-vals cpu) (wrap 16 (+ (avm2-fl cpu) +link-dxns+))))))
      (setf (avm2-lp cpu) lp
            (avm2-fl cpu) (wrap 16 nfl)
            (avm2-sp cpu) (wrap 16 (+ nfl +link-slots+))
            (avm2-sb cpu) (avm2-sc cpu)
            (avm2-chain cpu) chain
            (avm2-cls cpu) cls
            (avm2-abc cpu) unit
            (avm2-pc cpu) cea
            (avm2-npc cpu) cea
            (avm2-cb cpu) cea
            (avm2-cend cpu) (wrap 32 (+ cea (mem-read 32 (+ b abc-b-codelen))))
            (avm2-mth cpu) b
            (avm2-exc cpu) 0
            (avm2-xarg cpu) 0
            (avm2-depth cpu) (wrap 16 (+ (avm2-depth cpu) 1))
            (avm2-halt cpu) +halt-run+)
      1)))

(defun avm2-method-typed (unit mrec)
  "1 if method record MREC of UNIT names a type, so a call checks the number of arguments"
  (declare (type u32 unit mrec) (ignore unit))
  (let ((r (b2i (/= (mem-read 32 (+ mrec abc-m-ret)) 0)))
        (p (mem-read 32 (+ mrec abc-m-params))))
    (declare (type u32 r p))
    (dotimes (i (mem-read 32 (+ mrec abc-m-nparams)) r)
      (when (/= (abc-u30-at p #xFFFFFFFF) 0) (return 1))
      (setq p *abc-pos*))))

(defavm2 returnvoid
  (avm2-leave-frame cpu +t-undef+ 0)
  (branch-to (avm2-pc cpu)))

(defavm2 returnvalue
  (let* ((b (avm2-mth cpu))
         (unit (avm2-abc cpu))
         (ty (if (or (= b 0) (= unit 0))
                 +ty-any+
                 (avm2-mn-type cpu unit
                               (mem-read 32 (+ (mem-read 32 (+ unit abc-ix-methods))
                                               (* (mem-read 32 (+ b abc-b-method)) abc-m-size)
                                               abc-m-ret)))))
         (r (avm2-coerce-val cpu (stack-tag -1) (stack-val -1) ty)))
    (declare (type u32 b unit ty r))
    (case r
      (0 (raise :native :address (if (= ty +ty-str+) 3 1)))
      (2 (raise :type-error :address 1034))
      (otherwise
       (move-sp -1)
       (avm2-leave-frame cpu *avm2-res-tag* *avm2-res-val*)
       (branch-to (avm2-pc cpu))))))

(defavm2 throw
  (setf (avm2-xtag cpu) (stack-tag -1)
        (avm2-xval cpu) (stack-val -1))
  (move-sp -1)
  (raise :throw :address 0))

(declaim (type u32 *exc-var*))
(defparameter *exc-var* 0)              ; the variable name of the handler that was found

(defun avm2-find-handler (cpu off)
  "the code offset of the handler of the running method for the thrown value at code offset
   OFF, or #xFFFFFFFF"
  (declare (type avm2 cpu) (type u32 off))
  (let ((b (avm2-mth cpu)))
    (declare (type u32 b))
    (when (= b 0) (return-from avm2-find-handler #xFFFFFFFF))
    (let ((n (mem-read 32 (+ b abc-b-nexcs))) (p (mem-read 32 (+ b abc-b-excs))))
      (declare (type u32 n p))
      (dotimes (k n #xFFFFFFFF)
        (let* ((from (abc-u30-at p #xFFFFFFFF)) (to (abc-u30-at *abc-pos* #xFFFFFFFF))
               (target (abc-u30-at *abc-pos* #xFFFFFFFF)) (type (abc-u30-at *abc-pos* #xFFFFFFFF))
               (var (abc-u30-at *abc-pos* #xFFFFFFFF)))
          (declare (type u32 from to target type var))
          (setq p *abc-pos*)
          (when (and (<= from off) (< off to)
                     (let ((ty (avm2-mn-type cpu (avm2-abc cpu) type)))
                       (declare (type u32 ty))
                       (= (avm2-is-type cpu (wrap 8 (avm2-xtag cpu)) (avm2-xval cpu) ty) 1)))
            (setq *exc-var* var)
            (return target)))))))

(defun avm2-deliver (cpu)
  "give the thrown value to the nearest handler, leaving frames that have none. Without a
   handler the machine halts at depth 0 with +HALT-UNCAUGHT+."
  (declare (type avm2 cpu))
  (let ((off (wrap 32 (- (avm2-pc cpu) (avm2-cb cpu)))))
    (declare (type u32 off))
    (loop
      (let ((h (avm2-find-handler cpu off)))
        (declare (type u32 h))
        (cond
          ((/= h #xFFFFFFFF)
           ;; the handler starts with only the value on the stack and no scope of its own
           (setf (avm2-sp cpu) (wrap 16 (+ (avm2-fl cpu) +link-slots+))
                 (avm2-sc cpu) (avm2-sb cpu)
                 (avm2-pc cpu) (wrap 32 (+ (avm2-cb cpu) h))
                 (avm2-npc cpu) (wrap 32 (+ (avm2-cb cpu) h))
                 (avm2-exc cpu) 0
                 (avm2-xarg cpu) 0
                 (avm2-halt cpu) +halt-run+)
           (with-isa (avm2)
             (push-tv (wrap 8 (avm2-xtag cpu)) (avm2-xval cpu)))
           (return))
          ((= (avm2-depth cpu) 0)
           (setf (avm2-exc cpu) 0
                 (avm2-xarg cpu) 0
                 (avm2-halt cpu) +halt-uncaught+)
           (return))
          (t
           ;; the return address is after the call, so one byte less is in it
           (avm2-pop-frame cpu)
           (setq off (wrap 32 (- (avm2-pc cpu) (avm2-cb cpu) 1)))))))
    1))
