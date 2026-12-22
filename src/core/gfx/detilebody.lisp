;;;; detilebody.lisp - the detile shader's body, the same for every SX sink: the lane's form in SX's terms.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; DEFINE-DETILE (detile.lisp for the Vulkan host's SPIR-V, detilegrv.lisp for grv on the raw GPUs) makes
;;;; its body with DETILE-BODY-DEFUN, from DETILE-FORM of the lane (see detile.lisp's header). The body
;;;; uses only what both sinks give: SX forms, SX-GID, SX-CONST, SX-WHEN-BEGIN and -END, and the sink's
;;;; DETILE-DIV, DETILE-REM and DETILE-STORE.
;;;;
;;;;   (detile-body-defun body lane es)   the form (defun BODY () ...) of LANE with the layout words ES

(in-package :present)

;;; ---- a lane's body in SX's terms ----------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun detile-strip (body)
    "BODY without its declarations"
    (remove-if (lambda (x) (and (consp x) (eq (car x) 'declare))) body))

  (defun detile-form (f)
    "lane form F as an SX form (see the header)"
    (cond
      ((integerp f) f)
      ((and (symbolp f) (> (length (symbol-name f)) 2) (char= (char (symbol-name f) 0) #\+)
            (char= (char (symbol-name f) (- (length (symbol-name f)) 1)) #\+))
       `(sx-const ,f))
      ((atom f) f)
      ((assoc (car f) *shade-lanes*)
       (destructuring-bind (params body) (cdr (assoc (car f) *shade-lanes*))
         (detile-form (sublis (mapcar #'cons params (cdr f)) body))))
      ((eq (car f) 'wrap)
       (if (>= (second f) 32)
           (detile-form (third f))
           `(logand ,(detile-form (third f)) ,(- (ash 1 (second f)) 1))))
      ((member (car f) '(let let*))
       (let ((body (detile-strip (cddr f))))
         `(let ,(mapcar (lambda (b) (list (first b) (detile-form (second b)))) (second f))
            ,(detile-form (car (last body))))))
      ((eq (car f) 'progn) (detile-form (car (last (detile-strip (cdr f))))))
      ((and (eq (car f) 'ash) (not (integerp (third f))))
       (let ((k (third f)))
         (if (and (consp k) (eq (car k) '-) (null (cddr k)))
             `(shr ,(detile-form (second f)) ,(detile-form (second k)))
             `(shl ,(detile-form (second f)) ,(detile-form k)))))
      ((member (car f) '(truncate rem))
       `(,(if (eq (car f) 'truncate) 'detile-div 'detile-rem) (sx ,(detile-form (second f)))
         (sx ,(detile-form (third f)))))
      (t (cons (car f) (mapcar #'detile-form (cdr f)))))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun detile-body-defun (body lane es)
    "(defun BODY () ...): the shader's function over the block's words (detile.lisp's header), from LANE"
    `(defun ,body ()
      "the shader's function: word w of the output from the source bytes LANE puts there"
      (let* ((w (sx (+ (sx-gid 0) (* (sx-gid 1) (param 6)))))
             (merge (sx-when-begin (sx (< w (param 0)))))
             ,@(loop for e in es for k from 8 collect `(,e (sx (param ,k)))))
        (declare (type u32 w merge ,@es))
        ;; the word path: one offset, one load
        (let ((m2 (sx-when-begin (sx (= (param 7) 1)))))
          (declare (type u32 m2))
          (let* ((i (sx (ash w 2))) (row (detile-div i (sx (param 3)))) (x (detile-rem i (sx (param 3))))
                 (y (detile-rem row (sx (param 4)))) (z (detile-div row (sx (param 4))))
                 (off (sx ,(detile-form `(,lane x y z ,@es)))))
            (declare (type u32 i row x y z off))
            (detile-store (sx (+ (param 2) w)) (sx (param (min (+ (param 1) (lsr off 2)) (param 5))))))
          (sx-when-end m2))
        ;; the byte path: four offsets, four loads
        (let ((m2 (sx-when-begin (sx (= (param 7) 0)))) (v (sx 0)))
          (declare (type u32 m2 v))
          (dotimes (b 4)
            (let* ((i (sx (+ (ash w 2) (sx-const b)))) (row (detile-div i (sx (param 3))))
                   (x (detile-rem i (sx (param 3)))) (y (detile-rem row (sx (param 4)))) (z (detile-div row (sx (param 4))))
                   (off (sx ,(detile-form `(,lane x y z ,@es))))
                   (byte (sx (logand (lsr (param (min (+ (param 1) (lsr off 2)) (param 5))) (shl (logand off 3) 3))
                                     255))))
              (declare (type u32 i row x y z off byte))
              (setq v (sx (logior v (shl byte (sx-const (* 8 b))))))))
          (detile-store (sx (+ (param 2) w)) v)
          (sx-when-end m2))
        (sx-when-end merge))
      nil)))

(defmacro define-present-detile-elem-body ((x y mode pitch log2 tiles) form &key layouts)
  "Shared 4-mode element-index detile shader body for replay presenters (vkgfx.lisp on SPIR-V, mtlgfx.lisp on AIR).
   Block layout: 0 out-words, 1 src-word, 2 dst-word, 3 width, 4 height, 5 last-word, 6 row-invocations,
   7 mode, 8 log2(bytes), 9 pal-word, 10 kind (0 plain, 1 8-bit pal, 2 4-bit pal), 11 pitch, 12 log2, 13 tiles."
  (labels ((sx-syms (f)
             (cond ((consp f) (cons (sx-syms (car f)) (sx-syms (cdr f))))
                   ((and (symbolp f) (string= (symbol-name f) "SHL")) 'shl)
                   ((and (symbolp f) (string= (symbol-name f) "LSR")) 'lsr)
                   (t f))))
    `(progn
       ,@(mapcar (lambda (l) `(define-sx ,(first l) ,(second l) ,(sx-syms (third l)))) (symbol-value layouts))
       (defun present-detile-elem (,x ,y)
         (declare (type u32 ,x ,y))
         (sx (let ((,mode (param 7)))
               ,(sublis `((,pitch . (param 11)) (,log2 . (param 12)) (,tiles . (param 13))) (sx-syms form)))))
       (defun present-detile-byte (s)
         (declare (type u32 s))
         (sx (logand (lsr (param (min (+ (param 1) (lsr s 2)) (param 5)))
                          (shl (logand s 3) 3)) 255)))
       (defun present-detile-body ()
         (let* ((w (sx (+ (sx-gid 0) (* (sx-gid 1) (param 6)))))
                (merge (sx-when-begin (sx (< w (param 0))))))
           (let ((m2 (sx-when-begin (sx (and (= (param 10) 0) (>= (param 8) 2))))))
             (let* ((es2 (sx (- (param 8) 2))) (e (sx (lsr w es2)))
                    (x (detile-rem e (sx (param 3)))) (y (detile-div e (sx (param 3))))
                    (se (present-detile-elem x y))
                    (idx (sx (min (+ (param 1) (+ (shl se es2) (logand w (- (shl 1 es2) 1)))) (param 5)))))
               (detile-store (sx (+ (param 2) w)) (sx (param idx))))
             (sx-when-end m2))
           (let ((m2 (sx-when-begin (sx (and (= (param 10) 0) (< (param 8) 2))))))
             (let ((v (sx 0)))
               (dotimes (b 4)
                 (let* ((at (sx (+ (ash w 2) (sx-const b)))) (es (sx (param 8)))
                        (e (sx (lsr at es)))
                        (x (detile-rem e (sx (param 3)))) (y (detile-div e (sx (param 3))))
                        (se (present-detile-elem x y))
                        (s (sx (+ (shl se es) (logand at (- (shl 1 es) 1)))))
                        (bits (sx-const (* 8 b))))
                   (setq v (sx (logior v (shl (present-detile-byte s) bits))))))
               (detile-store (sx (+ (param 2) w)) v))
             (sx-when-end m2))
           (let ((m2 (sx-when-begin (sx (= (param 10) 1)))))
             (let* ((x (detile-rem w (sx (param 3)))) (y (detile-div w (sx (param 3))))
                    (se (present-detile-elem x y)))
               (detile-store (sx (+ (param 2) w)) (sx (param (min (+ (param 9) (present-detile-byte se)) (param 5))))))
             (sx-when-end m2))
           (let ((m2 (sx-when-begin (sx (= (param 10) 2)))))
             (let* ((x (detile-rem w (sx (param 3)))) (y (detile-div w (sx (param 3))))
                    (se (present-detile-elem x y))
                    (i (sx (logand (lsr (present-detile-byte (sx (lsr se 1))) (shl (logand se 1) 2)) 15))))
               (detile-store (sx (+ (param 2) w)) (sx (param (min (+ (param 9) i) (param 5))))))
             (sx-when-end m2))
           (sx-when-end merge))
         nil))))
