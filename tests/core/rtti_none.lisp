;;;; rtti_none.lisp - a hook on a virtual method under an ABI with no C++ object model is refused (src/core/hook.lisp).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :core)
(hook-check-vtable "ps1-method" '(:abi :mips-o32 :ret :void :args () :via :vtable :class "4Base" :slot 1) :mips-o32)
