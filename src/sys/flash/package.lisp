;;;; package.lisp - the SYS.FLASH package: Flash Player runtime around AVM1 and AVM2.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :sys.flash
  (:use :cl :core :lib)
  (:export
    ;; loader and runtime (link.lisp, rt.lisp)
    #:rt-load #:rt-start #:audio-start #:rt-slice #:input-frame #:rt-going-p #:rt-run #:rt-report
    #:movie-reset #:movie-run #:movie-render #:movie-render-cached #:movie-render-sig #:movie-render-vec2d-record
    #:v2d-edge #:v2d-layer #:v2d-grad-fill #:v2d-bmp-fill #:v2d-mask-cmd #:v2d-layer-fill
    #:v2d-retained-ready-p #:v2d-geom-reset #:v2d-geom-begin #:v2d-geom-put #:v2d-geom-end #:v2d-retained-layer
    #:v2d-emit-edge #:v2d-emit-tri #:v2d-emit-quad #:*v2d-gcol* #:*v2d-grat* #:*v2d-why* #:*v2d-nedge*
    #:hle-avm2-render #:hle-avm2-render-sig #:hle-avm2-render-vec2d-record
    #:*flash-stage-w* #:*flash-stage-h* #:*flash-bg*
    #:*fb-ea* #:*fb-w* #:*fb-h* #:*fb-ok*
    #:*rt-vm* #:*rt-stop* #:*rt-arg* #:*rt-swf-bytes* #:*rt-avm1* #:*rt-avm2*
    #:+vm-none+ #:+vm-avm1+ #:+vm-avm2+
    #:+rt-ok+ #:+rt-format+ #:+rt-unsupported+ #:+rt-no-code+
    #:+rt-no-global+ #:+rt-no-method+ #:+rt-no-prop+ #:+rt-no-class+
    #:+rt-no-api+ #:+rt-refused+ #:+rt-illegal+ #:+rt-pending+ #:+rt-no-heap+ #:+rt-budget+
    #:+rt-swf+ #:+rt-swf-room+ #:*rt-dir-ea* #:*rt-dir-len* #:*rt-swf-path-len*))
