;;;; dispatch.lisp - the HLE's dispatch, made once every function of the console's DLLs is loaded.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The last file of the area (files.cmake): the HLE's state reset at a
;;;; boot (each body file's), then (define-xsx-dispatch) (hle.lisp): the
;;;; table's stubs, the keys, HLE-RESOLVE, HLE-CALL, HLE-NAME.

(in-package :sys.xsx)

(defun hle-state-reset ()
  (xmem-reset)
  (xgr-reset)
  (xtask-reset)
  (xsys-reset)
  nil)

(defun hle-slice ()
  (xgr-pump)
  nil)

(defun hle-loaded ()
  (xmem-loaded)
  nil)

(define-xsx-dispatch)
