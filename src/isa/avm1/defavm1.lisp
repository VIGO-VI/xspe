;;;; defavm1.lisp - DEFAVM1 macro and stack access helpers for ISA.AVM1.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm1)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *avm1-defined* nil "mnemonics that have a DEFAVM1 definition"))

(defmacro push-tv (tag val)
  (let ((sp (gensym "SP")) (tg (gensym "TG")) (vl (gensym "VL")))
    `(let ((,sp (reg sp)) (,tg ,tag) (,vl ,val))
       (set-reg tag ,sp ,tg)
       (set-reg val ,sp ,vl)
       (set-reg sp (wrap 16 (+ ,sp 1))))))

(defmacro stack-tag (off)
  `(reg tag (wrap 16 (+ (reg sp) ,off))))

(defmacro stack-val (off)
  `(reg val (wrap 16 (+ (reg sp) ,off))))

(defmacro move-sp (delta)
  (if (eql delta 0) nil `(set-reg sp (wrap 16 (+ (reg sp) ,delta)))))

(defmacro payload-len () `(mem 16 (+ (insn-pc) 1)))
(defmacro payload-ea () `(+ (insn-pc) 3))

(defmacro defavm1 (mnemonic &body body)
  (let* ((row (avm1-op mnemonic))
         (code (avm1-op-opcode row))
         (enc (format nil "~8,'0B" code)))
    `(progn
       (eval-when (:compile-toplevel :load-toplevel :execute)
         (pushnew ',(avm1-op-mnemonic row) *avm1-defined*))
       (definsn avm1 ,(avm1-op-mnemonic row) ,enc
         (:asm ,(string-downcase (symbol-name (avm1-op-mnemonic row))))
         ,@body))))
