;;;; libultra.lisp - libultra's functions found in a game's code by their words (:via :match).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An N64 game links libultra (and IDO's libc routines) statically and
;;;; ships no symbols: an HLE of one of its functions finds it by its code.
;;;; Each DEFULTRA declares the function in the shared grammar of hooks
;;;; (src/core/hook.lisp; the O32 ABI, :abi :o32) with :via :match and its
;;;; :pattern in the MIPS assembler's syntax (MIPS-SIGPAT, src/isa/mips/asm.lisp:
;;;; `_` any operand, `%name` a captured one, `*` any word); one pattern per
;;;; instruction schedule seen. The N64 supports :via :match only, and takes
;;;; a site over by :thunk or :inline (default :any).
;;;;
;;;; *LIBULTRA-SIGS* holds (NAME PATTERN-WORDS) of every declaration, oldest
;;;; first, for DEFINE-LIBULTRA-MATCHER (one tree, src/core/sigmatch.lisp).
;;;;
;;;; The words: bzero and bcopy as the games of [OPTN64]'s corpus have them
;;;; ([OPTN64-SIGS]: core/hle/oshle.s, hle_sigs: Paper Mario / Mario Party 3's schedule and
;;;; Ocarina of Time / Smash's), here written as the instructions they
;;;; decode to; osGetCount, __osGetSR and osGetIntMask's opening from
;;;; [ULTRALIB]'s sources (src/os/getcount.s, getsr.s: a leaf of one MFC0
;;;; and its return).

(defpackage :sys.n64.libultra
  (:use :cl :core :isa.mips)
  (:export #:defultra #:*libultra-sigs* #:define-libultra-matcher))

(in-package :sys.n64.libultra)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *libultra-sigs* nil "(NAME WORDS) of each DEFULTRA, newest first")
  (defparameter *n64-vias* '(:match))
  (defparameter *n64-installs* '(:thunk :inline)))

(defmacro defultra (name &rest plist)
  "declare the libultra function NAME (a string; a second schedule gives the name again) found by its
   :pattern (MIPS-SIGPAT's syntax, the VR4300's encodings)"
  (hook-check-proto name plist)
  (let ((words (mips-sigpat :vr4300 (getf plist :pattern))))
    (hook-check-via name plist *n64-vias* :match)
    (hook-check-install name plist *n64-installs* :any)
    `(eval-when (:compile-toplevel :load-toplevel :execute)
       (hook-declare ,name '(:abi :o32 :ret ,(getf plist :ret) :args ,(getf plist :args)
                             :effects ,(or (getf plist :effects) :any)
                             :via ,(hook-check-via name plist *n64-vias* :match)
                             :install ,(hook-check-install name plist *n64-installs* :any)))
       (push (list ,name ',words) *libultra-sigs*)
       ,name)))

(defmacro define-libultra-matcher (name read)
  "the matcher NAME (DEFSIGMATCH) over every DEFULTRA pattern so far, in declaration order"
  `(defsigmatch ,name ,read 4 64 ,@(mapcar #'second (reverse *libultra-sigs*))))

;; registers: 0 zero, 1 at, 2 v0, 3 v1, 4-7 a0-a3; a branch offset in bytes from the delay slot

(defultra "bzero" :ret :void :args ((dst :addr) (n :u32))
  :pattern ((subu 3 0 4) (slti 1 5 12) (bne 1 0 116) (sll 0 0 0) (andi 3 3 3)
            (beq 3 0 12) (subu 5 5 3) (swl 0 0 4) (addu 4 4 3)))

(defultra "bzero" :ret :void :args ((dst :addr) (n :u32))
  :pattern ((slti 1 5 12) (bne 1 0 116) (subu 3 0 4) (andi 3 3 3) (beq 3 0 12)
            (subu 5 5 3) (swl 0 0 4) (addu 4 4 3)))

(defultra "bcopy" :ret :void :args ((src :addr) (dst :addr) (n :u32)) :install :thunk
  :pattern ((beq 6 0 108) (addu 7 5 0) (beq 4 5 100) (sll 0 0 0) (slt 1 5 4) (bne 1 0 28)
            (sll 0 0 0) (add 2 4 6) (slt 1 5 2) (beq 1 0 12) (sll 0 0 0) (beq 0 0 368)))

(defultra "bcopy" :ret :void :args ((src :addr) (dst :addr) (n :u32)) :install :thunk
  :pattern ((beq 6 0 104) (or 7 5 0) (beq 4 5 96) (slt 1 5 4) (bnel 1 0 32) (slti 1 6 16)
            (add 2 4 6) (slt 1 5 2) (beql 1 0 16) (slti 1 6 16) (beq 0 0 364)))

;; mfc0 v0, Count (9) / Status (12); jr ra; its delay slot (any word: the assembler's choice)
(defultra "osGetCount" :ret :u32 :args () :install :inline :effects :any
  :pattern ((mfc0 2 9) (jr 31) *))

(defultra "__osGetSR" :ret :u32 :args () :install :inline
  :pattern ((mfc0 2 12) (jr 31) *))
