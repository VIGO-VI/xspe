;;;; defformats.lisp - the forms of gen/formats.lisp (Mesa's pan_format.c tables and u_format.yaml's layouts): formats.lisp reads them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.mali)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *mali-format-entries* nil "((macro args archs) ...) in gen/formats.lisp's order")
  (defvar *mali-format-defines* nil "((kind name value archs) ...)")
  (defvar *mali-pipe-formats* nil "((name . plist) ...) in order")
  (defconstant +mali-format-base+ #x1C000))

(defmacro defmali-format (macro args &key archs)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *mali-format-entries* (append *mali-format-entries* (list (list ,macro ',args ',archs))))))

(defmacro defmali-format-define (kind name &optional value &key archs)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (push (list ,kind ,name ',value ',archs) *mali-format-defines*)))

(defmacro defpipe-format (name &rest plist)
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (unless (assoc ,name *mali-pipe-formats* :test #'string=)
       (setq *mali-pipe-formats* (append *mali-pipe-formats* (list (cons ,name ',plist)))))))
