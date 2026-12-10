;;;; params.lisp - the Xbox Series X|S's build-time parameters of the shared x86-64 area (src/sys/x64).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The guest's calling convention is Microsoft's x64 one ([MSX64ABI],
;;;; src/core/hook.lisp's :win64); the HLE thunks are 1 MiB from #x10000,
;;;; 16 bytes each, below the images (layout.lisp has the whole map).

(in-package :sys.x64)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *x64-abi* :win64 "the guest's calling convention, a constant of the build"))

(defconstant +thunk-base+ #x00010000)
(defconstant +thunk-size+ #x00100000)
