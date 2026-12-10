;;;; hle.lisp - the HLE of the system's libraries: functions by NID, their calling convention.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;;   (defhle "libkernel" "sceKernelUsleep" (usec) body...)
;;;;
;;;; defines the HLE of the library function of that name, whose NID is
;;;; (orbis-nid "sceKernelUsleep"). The body runs when the guest calls it,
;;;; with CPU (the x86 state) and its parameters bound to the System V
;;;; x86-64 ABI's integer argument registers in order (RDI, RSI, RDX, RCX,
;;;; R8, R9: [X8664ABI] 3.2.3); its value, wrapped to 64 bits, is the
;;;; result in RAX. (defhle-todo lib name) names a function known to have no
;;;; HLE yet: it logs and returns 0. A function exported by several
;;;; libraries under one NID (libkernel's pthread functions are libScePosix's
;;;; too) is found by its NID whatever the library.
;;;;
;;;; This area is detachable (src/sys/orbis/hle/files.cmake): the loader
;;;; and the CPU call its functions through hooks that do nothing without it.
;;;;
;;;; The machine's last file calls (define-orbis-dispatch) when every
;;;; defhle is loaded: hle-resolve (NID -> index, for link.lisp), hle-call
;;;; (index -> run it), hle-name (index -> print its name), the call counts,
;;;; all sized from the number of functions defined.
;;;; NIDs and names as shadPS4's src/core/libraries declare them [SHADPS4].

