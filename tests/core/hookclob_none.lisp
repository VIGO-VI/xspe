;;;; hookclob_none.lisp - under the ABI none a hook that names no :clobbers is refused (src/core/hook.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(format t "given: ~S~%" (hook-clobbers "nes-hook" :none '(:ret :u8 :clobbers ("A"))))
(hook-declare "nes-hook" '(:abi :none :ret :u8 :args ()))
