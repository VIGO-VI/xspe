;;;; apiabc.lisp - an ABC assembler that knows the packages of the Flash API.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *api-packages*
    '(("__AS3__.vec" "Vector")
      ("flash.display" "Bitmap" "BitmapData" "DisplayObject" "DisplayObjectContainer" "InteractiveObject"
        "Loader" "MovieClip" "Shader" "ShaderJob" "Shape" "Sprite")
      ("flash.events" "ErrorEvent" "Event" "EventDispatcher" "MouseEvent")
      ("flash.external" "ExternalInterface")
      ("flash.filters" "BevelFilter" "BlurFilter" "ColorMatrixFilter" "ConvolutionFilter"
        "DisplacementMapFilter" "DropShadowFilter" "GlowFilter" "GradientBevelFilter" "GradientGlowFilter"
        "ShaderFilter")
      ("flash.geom" "ColorTransform" "Matrix" "Matrix3D" "Point" "Rectangle" "Vector3D")
      ("flash.media" "Sound" "SoundTransform")
      ("flash.net" "SharedObject" "URLLoader" "URLLoaderDataFormat" "URLRequest" "URLVariables"
        "getClassByAlias" "registerClassAlias")
      ("avmplus" "describeTypeJSON")
      ("flash.system" "ApplicationDomain" "Capabilities" "LoaderContext")
      ("flash.text" "Font" "StyleSheet" "TextField" "TextFormat")
      ("flash.text.engine" "ElementFormat" "TextBlock" "TextLine")
      ("flash.ui" "Mouse")
      ("flash.utils" "ByteArray" "Dictionary" "Endian" "Timer" "describeType" "getDefinitionByName" "getQualifiedClassName"
        "getTimer" "setInterval" "setTimeout")
      ("flash.xml" "XMLNode")))

  (defun api-class-code (k classes done)
    "the code that defines class K, after its superclass if that is a class of the unit"
    (let* ((c (nth k classes)) (name (getf c :name)) (super (getf c :super))
           (s (position super classes :key (lambda (x) (getf x :name)))))
      (append (when (and s (not (member s done))) (api-class-code s classes done))
              (list (list 'findpropstrict name)
                    (if (eql super 0) '(pushnull) (list 'getlex super))
                    (list 'newclass k)
                    (list 'initproperty name)))))

  (defun api-code (code classes)
    "CODE with each (DEFCLASS K) as the instructions that a compiler writes for class K. They
     need the global object in scope, so the code starts with that."
    (if (not (find 'defclass code :key (lambda (f) (if (consp f) (first f) f)) :test #'eq))
        code
        (let ((done nil))
          (append (if (equal (subseq code 0 (min 2 (length code))) '((getlocal_0) (pushscope)))
                      nil
                      (list '(getlocal_0) '(pushscope)))
                  (loop for f in code
                        append (if (and (consp f) (eq (first f) 'defclass))
                                   (prog1 (api-class-code (second f) classes done) (push (second f) done))
                                   (list f)))))))

  (defun api-public (args)
    "ARGS with the empty string as the name of its public namespace 1"
    (let ((strings (copy-list (getf args :strings))))
      (if (or (null strings) (not (equal (first (getf args :namespaces)) '(22 1))) (equal (first strings) ""))
          args
          (append (list :strings (append strings (list ""))
                        :namespaces (cons (list 22 (+ 1 (length strings))) (rest (getf args :namespaces))))
                  args))))

  (defun api-script-code (code index scripts)
    "CODE of method INDEX. If a script starts there and no code makes the classes of its traits,
     the code that makes them comes first, as a compiler writes it"
    (let ((s (find index scripts :key (lambda (x) (getf x :init)))))
      (if (or (null s)
              (find-if (lambda (f) (and (consp f) (member (first f) '(newclass defclass)))) code))
          code
          (append (loop for tr in (getf s :straits)
                        when (eq (first tr) :class) collect (list 'defclass (third tr)))
                  code))))

  (defun api-abc-bytes (&rest args)
    "AVM2-ABC-BYTES with ARGS, where a public multiname of an API class or function gets the
     namespace of its package, and a class without :CINIT an empty static initialiser"
    (setq args (api-public args))
    (let* ((nm (length (getf args :methods)))
           (classes (loop for c in (getf args :classes)
                          collect (if (getf c :cinit) c (append c (list :cinit nm)))))
           (methods (loop for m in (getf args :methods) for i from 0
                          collect (append (list :code (api-code (api-script-code (getf m :code) i
                                                                                 (getf args :scripts))
                                                                classes)
                                                :maxstack (+ 4 (getf m :maxstack 8)))
                                          m)))
           (strings (copy-list (getf args :strings))) (spaces (copy-list (getf args :namespaces)))
           (names (loop for m in (getf args :multinames)
                        collect (let* ((s (and (= (first m) 7) (nth (- (third m) 1) strings)))
                                       (p (and s (first (find-if (lambda (r) (member s (rest r) :test #'equal))
                                                                 *api-packages*)))))
                                  (if (null p)
                                      m
                                      (progn
                                        (unless (member p strings :test #'equal)
                                          (setq strings (append strings (list p))))
                                        (let ((ns (list 22 (+ 1 (position p strings :test #'equal)))))
                                          (unless (member ns spaces :test #'equal)
                                            (setq spaces (append spaces (list ns))))
                                          (list 7 (+ 1 (position ns spaces :test #'equal)) (third m)))))))))
      (apply #'isa.avm2:avm2-abc-bytes :strings strings :namespaces spaces :multinames names
             :classes classes
             :methods (append methods (list '(:nparams 0 :locals 1 :maxstack 1 :code ((returnvoid)))))
             args))))
