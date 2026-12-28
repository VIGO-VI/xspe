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
   #:svg-parse-num #:svg-path-parse
   ;; xform.lisp
   #:svg-cos-sin #:svg-xf-ident #:svg-xf-mul #:svg-xf-apply
   #:svg-xf-parse #:svg-viewbox-fit
   ;; color.lisp
   #:svg-srgb-to-lin #:svg-lin-to-srgb8 #:svg-p3-to-linsrgb
   #:svg-rec2020-to-linsrgb #:svg-color-parse
   ;; rast.lisp
   #:+svg-fill-nonzero+ #:+svg-fill-evenodd+
   #:svg-rast-reset #:svg-rast-edge #:svg-rast-quad #:svg-rast-cubic
   #:svg-rast-load-path #:svg-rast-fill-rgba8 #:svg-rast-fill-hdr
   ;; css.lisp
   #:svg-css #:make-svg-css #:svg-css-init #:svg-css-next
   #:svg-css-name-ea #:svg-css-name-len #:svg-css-val-ea #:svg-css-val-len
   ;; shapes.lisp
   #:svg-shape-rect #:svg-shape-ellipse #:svg-shape-circle #:svg-shape-poly
   ;; stroke.lisp
   #:+svg-cap-butt+ #:+svg-cap-round+ #:+svg-cap-square+
   #:svg-stroke-seg #:svg-stroke-path
   ;; render.lisp
   #:svg-render-doc #:svg-render-rgba8 #:svg-render-hdr))
