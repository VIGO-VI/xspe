;;;; package.lisp - the SYS.XSX package: the Xbox Series X|S's loader, memory map and HLE.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A Gen9 (GDK) title is an x86-64 PE32+ executable that imports the
;;;; console's DLLs (src/sys/xsx/README.md). The CPU is the shared x86-64
;;;; area's (SYS.X64); this package has the memory map (layout.lisp), the
;;;; PE32+ loader (pe.lisp), the start of the title (boot.lisp), and, in
;;;; the HLE area src/sys/xsx/hle, the console DLLs' functions.

(defpackage :sys.xsx
  (:use :cl :core :lib :isa.x86 :sys.x64)
  (:export
    ;; the memory map (layout.lisp)
    #:+image-base+ #:+image-end+ #:+stack-base+ #:+stack-end+ #:+teb-base+ #:+kdata-base+ #:+kdata-end+
    #:+hobj-base+ #:+hobj-end+ #:+heap-base+ #:+heap-end+ #:+virt-base+ #:+virt-end+ #:+phys-base+ #:+phys-end+
    ;; the loader (pe.lisp) and the start (boot.lisp)
    #:pe-load #:pe-reset #:*mod-count* #:*mod-base* #:*mod-size* #:*mod-entry* #:*mod-exc* #:*mod-exc-size*
    #:*link-hle* #:*link-module* #:*link-unknown* #:*link-api-sets* #:*link-api-sets-lacking* #:*unk-count* #:*hle-unknown-calls* #:*hle-todo-calls*
    #:xsx-load-title #:xsx-start #:hle-call #:hle-name #:hle-resolve #:hle-dll-p #:hle-boot #:hle-loaded #:hle-slice #:+hle-max+
    #:name-hash #:dll-hash #:+exit-thunk+))
