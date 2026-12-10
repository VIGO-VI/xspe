;;;; kposix.lisp - libScePosix's PS5 exports that libkernel also has: each runs libkernel's function.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The PS5's libScePosix exports four functions under NIDs of its own; they are the functions of the
;;;; same names in libkernel [KYTYPS5] (src/libs/libKernel.cpp, the functions registered in both).

(in-package :sys.orbis)

(defhle-aliases "libScePosix"
  ("#2+pVfgiEd7A" "pthread_attr_setsolosched_np")
  ("#4SbrhCozqQU" "sem_reltimedwait_np")
  ("#5jRCs2axtr4" "inet_ntop")
  ("#smIj7eqzZE8" "clock_getres"))
