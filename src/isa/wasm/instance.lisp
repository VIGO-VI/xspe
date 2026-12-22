;;;; instance.lisp - an instance's state saved and restored [WASM3].
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A call from one instance into another runs the callee in the callee's
;;;; state: its own function and type space, globals, table, memory scalars and
;;;; call stack. SPEC-INSTANCE-SWAP reads that state out as one list and writes
;;;; it back, so the runner can save the caller, load the callee and restore the
;;;; caller when the callee returns. The operand stack (STACK), SP, LOCALS and
;;;; LP are shared across the call: arguments go in and results come out there,
;;;; and the callee's frame is built above the caller's locals.
;;;;
;;;; One table (*SPEC-INSTANCE-SLOTS*) generates both directions, so a slot
;;;; cannot be saved and not restored: a scalar is its accessor, an array is
;;;; (accessor length).

(in-package :isa.wasm)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun spec-vec (a n)
    "the N elements of array A as a list"
    (let ((r nil))
      (dotimes (i n (nreverse r)) (push (aref a i) r))))

  (defun spec-put-vec (a v)
    "array A's elements from the list V"
    (let ((i 0))
      (dolist (x v)
        (setf (aref a i) x)
        (setq i (+ i 1)))))

  (defparameter *spec-instance-slots*
    '(wasm-pc wasm-npc wasm-exc wasm-imm wasm-index wasm-lane wasm-pages wasm-limit
      wasm-mcount wasm-mem-base wasm-epoch wasm-data-base wasm-data-size wasm-elem-size
      wasm-size wasm-target wasm-taken wasm-tcount wasm-fcount wasm-fimp wasm-gcount
      wasm-ecount wasm-rpos wasm-ccount wasm-vsp wasm-vcp wasm-verr wasm-free
      (wasm-globals 256) (wasm-heap 8192) (wasm-fields 256) (wasm-packed 256)
      (wasm-elems 1024) (wasm-table 1024) (wasm-tv 4096) (wasm-tparam 256)
      (wasm-tresult 256) (wasm-tbase 256) (wasm-ftype 1024) (wasm-fcode 1024)
      (wasm-fend 1024) (wasm-flocal 1024) (wasm-impinst 256) (wasm-impfn 256) (wasm-flbase 1024) (wasm-flocals 4096)
      (wasm-gtype 256) (wasm-gmut 256) (wasm-ekind 256) (wasm-eidx 256)
      (wasm-ename 256) (wasm-enlen 256) (wasm-cret 256) (wasm-clp 256)
      (wasm-cbase 256) (wasm-cres 256) (wasm-cdepth 256) (wasm-cend 256)
      (wasm-vstack 1024) (wasm-vkind 256) (wasm-vheight 256) (wasm-vbt 256)
      (wasm-vunreach 256))
    "the instance-specific state: a slot's accessor, or (accessor length)")

  (defmacro spec-instance-swap (cpu &optional s)
    "CPU's instance-specific state as one list from every slot, or that state
     set from the list S"
    (if s
        `(progn
           ,@(loop for a in *spec-instance-slots* for k from 0
                   collect (if (consp a)
                               `(spec-put-vec (,(first a) ,cpu) (nth ,k ,s))
                               `(setf (,a ,cpu) (nth ,k ,s))))
           nil)
        `(list ,@(loop for a in *spec-instance-slots*
                       collect (if (consp a)
                                   `(spec-vec (,(first a) ,cpu) ,(second a))
                                   `(,a ,cpu)))))))
