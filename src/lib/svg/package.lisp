;;;; package.lisp - package LIB.SVG for pure-Lisp SVG parsing and geometry.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :lib.svg
  (:use :cl :core :lib)
  (:export
   ;; xml.lisp
   #:+svg-tok-eof+ #:+svg-tok-open+ #:+svg-tok-close+ #:+svg-tok-selfclose+
   #:+svg-tok-attr+ #:+svg-tok-text+ #:+svg-tok-err+
   #:svg-xml #:make-svg-xml #:svg-xml-init #:svg-xml-next
   #:svg-xml-tok #:svg-xml-name-ea #:svg-xml-name-len
   #:svg-xml-val-ea #:svg-xml-val-len #:svg-xml-err
   #:svg-xml-decode-entity
   ;; path.lisp
   #:+svg-seg-move+ #:+svg-seg-line+ #:+svg-seg-quad+ #:+svg-seg-cubic+
   #:+svg-seg-arc+ #:+svg-seg-close+
   #:svg-parse-num #:svg-path-parse))
