;;;; swpkg.lisp - the PRESENT package of a build whose GPU host is the CPU: the software rasterizer (XSPE_GPU=sw).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The same presenter interface as i9pkg.lisp's and sgpkg.lisp's, for the machines and the run layer:
;;;; open, poll, close, pictures, shots. Its draws are the abstract graphics state (src/core/gfx.lisp)
;;;; drawn by the algorithm of swraster.lisp, on the CPU, with Vulkan's rasterization rules; ctil maps
;;;; its independent loops onto the host's lanes and workers (docs/ctil.md, "Independent loops"). A
;;;; machine's pair gives the programs (swshade.lisp's hooks) and the events.

(defpackage :present
  (:use :cl :core)
  (:export
    ;; the presenter (swframe.lisp)
    #:present-open #:present-close #:present-poll #:present-video-mode
    ;; pictures a machine makes itself
    #:present-picture #:present-picture-put #:present-picture-guest #:present-show #:present-show-black
    #:present-pair-summary #:present-shot
    ;; the rasterizer (swraster.lisp): the state's clears, draws and flips
    #:present-sw-clear #:present-sw-draw #:present-sw-flip #:present-sw-status #:present-sw-surface-pixel
    #:present-sw-write-back
    #:+sw-varyings+ #:+sw-targets+
    ;; the programs (swshade.lisp): the hooks a machine's pair defines again, and what they read and write
    #:present-sw-program-begin #:present-sw-vertex #:present-sw-fragment #:present-sw-sample
    #:present-sw-texel-offset #:+sw-no-offset+
    #:sw-in-attr #:sw-set-attr #:sw-vs-out #:sw-fs-in #:sw-fs-out #:sw-fs-x #:sw-fs-y #:sw-fs-z #:sw-fs-w
    #:sw-fs-facing #:sw-fs-set-depth #:*sw-varying-mask* #:*sw-varying-interp* #:*sw-fs-kills*
    #:*sw-fs-writes-depth* #:sw-shade #:+sw-reason-count+ #:sw-refuse
    ;; the platform's screen (vdhosts.lisp)
    #:host-scr-open #:host-scr-begin #:host-scr-put #:host-scr-show #:host-scr-poll #:host-scr-dump #:host-scr-close
    ;; what the run layer's title reads (vdhosts.lisp)
    #:host-vkp-title #:host-vkp-title-fact #:*present* #:pr-open #:pr-frames))
