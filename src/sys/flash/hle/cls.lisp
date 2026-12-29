;;;; cls.lisp - the byte table of the builtin classes and their members, from gen/api.lisp.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The table: for each class its flags, superclass, family, size of the
;;;; members, package and name; then for each
;;;; member a byte (kind, plus 8 for a static one), type and name, and the value of a constant.
;;;; A 0 byte ends the members, and 255 the table. NAT.LISP reads it once at the start.

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; A class that has a record of natives of its own. Another class answers the natives of the
  ;; nearest superclass that is here, or those of *HLE-MORE-CLASS*.
  (defparameter *cls-groups*
    '(("Object" *hle-object-class*) ("MovieClip" *hle-display-class*)
      ("Stage" *hle-stage-class*) ("EventDispatcher" *hle-event-class*) ("Event" *hle-eventobj-class*)
      ("Timer" *hle-timer-class*) ("TextField" *hle-textfield-class*)
      ("TextFormat" *hle-textformat-class*) ("StyleSheet" *hle-stylesheet-class*) ("Point" *hle-point-class*)
      ("TextBlock" *hle-textblock-class*) ("TextLine" *hle-textline-class*)
      ("ElementFormat" *hle-elementformat-class*)
      ("Rectangle" *hle-rect-class*) ("Matrix" *hle-matrix-class*)
      ("BitmapData" *hle-bitmapdata-class*) ("Bitmap" *hle-bitmap-class*)
      ("Sound" *hle-sound-class*) ("SoundChannel" *hle-soundchannel-class*)
      ("SoundTransform" *hle-soundtransform-class*) ("Font" *hle-font-class*)
      ("URLRequest" *hle-urlrequest-class*)
      ("URLLoader" *hle-urlloader-class*) ("URLVariables" *hle-urlvariables-class*)
      ("Loader" *hle-loader-class*) ("LoaderInfo" *hle-loaderinfo-class*)
      ("XML" *hle-xml-class*) ("XMLList" *hle-xmllist-class*) ("RegExp" *hle-regexp-class*)
      ("QName" *hle-qname-class*) ("Namespace" *hle-namespace-class*)
      ("Array" *hle-array-class*) ("Date" *hle-date-class*) ("String" *hle-string-class*)
      ("Vector" *hle-vector-class*) ("Dictionary" *hle-dictionary-class*)
      ("ByteArray" *hle-bytearray-class*) ("Error" *hle-error-class*)
      ("BlurFilter" *hle-blurfilter-class*) ("DropShadowFilter" *hle-dropshadowfilter-class*)
      ("GlowFilter" *hle-glowfilter-class*) ("ColorMatrixFilter" *hle-colormatrixfilter-class*)
      ("BevelFilter" *hle-bevelfilter-class*) ("ConvolutionFilter" *hle-convolutionfilter-class*)
      ("DisplacementMapFilter" *hle-displacementmapfilter-class*)
      ("GradientGlowFilter" *hle-gradientglowfilter-class*)
      ("GradientBevelFilter" *hle-gradientbevelfilter-class*) ("ShaderFilter" *hle-shaderfilter-class*)
      ("Shader" *hle-shader-class*) ("ShaderData" *hle-shaderdata-class*)
      ("ShaderInput" *hle-shaderinput-class*) ("ShaderParameter" *hle-shaderparameter-class*)
      ("ShaderJob" *hle-shaderjob-class*)
      ("NetConnection" *hle-netconn-class*) ("NetStream" *hle-netstream-class*)
      ("Video" *hle-video-class*)))

  (defun cls-flat (packages)
    "a list of (package name superclass-name flag-byte interfaces members), in order"
    (loop for p in packages
          append (loop for (name sup attrs . members) in (rest p)
                       collect (list (first p) name
                                     (cond (sup sup)
                                           ((or (member :interface attrs) (equal name "Object")) nil)
                                           (t "Object"))
                                     (+ (if (member :dynamic attrs) 0 1) (if (member :interface attrs) 2 0)
                                        (if (member :final attrs) 4 0)
                                        (if (member name '("Array" "Vector") :test #'equal) 8 0))
                                     (rest (find-if #'consp attrs)) members))))

  (defun cls-index (flat)
    "class name -> its number from 1 and its row"
    (let ((h (make-hash-table :test 'equal)) (n 0))
      (dolist (c flat h) (setf (gethash (second c) h) (cons (incf n) c)))))

  (defun cls-place (name index)
    "the number of class NAME from 1, or 0"
    (let ((e (gethash name index))) (if e (car e) 0)))

  (defun cls-family (name index)
    "the number of the class whose natives class NAME answers, 0 for *HLE-MORE-CLASS*"
    (loop
      (let ((c (cdr (gethash name index))))
        (when (null c) (return 0))
        (when (and (assoc name *cls-groups* :test #'equal) (not (equal name "Object")))
          (return (cls-place name index)))
        (when (equal name "DisplayObject") (return (cls-place "MovieClip" index)))
        (setq name (third c)))))

  (defparameter *cls-index* nil)        ; the index of the class table, for API-CLASS

  (defun cls-text (s) (cons (length s) (map 'list #'char-code s)))
  (defun cls-le (v n) (loop for i below n collect (ldb (byte 8 (* 8 i)) v)))

  (defun cls-type (name index)
    "a type as in ISA.AVM2 (+TY-...+), or 16 and up for a class"
    (let ((k (position name '("*" "void" "int" "uint" "Number" "Boolean" "String" "Object" "" "Function" "Class")
                       :test #'equal)))
      (cond (k (+ k 1))
            ((or (equal name "Vector") (null (gethash name index))) 1)
            (t (+ 16 (cls-place name index))))))

  (defun cls-const (type v)
    "a constant: its value tag, then a string or 8 bytes"
    (cond ((stringp v) (cons 6 (cls-text v)))
          ((equal type "Number") (cons 5 (cls-le v 8)))
          ((equal type "Boolean") (cons 2 (cls-le v 8)))
          ((equal type "uint") (cons 4 (cls-le (ldb (byte 32 0) v) 8)))
          (t (cons 3 (cls-le (ldb (byte 32 0) v) 8)))))

  (defun cls-member-bytes (group index)
    (let* ((k (first group)) (type (second group))
           (static (member k '(:static-var :static-const :static-fn :static-get :static-set :static-prop)))
           (code (+ (ecase k ((:var :static-var) 1) (:static-const 2) ((:fn :static-fn) 3)
                      ((:get :static-get) 4) ((:set :static-set) 5) ((:prop :static-prop) 6))
                    (if static 8 0)))
           (names (cddr group)) (out nil))
      (loop
        (when (null names) (return out))
        (let ((n (pop names)))
          (setq out (append out (list code) (cls-le (cls-type type index) 2) (cls-text n)
                            (if (eq k :static-const) (cls-const type (pop names)) nil)))))))

  (defun cls-bytes (flat index)
    (append (loop for c in flat
                  append (let ((mem (loop for g in (sixth c) append (cls-member-bytes g index))))
                           (append (list (fourth c)) (cls-le (if (third c) (cls-place (third c) index) 0) 2)
                                   (cls-le (cls-family (second c) index) 2) (cls-le (+ 1 (length mem)) 2)
                                   (loop for i below 2
                                         append (cls-le (if (nth i (fifth c)) (cls-place (nth i (fifth c)) index) 0) 2))
                                   (cls-text (first c)) (cls-text (second c))
                                   mem (list 0))))
            (list 255))))

(defmacro define-builtin-classes (&rest packages)
  "each package is (name class...), a class (name superclass (attribute...) member-group...), and a
   group (kind type name...), with the value after each name of a constant"
  (let* ((flat (cls-flat packages)) (index (cls-index flat)) (bytes (cls-bytes flat index)))
    (setq *cls-index* index)
    `(progn
       (declaim (type (simple-array (unsigned-byte 8) (,(length bytes))) *cls-table*))
       (defparameter *cls-table*
         (make-array ,(length bytes) :element-type '(unsigned-byte 8) :initial-contents ',bytes))
       (defconstant +cls-n+ ,(length flat))
       (defun cls-groups-set ()
         "point the variable of each group at its record"
         (setq ,@(loop for (name var) in *cls-groups*
                       append (list var `(cls-rec ,(cls-place name index)))))
         1))))

(defmacro api-class (name)
  "the record of the builtin class NAME, a constant offset into the records"
  (let ((n (cls-place name *cls-index*)))
    (when (= n 0) (error "api-class: no builtin class ~A" name))
    `(cls-rec ,n)))

(declaim (type u32 *cls-recs*))
(defparameter *cls-recs* 0)             ; the records of the builtin classes, one after another

(defun cls-rec (n)
  "the record of class N, from 1"
  (declare (type u32 n))
  (+ *cls-recs* (* (- n 1) isa.avm2:+avm2-cls-header+)))
