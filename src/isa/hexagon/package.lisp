;;;; package.lisp - the ISA.HEXAGON package: Qualcomm's Hexagon DSP (QDSP6) on one description; its state contract.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :isa.hexagon
  (:use :cl :core)
  (:export
    ;; CPU models (model.lisp, model/*.lisp): one per architecture version
    #:hexagon-models #:hexagon-model-isa #:hexagon-model-sub-isa #:with-hexagon-model
    #:v5 #:v55 #:v60 #:v62 #:v65 #:v66 #:v67 #:v68 #:v69 #:v71 #:v73 #:v75 #:v79 #:v81 #:v83 #:v85
    ;; the state (state.lisp)
    #:hexagon #:make-hexagon #:hexagon-p #:copy-hexagon
    #:hex-r #:hex-p #:hex-c #:hex-g #:hex-s #:hex-pc #:hex-npc #:hex-exc #:hex-faddr #:hex-stop
    #:hex-refused #:hex-refused-insn #:hex-trapno #:hex-packets
    ;; system mode (sys.lisp): a machine's view of a thread
    #:hex-sysmode #:hex-semi #:hex-tlb #:hex-tlbn #:hex-startmask #:hex-resumemask #:hex-nmimask
    #:hex-share-globals #:*hex-irq-lines* #:hex-dev-sreg-read #:hex-dev-sreg-write #:hex-dev-ciad #:hex-int-lowest-p
    #:+exc-trap0+
    ;; the encodings and semantics (defhex.lisp, gen/)
    #:defhexinsn #:hex-insn-info #:hex-insns
    ;; the guest role (packet.lisp, exec.lisp, asm.lisp), per model: v73-step, v73-run ...
    #:hex-start #:hex-encode #:hex-packet #:hex-assemble #:hex-insn-name))
