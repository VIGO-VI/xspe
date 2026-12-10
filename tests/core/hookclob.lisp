;;;; hookclob.lisp - a hook's clobber set (src/core/hook.lisp, "Registers"): the ABI's result registers by default.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For each ABI of src/core/abi.lisp with results, the set HOOK-CLOBBERS infers for :void, :u32, :u64 and
;;;; :f64 results; an explicit list and :abi (the caller-saved set). The ABI none's refusal is
;;;; core_hookclob_none (hookclob_none.lisp).

(in-package :core)

(defmacro hookclob-print ()
  `(progn
     ,@(loop for abi in '(:sysv-x86-64 :win64 :aapcs64 :mips-o32 :aapcs32)
             collect `(format t "~(~A~): void ~S, u32 ~S, u64 ~S, f64 ~S~%" ,abi
                              ',(hook-clobbers "t" abi '(:ret :void)) ',(hook-clobbers "t" abi '(:ret :u32))
                              ',(hook-clobbers "t" abi '(:ret :u64)) ',(hook-clobbers "t" abi '(:ret :f64))))
     (format t "mips-o32 explicit: ~S~%" ',(hook-clobbers "t" :mips-o32 '(:ret :void :clobbers ("R2" "R8"))))
     (format t "mips-o32 :abi: ~S~%" ',(hook-clobbers "t" :mips-o32 '(:ret :void :clobbers :abi)))
     (format t "sysv-x86-64 :abi: ~S~%" ',(hook-clobbers "t" :sysv-x86-64 '(:ret :void :clobbers :abi)))))

(hookclob-print)
