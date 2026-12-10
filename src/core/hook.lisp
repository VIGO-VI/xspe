;;;; hook.lisp - hooking shared by the HLE platforms: a hooked function's prototype, its types, its ABI.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A platform's HLE replaces functions of a program's libraries or SDK by
;;;; bodies in Lisp (the Switch's nn hooks, src/sys/horizon/nn; the PS4's and
;;;; the PS5's libraries, src/sys/orbis/hle and src/sys/ps5/hle; the Vita's,
;;;; src/sys/vita/hle). Each such function is declared once, in a top-level
;;;; form of its platform (defhook, defhle, defvhle), with its prototype as a
;;;; keyword plist after the literal data that names it, then its body if it
;;;; has one. This file holds what the platforms share of that declaration:
;;;;
;;;;   :ret TYPE                   the result's type (:void: none)
;;;;   :args ((NAME TYPE) ...)     the arguments in order; NAME is the body's variable
;;;;   :variadic 1                 more arguments follow, as the ABI passes a variadic call's
;;;;   :layouts ((STRUCT INDEX) ...) the struct layouts the body reads ((field STRUCT NAME), (struct-size STRUCT))
;;;;   :family F                   the group of functions the declaration is in (defhook-family)
;;;;   :effects E                  what the call may touch (below)
;;;;   :via V                      how the hook's site is found (below)
;;;;   :install I                  how a found site is taken over (below)
;;;;
;;;; A platform adds its own keys (the Switch's :key :lo :hi :pattern :a32
;;;; :check :pure, the Orbis libraries' :lib). The tables *HOOK-DECLS*
;;;; (("NAME" plist) ..., newest first; each plist has :abi), *HOOK-BODIES*,
;;;; *HOOK-FAMILIES* and *HOOK-STRUCTS* are filled at transpile time by the
;;;; platforms' forms and read by their dispatch, which a machine's last HLE
;;;; file makes; an outside tool reads the same forms without Lisp
;;;; (tools/ipclist).
;;;;
;;;; The formal types: :void (a result only), :bool, :u8 :i8 :u16 :i16 :u32
;;;; :i32 :u64 :i64, :usize :isize (the ABI's size_t and ssize_t), :addr (a
;;;; guest address: a pointer, a reference, an array, a struct passed by its
;;;; address, a function pointer), :f32 :f64. A struct by value has no type
;;;; yet: its function is declared with what a platform reads of it.
;;;;
;;;; The ABI: each platform names its calling convention, and HOOK-LAYOUT
;;;; gives each argument's place in it, HOOK-RET-PLACE the result's; the
;;;; platform turns a place into a read of its CPU's state:
;;;;
;;;;   :aapcs64  (:x N) X0-X7, (:v N) V0-V7, (:stack OFFSET) ([AAPCS64] 6.8.2;
;;;;             the Switch, the Ounce)
;;;;   :sysv64   (:gpr N) the Nth of RDI RSI RDX RCX R8 R9, (:xmm N) XMM0-XMM7,
;;;;             (:stack N) the Nth eightbyte above the return address
;;;;             ([X8664ABI] 3.2.3; the PS4, the PS5)
;;;;   :aapcs32  (:r N), (:rr N) (RN and RN+1, low first), (:s N), (:d N),
;;;;             (:stack OFFSET) ([AAPCS32] 6.1.2, the VFP variant, back-filled
;;;;             singles; a variadic call passes floats as integers; the Vita)
;;;;   :win64    (:gpr N) the Nth of RCX RDX R8 R9, (:xmm N) XMM0-XMM3, (:stack
;;;;             N) the Nth eightbyte above the return address: one slot for
;;;;             each position, whichever its class, so argument I (from 0) is
;;;;             (:gpr I) or (:xmm I) for I < 4, else (:stack I), the 32-byte
;;;;             home (shadow) space the caller leaves holding slots 0-3; the
;;;;             result in RAX (:gpr 0) or XMM0 ([MSX64ABI]; the Xbox Series
;;;;             X|S). A struct of 1, 2, 4 or 8 bytes goes by value in its
;;;;             slot as an integer of its size, a larger one by its address
;;;;             (:addr); a variadic call's float also goes in the integer
;;;;             register of its slot, which the hook does not read yet
;;;;
;;;; A typed argument is read as its type says (HOOK-NARROW): a uN
;;;; zero-extended from its N bits, an iN sign-extended, a bool 0 or 1.
;;;;
;;;; Installation (:via): :import leaves the guest's code alone, and the
;;;; guest's call goes through its import (an NID thunk, a PLT or GOT slot, a
;;;; stub table, a pointer a lookup gives); :patch enters the function's own
;;;; code at a patched site (a trap or a branch written at its entry); :any
;;;; lets the platform (later its cost model, for each site) choose among the
;;;; ways it supports; :match finds the function by its code, its :pattern
;;;; (a list of the ISA's pattern words, src/core/sigmatch.lisp: a statically
;;;; linked library with no symbols, libultra in an N64 game); :none declares
;;;; the function and installs no hook. Each
;;;; platform names the ways it supports and its default (HOOK-CHECK-VIA): the
;;;; Switch (:patch :import), default :any (its SDK's exports patched, NVN's
;;;; procedures through the stub a lookup gives); the Orbis libraries
;;;; (:import), default :import (their NID thunks); the Vita (:import),
;;;; default :import (its NID imports); the N64 (:match), default :match. A form gives :via only when it differs
;;;; from its platform's default; a way the platform does not support is an
;;;; error at transpile time.
;;;;
;;;; A site found by :patch or :match is taken over
;;;; (:install) :thunk (the entry, or the callers' calls, sent to a stub that
;;;; enters the HLE: a trap or a jump), :inline (the HLE in place of the
;;;; function's code, or of a call to it), or :any (the platform's cost
;;;; model chooses for each site, later). An :import site is a thunk until a
;;;; recompiler takes its call sites over: :inline on an import is the HLE in
;;;; place of the guest's call through the import, whose GOT slot is a
;;;; read-only constant once bound (docs/relaxations.md); a form marks it
;;;; where the function is one compilers expand in place themselves (memcpy,
;;;; strcpy, sqrt), and until a recompiler does it the site stays a thunk.
;;;; Each platform names the ways it supports (HOOK-CHECK-INSTALL): the
;;;; Switch and the Vita only :thunk (the Switch's trap at the entry, the NID
;;;; thunks), the Orbis libraries :thunk and :inline, their default :thunk;
;;;; the N64 (:thunk :inline), default :any.
;;;;
;;;; Effects: a hook's effect is pessimistic by default (:effects :any, also
;;;; when the key is absent): the call may read and write any guest memory
;;;; and any state, and it clobbers what the caller-saved registers of its
;;;; ABI allow. A narrower effect is a list of the memory the call touches,
;;;; each (:writes PTR N) or (:reads PTR N): the N bytes at the argument PTR,
;;;; N an argument or an integer (memset: ((:writes dst n)); memcpy:
;;;; ((:writes dst n) (:reads src n))); nothing else in memory or the state
;;;; changes but the result and the ABI's caller-saved registers. It is
;;;; declared only from the function's definition. The Switch's :pure 1 keeps
;;;; its meaning there.
;;;;
;;;; A call site's specialised form (:inline PLAN): what the call does when
;;;; its arguments are known where it is made, in a form a recompiler emits
;;;; in place of the call (with a guard; the call where the guard fails):
;;;; (:fill DST N BYTE) the N bytes at DST all BYTE (memset), (:move DST SRC
;;;; N) the N bytes at SRC to DST, forwards (memcpy; a recompiler guards the
;;;; overlap that differs). DST, SRC, N and BYTE are argument names or
;;;; integers; a recompiler takes the plan only where the sizes are known
;;;; (src/rec/mips.lisp, the N64's first). A plan needs the precise effect it
;;;; implies (HOOK-CHECK-PROTO).

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *hook-families* nil "the family symbols, in the table's order")
  (defvar *hook-structs* nil "((symbol index plist) ...): each declaration of a struct")
  (defvar *hook-decls* nil "((\"NAME\" plist) ...): the declarations, newest first; each plist has its :abi")
  (defvar *hook-bodies* nil "((handler params body) ...): the bodies of the declarations that give one")

  (defparameter *hook-types* '(:void :bool :u8 :i8 :u16 :i16 :u32 :i32 :u64 :i64 :usize :isize :addr :f32 :f64)
    "the formal types of a prototype")

  (defparameter *hook-effects* '(:any) "the effects a declaration may give: :any, the default, is pessimistic")

  (defparameter *hook-vias* '(:any :none :import :patch :match) "the ways a hook's site may be found (:via)")

  (defparameter *hook-installs* '(:any :thunk :inline) "the ways a found site may be taken over (:install)")

  (defun hook-type-p (type) (and (member type *hook-types*) t))

  (defun hook-int-bits (type)
    (ecase type
      ((:bool :u8 :i8) 8) ((:u16 :i16) 16) ((:u32 :i32) 32) ((:u64 :i64 :addr :usize :isize) 64)))

  (defun hook-signed-p (type) (member type '(:i8 :i16 :i32 :i64 :isize)))

  (defun hook-float-p (type) (member type '(:f32 :f64)))

  (defun hook-wide-p (type) "8 bytes" (member type '(:u64 :i64 :addr :usize :isize :f64)))

  (defun hook-lisp-type (type)
    (cond ((eq type :f32) '(unsigned-byte 32))
          ((eq type :f64) '(unsigned-byte 64))
          ((hook-signed-p type) `(signed-byte ,(hook-int-bits type)))
          (t `(unsigned-byte ,(hook-int-bits type)))))

  (defun hook-narrow (type x)
    "the form reading the integer argument of TYPE from the register value X: a uN zero-extended, an iN
     sign-extended (a signed integer), a bool 0 or 1"
    (let ((bits (hook-int-bits type)))
      (cond ((eq type :bool) `(if (= (wrap 8 ,x) 0) 0 1))
            ((and (hook-signed-p type) (= bits 64)) `(sext 64 ,x))
            ((hook-signed-p type) `(sext ,bits (wrap ,bits ,x)))
            ((= bits 64) x)
            (t `(wrap ,bits ,x)))))

  (defun hook-u64-arg (type x)
    "the form reading the integer argument of TYPE as a u64 from the register (or stack slot) value X: a uN
     zero-extended from its N bits, an iN sign-extended to 64 bits, a bool 0 or 1, a 64-bit one X itself"
    (let ((bits (hook-int-bits type)))
      (cond ((eq type :bool) `(if (= (wrap 8 ,x) 0) 0 1))
            ((= bits 64) x)
            ((hook-signed-p type) `(wrap 64 (sext ,bits (wrap ,bits ,x))))
            (t `(wrap ,bits ,x)))))

  (defun hook-split (items)
    "the keyword plist at the head of ITEMS and the rest (the body): (values plist body)"
    (let ((plist nil) (body items))
      (loop while (and body (keywordp (first body)))
            do (setq plist (append plist (list (first body) (second body))) body (cddr body)))
      (values plist body)))

  (defun hook-check-proto (where plist)
    "PLIST's prototype, checked: an error naming WHERE for a type that is not formal or a malformed argument"
    (let ((ret (getf plist :ret)) (args (getf plist :args)) (effects (getf plist :effects)))
      (unless (hook-type-p ret) (error "~A: the result type ~S is not a hook type" where ret))
      (unless (listp args) (error "~A: :args ~S is not a list" where args))
      (dolist (a args)
        (unless (and (consp a) (symbolp (first a)) (consp (rest a)) (null (cddr a)))
          (error "~A: the argument ~S is not (NAME TYPE)" where a))
        (when (or (eq (second a) :void) (not (hook-type-p (second a))))
          (error "~A: the argument ~A has the type ~S, not a hook type" where (first a) (second a)))
        (when (> (count (first a) args :key #'first) 1)
          (error "~A: two arguments are named ~A" where (first a))))
      (flet ((operand-p (x) (or (integerp x) (find x args :key #'first))))
        (cond ((null effects))
              ((symbolp effects)
               (unless (member effects *hook-effects*)
                 (error "~A: the effect ~S is not one of ~S" where effects *hook-effects*)))
              (t (dolist (e effects)
                   (unless (and (consp e) (member (first e) '(:writes :reads)) (= (length e) 3)
                                (find (second e) args :key #'first) (operand-p (third e)))
                     (error "~A: the effect ~S is not (:writes|:reads ARG N), ARG an argument, N one or an integer"
                            where e)))))
        (let ((plan (getf plist :inline)))
          (when plan
            (unless (and (consp plan)
                         (or (and (eq (first plan) :fill) (= (length plan) 4))
                             (and (eq (first plan) :move) (= (length plan) 4)))
                         (every #'operand-p (rest plan)))
              (error "~A: the plan ~S is not (:fill DST N BYTE) or (:move DST SRC N) of arguments or integers"
                     where plan))
            ;; the effect the plan implies, declared
            (let ((need (if (eq (first plan) :fill)
                            (list (list :writes (second plan) (third plan)))
                            (list (list :writes (second plan) (fourth plan)) (list :reads (third plan) (fourth plan))))))
              (unless (and (listp effects) (every (lambda (e) (member e effects :test #'equal)) need))
                (error "~A: the plan ~S needs the effects ~S declared" where plan need))))))
      plist))

  (defun hook-check-via (where plist supported default)
    "the :via of PLIST, or DEFAULT when it gives none; an error naming WHERE for a way that is not one of
     *HOOK-VIAS* or that the platform (SUPPORTED, its ways apart from :any and :none) does not support"
    (let ((via (or (getf plist :via) default)))
      (unless (member via *hook-vias*) (error "~A: :via ~S is not one of ~S" where via *hook-vias*))
      (unless (or (member via '(:any :none)) (member via supported))
        (error "~A: :via ~S, and the platform installs a hook only by ~S" where via supported))
      via))

  (defun hook-check-install (where plist supported default)
    "the :install of PLIST, or DEFAULT when it gives none; an error naming WHERE for a way that is not one of
     *HOOK-INSTALLS* or that the platform (SUPPORTED, apart from :any) does not support"
    (let ((ins (or (getf plist :install) default)))
      (unless (member ins *hook-installs*) (error "~A: :install ~S is not one of ~S" where ins *hook-installs*))
      (unless (or (eq ins :any) (member ins supported))
        (error "~A: :install ~S, and the platform takes a site over only by ~S" where ins supported))
      ins))

  (defun hook-declare (name plist)
    "record the declaration of the function NAME (a string), PLIST its prototype with its :abi"
    (push (list name plist) *hook-decls*)
    name)

  (defun hook-decls-of (abi)
    "the declarations of ABI, oldest first"
    (remove-if-not (lambda (d) (eq (getf (second d) :abi) abi)) (reverse *hook-decls*)))

  ;; ---- the struct layouts a body reads

  (defun hook-struct-fields (sym index)
    (let ((s (find-if (lambda (e) (and (eq (first e) sym) (= (second e) index))) *hook-structs*)))
      (unless s (error "DEFHOOK: no declaration ~A of struct ~A" index sym))
      (third s)))

  (defun hook-subst-fields (form layouts)
    "FORM with each (field STRUCT NAME) and (struct-size STRUCT) the constant of the variant LAYOUTS give"
    (cond ((atom form) form)
          ((and (symbolp (first form)) (string= (symbol-name (first form)) "FIELD"))
           (let* ((sym (second form)) (u (assoc sym layouts)))
             (unless u (error "DEFHOOK: the declaration uses no struct ~A" sym))
             (let ((f (assoc (symbol-name (third form)) (getf (hook-struct-fields sym (second u)) :fields)
                             :key #'symbol-name :test #'string=)))
               (unless f (error "DEFHOOK: struct ~A has no field ~A" sym (third form)))
               (third f))))
          ((and (symbolp (first form)) (string= (symbol-name (first form)) "STRUCT-SIZE"))
           (let ((u (assoc (second form) layouts)))
             (unless u (error "DEFHOOK: the declaration uses no struct ~A" (second form)))
             (getf (hook-struct-fields (second form) (second u)) :size)))
          (t (mapcar (lambda (x) (hook-subst-fields x layouts)) form))))

  ;; ---- the ABIs: each argument's place

  (defun hook-layout-aapcs64 (args)
    (let ((ngrn 0) (nsrn 0) (nsaa 0))
      (mapcar (lambda (a)
                (let ((ty (second a)))
                  (cond ((and (hook-float-p ty) (< nsrn 8)) (prog1 (list :v nsrn) (incf nsrn)))
                        ((and (not (hook-float-p ty)) (< ngrn 8)) (prog1 (list :x ngrn) (incf ngrn)))
                        (t (prog1 (list :stack nsaa) (incf nsaa 8))))))
              args)))

  (defun hook-layout-sysv64 (args)
    (let ((ni 0) (nf 0) (ns 0))
      (mapcar (lambda (a)
                (let ((ty (second a)))
                  (cond ((and (hook-float-p ty) (< nf 8)) (prog1 (list :xmm nf) (incf nf)))
                        ((and (not (hook-float-p ty)) (< ni 6)) (prog1 (list :gpr ni) (incf ni)))
                        (t (prog1 (list :stack ns) (incf ns))))))
              args)))

  (defun hook-layout-aapcs32 (args variadic)
    ;; an address, a size_t and an ssize_t are 4 bytes here; NCRN the next core register, NSAA the next stacked argument's offset, the singles that are free
    ;; (back-filling: a single may take the free half of a pair a double skipped)
    (let ((ncrn 0) (nsaa 0) (vfp-on-stack nil) (free (make-list 16 :initial-element t)))
      (flet ((wide (ty) (member ty '(:u64 :i64 :f64)))
             (on-stack (ty)
               (when (member ty '(:u64 :i64 :f64)) (setq nsaa (logand (+ nsaa 7) (lognot 7))))
               (prog1 (list :stack nsaa) (incf nsaa (if (member ty '(:u64 :i64 :f64)) 8 4)))))
        (mapcar
         (lambda (a)
           (let ((ty (second a)))
             (cond ((and (hook-float-p ty) (not variadic) (not vfp-on-stack))
                    (let ((found (if (eq ty :f32)
                                     (position t free)
                                     (loop for k from 0 below 16 by 2
                                           when (and (nth k free) (nth (1+ k) free)) return k))))
                      (cond ((and found (eq ty :f32)) (setf (nth found free) nil) (list :s found))
                            (found (setf (nth found free) nil (nth (1+ found) free) nil) (list :d (floor found 2)))
                            (t (setq free (make-list 16 :initial-element nil) vfp-on-stack t)
                               (on-stack ty)))))
                   ((and (hook-float-p ty) (not variadic)) (on-stack ty))
                   ((wide ty)
                    (setq ncrn (logand (+ ncrn 1) (lognot 1)))
                    (if (<= (+ ncrn 2) 4)
                        (prog1 (list :rr ncrn) (incf ncrn 2))
                        (progn (setq ncrn 4) (on-stack ty))))
                   ((< ncrn 4) (prog1 (list :r ncrn) (incf ncrn)))
                   (t (on-stack ty)))))
         args))))

  (defun hook-layout-win64 (args)
    ;; one slot for each position: the first four in registers of their class, the rest above the home space
    (loop for a in args for i from 0
          collect (cond ((>= i 4) (list :stack i))
                        ((hook-float-p (second a)) (list :xmm i))
                        (t (list :gpr i)))))

  (defun hook-layout (abi args &optional variadic)
    "the place of each of ARGS ((NAME TYPE) ...) in ABI's call"
    (ecase abi
      (:aapcs64 (hook-layout-aapcs64 args))
      (:sysv64 (hook-layout-sysv64 args))
      (:win64 (hook-layout-win64 args))
      (:aapcs32 (hook-layout-aapcs32 args variadic))))

  (defun hook-ret-place (abi ret &optional variadic)
    "the place of a result of type RET in ABI's call, NIL for :void"
    (cond ((eq ret :void) nil)
          ((eq abi :aapcs64) (if (hook-float-p ret) '(:v 0) '(:x 0)))
          ((member abi '(:sysv64 :win64)) (if (hook-float-p ret) '(:xmm 0) '(:gpr 0)))
          ((eq abi :aapcs32) (cond ((and (hook-float-p ret) (not variadic)) (if (eq ret :f32) '(:s 0) '(:d 0)))
                                   ((member ret '(:u64 :i64)) '(:rr 0))
                                   (t '(:r 0))))
          (t (error "hook-ret-place: no ABI ~S" abi)))))