(in-package :sys.orbis)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defstruct (hle-def (:conc-name hd-)) lib name nid index sym todo size init)
  (defvar *hle-defs* nil "the HLE functions, newest first")
  (defparameter *hle-arg-regs* '(7 6 2 1 8 9))   ; rdi rsi rdx rcx r8 r9

  (defun hle-def-list () (reverse *hle-defs*))

  (defun register-hle (lib name todo)
    ;; a NAME of "#" and eleven characters is the function's NID itself (a function whose name is
    ;; not known; its symbol HLE/NID-<hex>). A NID registered again keeps its body: a defhle-todo of a
    ;; NID defined elsewhere (another library, another file) does not undo it
    (let* ((raw (and (= (length name) 12) (char= (char name 0) #\#)))
           (nid (if raw (nid-of-string (subseq name 1)) (compute-orbis-nid name)))
           (old (find nid *hle-defs* :key #'hd-nid))
           (sym (intern (if raw (format nil "HLE/NID-~16,'0X" nid) (format nil "HLE/~A" (string-upcase name)))
                        :sys.orbis)))
      (if old
          (progn (unless todo (setf (hd-todo old) nil)) old)
          (let ((d (make-hle-def :lib lib :name name :nid nid :sym sym :todo todo :index (length *hle-defs*))))
            (push d *hle-defs*)
            d)))))

(defmacro hle-arg (i) `(aref (isa.x86:x86-gprs cpu) ,(nth i *hle-arg-regs*)))

(defmacro defhle (lib name params &body body)
  (let ((d (register-hle lib name nil)))
    `(defun ,(hd-sym d) (cpu)
       (declare (type isa.x86:x86 cpu) (ignorable cpu))
       (let ,(loop for p in params for i from 0 collect `(,p (hle-arg ,i)))
         (declare (type u64 ,@params) (ignorable ,@params))
         (let ((v (wrap 64 (progn ,@body))))
           ;; a call that switched threads (thread.lisp) leaves the next thread's RAX alone
           (when (= *cpu-rip-set* 0) (setf (aref (isa.x86:x86-gprs cpu) 0) v)))
         nil))))

(defmacro stack-arg (i)
  "the (I+7)th integer argument of an HLE function: on the stack above the return address"
  `(mem-read 64 (+ (aref (isa.x86:x86-gprs cpu) 4) ,(+ 8 (* 8 i))) :le))

(defmacro hle-xmm (i) `(aref (isa.x86:x86-xmm cpu) ,i))

;; (defhle-fp "libc" "atan2f" :f32 ((y :f32) (x :f32)) body...): a function of floating-point
;; parameters or result ([X8664ABI] 3.2.3: class SSE in XMM0..XMM7 in order, INTEGER in the integer
;; registers in order). A :f32 or :f64 parameter is bound to the bits of its register's low element, an
;; :int one to its 64 bits; the body's value is the result's bits: :f32 or :f64 in XMM0 (the rest of the
;; register 0), :int in RAX
(defmacro defhle-fp (lib name result params &body body)
  (let ((d (register-hle lib name nil)) (ni 0) (nf 0))
    `(defun ,(hd-sym d) (cpu)
       (declare (type isa.x86:x86 cpu) (ignorable cpu))
       (let ,(loop for (p kind) in params
                   collect (ecase kind
                             (:f32 (prog1 `(,p (wrap 32 (hle-xmm ,nf))) (incf nf)))
                             (:f64 (prog1 `(,p (wrap 64 (hle-xmm ,nf))) (incf nf)))
                             (:int (prog1 `(,p (hle-arg ,ni)) (incf ni)))))
         (declare (ignorable ,@(mapcar #'first params)))
         ,(ecase result
            (:f32 `(setf (hle-xmm 0) (wrap 32 (progn ,@body))))
            (:f64 `(setf (hle-xmm 0) (wrap 64 (progn ,@body))))
            (:int `(setf (aref (isa.x86:x86-gprs cpu) 0) (wrap 64 (progn ,@body)))))
         nil))))

(defmacro defhle-todo (lib &rest names)
  (dolist (n names) (register-hle lib n t))
  nil)

;; (defhle-object "libkernel" "__stack_chk_guard" 8 (addr) body...): a variable the library exports
;; (shadPS4's LIB_OBJ [SHADPS4]): SIZE bytes of the kernel's range, zeroed, made when the first import
;; of it is bound; BODY then fills it, ADDR its address. An import of it is its address, not a thunk
(defmacro defhle-object (lib name size (addr) &body body)
  (let ((d (register-hle lib name nil)))
    (setf (hd-size d) size (hd-init d) t)
    `(defun ,(hd-sym d) (,addr)
       (declare (type u64 ,addr) (ignorable ,addr))
       ,@body
       nil)))

;;; ---- the dispatch, generated once every defhle is loaded -------------------------------------
;;; Sized from the functions defined: HLE-FUNCTION-COUNT of them, at most +hle-max+ (the thunks' room:
;;; link.lisp's +unk-thunks+ is #x80000 bytes of 16-byte thunks from +thunk-base+). A NID is found by a
;;; binary search of the NIDs sorted (no switch of thousands of 64-bit cases); a defhle-todo has no
;;; case of its own in hle-call: a table says which are, and one path logs its name once and returns 0.

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defconstant +hle-max+ 32768))

(declaim (type u8 *hle-log*))
(defparameter *hle-log* 0)       ; 1: every HLE call

(defmacro define-orbis-dispatch ()
  (let* ((defs (hle-def-list)) (n (max 1 (length defs)))
         (sorted (sort (copy-list defs) #'< :key #'hd-nid))
         (bodies (remove-if #'hd-todo defs)))
    (when (> (length defs) +hle-max+)
      (error "~D HLE functions: more than the ~D thunks (link.lisp's +unk-thunks+)" (length defs) +hle-max+))
    `(progn
       (defconstant hle-function-count ,(length defs))
       (declaim (type (simple-array u64 (,n)) *hle-calls* *hle-obj-addr* *hle-nid-sorted*)
                (type (simple-array u32 (,n)) *hle-nid-index*) (type (simple-array u8 (,n)) *hle-todo*))
       (defparameter *hle-calls* (make-array ,n :element-type 'u64 :initial-element 0))
       (defparameter *hle-obj-addr* (make-array ,n :element-type 'u64 :initial-element 0))
       ;; the NIDs in ascending order, each with its function's index
       (defparameter *hle-nid-sorted*
         (make-array ,n :element-type 'u64 :initial-contents ',(or (mapcar #'hd-nid sorted) '(0))))
       (defparameter *hle-nid-index*
         (make-array ,n :element-type 'u32 :initial-contents ',(or (mapcar #'hd-index sorted) '(0))))
       ;; 1: a defhle-todo
       (defparameter *hle-todo*
         (make-array ,n :element-type 'u8 :initial-contents ',(or (mapcar (lambda (d) (if (hd-todo d) 1 0)) defs) '(0))))
       (defun hle-resolve (lib nid)
         (declare (type u64 lib nid) (ignorable lib))
         (let ((lo 0) (hi hle-function-count) (r -1))
           (declare (type u32 lo hi) (type (signed-byte 32) r))
           (loop while (< lo hi)
                 do (let* ((mid (floor (+ lo hi) 2)) (x (aref *hle-nid-sorted* mid)))
                      (cond ((= x nid) (setq r (aref *hle-nid-index* mid) lo hi))
                            ((< x nid) (setq lo (+ mid 1)))
                            (t (setq hi mid)))))
           r))
       (defun hle-todo-p (index)
         (declare (type u32 index))
         (and (< index hle-function-count) (= (aref *hle-todo* index) 1)))
       (defun hle-objects-reset ()
         (dotimes (i ,n) (setf (aref *hle-obj-addr* i) 0))
         nil)
       (defun hle-object-addr (index)
         (declare (type u32 index))
         (case index
           ,@(mapcar (lambda (d)
                       `(,(hd-index d)
                         (when (= (aref *hle-obj-addr* ,(hd-index d)) 0)
                           (let ((a (kmem-alloc ,(max 16 (hd-size d)) 16)))
                             (declare (type u64 a))
                             (dotimes (i ,(max 16 (hd-size d))) (mem-write 8 (+ a i) 0))
                             (setf (aref *hle-obj-addr* ,(hd-index d)) a)
                             (,(hd-sym d) a)))
                         (aref *hle-obj-addr* ,(hd-index d))))
                     (remove-if-not #'hd-init defs))
           (otherwise 0)))
       (defun hle-name (index)
         (declare (type u32 index))
         (case index
           ,@(mapcar (lambda (d) `(,(hd-index d) (host-write-string ,(format nil "~A::~A" (hd-lib d) (hd-name d)))))
                     defs)
           (otherwise (host-write-string "?")))
         nil)
       ;; a defhle-todo called: its name said at its first call, 0 its result
       (defun hle-todo-call (cpu index)
         (declare (type isa.x86:x86 cpu) (type u32 index))
         (setq *hle-todo-calls* (+ *hle-todo-calls* 1))
         (when (and (= (aref *hle-calls* index) 1) (>= *fmt-verbose* 1))
           (host-write-string "hle: TODO ") (hle-name index) (host-newline))
         (setf (aref (isa.x86:x86-gprs cpu) 0) 0)
         nil)
       (defun hle-call (cpu index)
         (declare (type isa.x86:x86 cpu) (type u32 index))
         (when (< index hle-function-count) (setf (aref *hle-calls* index) (wrap 64 (+ (aref *hle-calls* index) 1))))
         (when (or (= *hle-log* 1) (>= *fmt-verbose* 3))
           (host-write-string "hle: ") (hle-name index) (host-write-string " (")
           (host-write-hex (hle-arg 0) 1) (host-write-string ", ") (host-write-hex (hle-arg 1) 1)
           (host-write-string ", ") (host-write-hex (hle-arg 2) 1) (host-write-string ") t")
           (host-write-hex *cur-thread* 1) (host-write-string " from ")
           (host-write-hex (mem-read 64 (aref (isa.x86:x86-gprs cpu) 4) :le) 1)
           (let ((bp (aref (isa.x86:x86-gprs cpu) 5)))
             (declare (type u64 bp))
             (host-write-string " <")
             (dotimes (i 14)
               (when (and (> bp #x1000000) (< bp #x100000000))
                 (host-write-string " ") (host-write-hex (mem-read 64 (+ bp 8) :le) 1)
                 (setq bp (mem-read 64 bp :le)))))
           (host-newline))
         ;; a call made again after its wait timed out spends the flag (thread.lisp)
         (let ((seq (thread-wait-seq)) (th *cur-thread*))
           (if (hle-todo-p index)
               (hle-todo-call cpu index)
               (case index
                 ,@(mapcar (lambda (d)
                             `(,(hd-index d)
                               ,(if (hd-init d)
                                    `(say 1 ,(format nil "hle: ~A::~A is data, called" (hd-lib d) (hd-name d)))
                                    `(,(hd-sym d) cpu))))
                           bodies)
                 (otherwise nil)))
           (thread-call-done seq th))
         nil)
       (defun hle-write-calls ()
         (dotimes (i hle-function-count)
           (let ((n (aref *hle-calls* i)))
             (when (> n 0)
               (say-on 0 "calls " (udec n) " ") (hle-name i) (host-newline))))
         nil))))

;; the executable's exit function (boot.lisp's hook)
(defhle "kit" "_kit_exit" (code)
  (say 1 "orbis: the program exited (" (udec code) ")")
  (setq *cpu-stopped* 1 *exit-code* code)
  0)

(defun orbis-exit-thunk () (+ +thunk-base+ (* 16 (hle-resolve 0 (orbis-nid "_kit_exit")))))
