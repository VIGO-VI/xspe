;; the devirtualisation strategy (src/rec/devirt.lisp) on A64 code: the fold made from the A64 description (no
;; A64 case in it), the RTTI reader (src/core/rtti.lisp) of the aapcs64 object model over a hand-built Itanium
;; image (the classes of tests/core/rtti.lisp: Base; Derived : Base; Leaf : Derived; Other; Mix : Base, Other).
;; The words are llvm-mc 19.1.7's (-triple=aarch64 -show-encoding) for the listed instructions. Each indirect
;; branch through a slot: its decision (direct, guarded on the vptr, guarded on the slot, none) and target

(in-package :core)

(declaim (type (simple-array u8 (16384)) *img*) (type u8 *img-be*))
(defparameter *img* (make-array 16384 :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *img-be* 0 "1: the image is big-endian")
(defconstant +img-org+ #x100000)

(defun img-read (n a)
  "the N-byte value at guest address A of the image, in its byte order (0 outside it)"
  (declare (type u64 n a))
  (let ((v 0))
    (declare (type u64 v))
    (dotimes (k n)
      (let* ((i (if (= *img-be* 1) k (- n 1 k)))
             (o (- (+ a i) +img-org+)))
        (setq v (wrap 64 (logior (ash v 8) (if (and (>= o 0) (< o 16384)) (aref *img* o) 0))))))
    v))

(defun img-put (n a v)
  (dotimes (k n)
    (let ((i (if (= *img-be* 1) (- n 1 k) k)))
      (setf (aref *img* (+ (- a +img-org+) i)) (ldb (byte 8 (* 8 k)) v)))))

(defun img-str (a s)
  (loop for ch across s for k from 0 do (setf (aref *img* (+ (- a +img-org+) k)) (char-code ch)))
  (setf (aref *img* (+ (- a +img-org+) (length s))) 0))

(defun img-clear (be) (dotimes (k 16384) (setf (aref *img* k) 0)) (setq *img-be* be))

;;; ---- Itanium: Base; Derived : Base; Leaf : Derived; Other; Mix : Base, Other ---------------------------
;; W the pointer's bytes; CODE (a function's address in the code range: F's), the code at #x100000-#x101000,
;; the read-only data at #x101000-#x104000
(defun itanium-image (w code)
  (let* ((ro #x101000) (x1 #x103F00) (x2 #x103F40) (x3 #x103F80)
         (names '(("4Base" . #x101800) ("7Derived" . #x101810) ("4Leaf" . #x101820) ("5Other" . #x101830)
                  ("3Mix" . #x101840)))
         (tb ro) (td (+ ro (* 2 w))) (tl (+ ro (* 5 w))) (to (+ ro (* 8 w))) (tm (+ ro (* 10 w)))
         (p (+ ro #x200)))
    (dolist (n names) (img-str (cdr n) (car n)))
    (flet ((word (a v) (img-put w a v))
           (name (s) (cdr (assoc s names :test #'string=))))
      ;; the type_infos: __class (x1), __si (x2), __vmi (x3) [ITANIUMCXX] 2.9.4
      (word tb x1) (word (+ tb w) (name "4Base"))
      (word td x2) (word (+ td w) (name "7Derived")) (word (+ td (* 2 w)) tb)
      (word tl x2) (word (+ tl w) (name "4Leaf")) (word (+ tl (* 2 w)) td)
      (word to x1) (word (+ to w) (name "5Other"))
      (word tm x3) (word (+ tm w) (name "3Mix"))
      (img-put 4 (+ tm (* 2 w)) 0) (img-put 4 (+ tm (* 2 w) 4) 2)
      (word (+ tm (* 2 w) 8) tb) (word (+ tm (* 3 w) 8) (logior (ash 0 8) 2))
      (word (+ tm (* 4 w) 8) to) (word (+ tm (* 5 w) 8) (logior (ash w 8) 2))
      ;; the vtables, each [offset to top][type_info][slots], a 0 word after each group [ITANIUMCXX] 2.5.2
      (let ((groups (list (list tb 0 '(:base-d0 :base-foo :base-bar))
                          (list td 0 '(:der-d0 :base-foo :der-bar))
                          (list tl 0 '(:leaf-d0 :base-foo :leaf-bar))
                          (list to 0 '(:other-a))
                          (list tm 0 '(:mix-d0 :base-foo :base-bar :mix-extra))
                          (list tm (- w) '(:mix-other-a))
                          ;; a vtable of a class built with no RTTI: the type_info slot 0 (:untyped-vtables)
                          (list 0 0 '(:other-a :base-foo))))
            (aps nil))
        (dolist (g groups)
          (word p (ldb (byte (* 8 w) 0) (second g))) (word (+ p w) (first g))
          (push (+ p (* 2 w)) aps)
          (loop for f in (third g) for k from 0 do (word (+ p (* 2 w) (* k w)) (funcall code f)))
          (setq p (+ p (* 2 w) (* w (length (third g))) w)))
        (list :tiv (list x1 x2 x3) :aps (reverse aps) :tis (list tb td tl to tm))))))

(defparameter *fns* '(:base-d0 :base-foo :base-bar :der-d0 :der-bar :leaf-d0 :leaf-bar :other-a :mix-d0
                      :mix-extra :mix-other-a))
(defun fn-addr (f) (+ #x100000 (* 16 (1+ (position f *fns*)))))
(defun fn-name (a)
  (let ((k (and (> a #x100000) (zerop (mod (- a #x100000) 16)) (1- (/ (- a #x100000) 16)))))
    (if (and k (< k (length *fns*))) (string-downcase (symbol-name (nth k *fns*))) (format nil "#x~X" a))))

(define-rtti dvr :abi aapcs64 :read img-read :classes 64 :vtables 64 :bases 64 :sites 16)

(img-clear 0)
(defparameter *m* (itanium-image 8 #'fn-addr))
;; an object at #x103800 in writable data (past the read-only range), its vptr Leaf's
(img-put 8 #x103800 (nth 2 (getf *m* :aps)))
(dvr-reset)
(dvr-ranges #x100000 #x104000 #x101000 #x103000 #x100000 #x101000)
(dvr-learn) (dvr-scan) (dvr-finish)
(format t "vtables: ~{#x~X~^ ~}~%" (loop for v below dvr-nvt collect (aref dvr-vt-ap v)))

(in-package :rec)
(define-rec-devirt dv :isa isa.a64::a64 :decode isa.a64:a64-decode :rtti core::dvr :abi aapcs64)

(defparameter *code*
  '((:begin "a constructor's store, then the call: proven")
    (#xd2824808 "mov x8, #0x1240 (Derived's vtable)") (#xf2a00208 "movk x8, #16, lsl #16")
    (#xf9000008 "str x8, [x0]") (#xf9400009 "ldr x9, [x0]") (#xf940052a "ldr x10, [x9, #8]")
    (#xd63f0140 "blr x10")
    (:note "the object's register written: its vptr not known")
    (#x91002000 "add x0, x0, #8") (#xf9400009 "ldr x9, [x0]") (#xf940092a "ldr x10, [x9, #16]")
    (#xd63f0140 "blr x10")
    (:note "a slot of a vtable whose address is a constant")
    (#xf940050b "ldr x11, [x8, #8]") (#xd63f0160 "blr x11")
    (:note "an object at a known address: its vptr seen now (Leaf's), the call guarded")
    (#xd2870001 "mov x1, #0x3800") (#xf2a00201 "movk x1, #16, lsl #16") (#xf9400022 "ldr x2, [x1]")
    (#xf9400843 "ldr x3, [x2, #16]") (#xd63f0060 "blr x3")
    (:begin "an object not known: slot 3, which one vtable has")
    (#xf9400004 "ldr x4, [x0]") (#xf9400c85 "ldr x5, [x4, #24]") (#xd63f00a0 "blr x5")
    (:note "slot 0, which every vtable has, all different")
    (#xf9400085 "ldr x5, [x4]") (#xd63f00a0 "blr x5")
    (:note "a tail call through a constant vtable's slot")
    (#xd2824806 "mov x6, #0x1240") (#xf2a00206 "movk x6, #16, lsl #16") (#xf94008c7 "ldr x7, [x6, #16]")
    (#xd61f00e0 "br x7")
    (:begin "the zero register as an address register: nothing known")
    (#xd29fffe8 "mov x8, #0xffff") (#xaa1f03e8 "mov x8, xzr (orr x8, xzr, xzr)") (#xf940050b "ldr x11, [x8, #8]")
    (#xd63f0160 "blr x11")))

(let ((pc #x100000))
  (dolist (x *code*)
    (cond ((eq (first x) :begin) (dv-begin) (format t "-- ~A~%" (second x)))
          ((eq (first x) :note) (format t "-- ~A~%" (second x)))
          (t (let ((k (dv-step (first x) pc)))
               (format t "  ~A~A~%" (second x)
                       (cond ((= k 0) "")
                             ((= k 2) (format nil ": guarded on the vptr #x~X, target ~A, why ~D"
                                              core::dvr-guard (core::fn-name core::dvr-target) core::dvr-why))
                             (t (format nil ": ~A, target ~A, why ~D" (if (= k 1) "direct" "guarded on the slot")
                                        (core::fn-name core::dvr-target) core::dvr-why)))))))
    (setq pc (+ pc 4))))
(format t "branches through a slot ~D: none ~D, direct ~D, guarded on the vptr ~D, guarded on the slot ~D~%"
        (aref dv-counts 0) (aref dv-counts 1) (aref dv-counts 2) (aref dv-counts 3) (aref dv-counts 4))
