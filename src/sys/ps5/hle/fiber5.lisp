;;;; fiber5.lisp - libSceFiber's exports of libkernel functions on the PS5.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The PS5's libSceFiber also exports, by their plain names' NIDs, six libkernel functions: _umtx_op,
;;;; flock, getargc, getargv and (as _sceKernelRtldThreadAtexitIncrement and ..Decrement) the two
;;;; thread-exit counters ([KYTYPS5] src/libs/libKernel.cpp lists them among the fiber library's).
;;;; Each runs libkernel's HLE function of that name (kmisc.lisp, kproc.lisp, ksce.lisp).

(in-package :sys.orbis)

(defhle-aliases "libSceFiber"
  ("#04AjkP0jO9U" "_umtx_op")
  ("#9eMlfusH4sU" "flock")
  ("#iKJMWrAumPE" "getargc")
  ("#FJmglmTMdr4" "getargv")
  ("#Tz4RNUCBbGI" "sceKernelRtldThreadAtexitIncrement")
  ("#8OnWXlgQlvo" "sceKernelRtldThreadAtexitDecrement"))
