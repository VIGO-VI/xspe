;;;; package.lisp - the SYS.X64 package: an x86-64 guest run by the interpreter, as machines share it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A machine whose CPU is x86-64 and whose system is HLE (the Xbox Series
;;;; X|S, src/sys/xsx) runs its guest with this area: one x86 state, the
;;;; run loop, the HLE thunks' range, calls into guest code in the
;;;; machine's calling convention. The machine's build-time parameters
;;;; (XSPE_X64_PARAMS, its params.lisp) come right after this file: the
;;;; thunks' range and the guest's ABI. The Orbis family (src/sys/orbis)
;;;; has the same pieces of its own still (src/sys/x64/README.md: the
;;;; plan to move it here).

(defpackage :sys.x64
  (:use :cl :core :lib :isa.x86)
  (:export
    ;; the machine's parameters (params.lisp)
    #:+thunk-base+ #:+thunk-size+ #:*x64-abi*
    ;; the CPU (cpu.lisp)
    #:*cpu* #:*cpu-insns* #:*cpu-stopped* #:*exit-code* #:*cpu-nested* #:*cpu-rip-set* #:gpr #:xmm
    #:cpu-push #:cpu-pop #:cpu-run #:cpu-clear #:guest-call #:say-trail #:say-stop #:thunk-call
    #:+cpu-go+ #:+cpu-returned+ #:+cpu-stop+ #:+return-thunk+ #:x64-arg-reg #:x64-reg-of-place #:+x64-home+))
