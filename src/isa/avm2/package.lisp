;;;; package.lisp - the ISA.AVM2 package: ActionScript 3 (ABC) bytecode as a guest; its state contract.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :isa.avm2
  (:use :cl :core :lib)
  (:export
    ;; the opcode table (optab.lisp)
    #:avm2-optab #:avm2-op #:avm2-op-opcode #:avm2-op-mnemonic #:avm2-op-ops
    #:avm2-op-by-code #:avm2-op-by-name
    ;; the state and object model (state.lisp)
    #:avm2 #:make-avm2 #:avm2-state-p
    #:avm2-tags #:avm2-vals #:avm2-stags #:avm2-svals
    #:avm2-lp #:avm2-sp #:avm2-sc #:avm2-fl #:avm2-depth
    #:avm2-pc #:avm2-npc #:avm2-cb #:avm2-cend #:avm2-abc #:avm2-mth #:avm2-globals
    #:avm2-array-class
    #:avm2-exc #:avm2-xarg #:avm2-xtag #:avm2-xval #:avm2-halt
    #:+halt-run+ #:+halt-return+ #:+halt-uncaught+
    #:+exc-none+ #:+exc-illegal+ #:+exc-unresolved+ #:+exc-native+ #:+exc-throw+
    #:+exc-type-error+ #:+exc-ref-error+ #:+exc-range-error+ #:+exc-refused+
    #:+t-undef+ #:+t-null+ #:+t-bool+ #:+t-int+ #:+t-uint+ #:+t-num+
    #:+t-str+ #:+t-obj+ #:+t-arr+ #:+t-ns+ #:+t-cls+ #:+t-fn+
    #:+link-slots+ #:+link-dxns+ #:+link-sp+ #:+link-ctor+ #:+link-drop+ #:+link-abc+ #:+link-pc+
    #:+avm2-str-len+ #:+avm2-str-data+ #:+avm2-str-header+
    #:+avm2-obj-cls+ #:+avm2-obj-count+ #:+avm2-obj-cap+ #:+avm2-obj-ents+ #:+avm2-obj-slots+ #:+avm2-obj-header+
    #:+avm2-cls-inst+ #:+avm2-cls-iinit+ #:+avm2-cls-super+ #:+avm2-cls-obj+
    #:avm2-trait-find #:avm2-trait-next #:avm2-enter-frame
    #:*tr-kind* #:*tr-method* #:*tr-slot* #:*tr-disp* #:*tr-name* #:*tr-vindex* #:*tr-vkind*
    #:+avm2-ent-key+ #:+avm2-ent-tag+ #:+avm2-ent-val+ #:+avm2-ent-size+
    #:+avm2-cls-inst+ #:+avm2-cls-cinit+ #:+avm2-cls-iinit+ #:+avm2-cls-super+ #:+avm2-cls-obj+ #:+avm2-cls-cinfo+ #:+avm2-cls-flags+ #:+avm2-cls-if0+ #:+avm2-cls-if1+ #:+avm2-cls-nat+ #:+avm2-cls-header+
    #:avm2-alloc #:avm2-alloc-vals #:avm2-alloc-bytes #:avm2-alloc-str #:avm2-atom-sweep #:avm2-make-str #:avm2-make-str-lit #:avm2-str-eq #:avm2-make-obj #:avm2-obj-get #:avm2-obj-set #:avm2-obj-set-slot
    #:*avm2-res-tag* #:*avm2-res-val*
    #:avm2-to-f64 #:avm2-to-i32 #:avm2-to-u32 #:avm2-to-bool
    ;; names, trait tables, scope chains and conversions (state.lisp, vtab.lisp, conv.lisp)
    #:*avm2-dmem* #:*avm2-dmem-len* #:*avm2-dom* #:*mn-atom* #:*mn-attr* #:*mn-idx* #:*mn-key* #:*mn-ktag* #:*mn-kval* #:*mn-ns* #:*mn-set*
    #:*mn-unit* #:+avm2-cls-chain+ #:+avm2-cls-schain+ #:+avm2-cls-family+ #:+avm2-cls-name+ #:+avm2-cls-next+ #:+avm2-cls-param+
    #:+avm2-cls-proto+ #:+avm2-cls-sup+ #:+avm2-cls-unit+ #:+avm2-cls-vt+ #:+avm2-fn-chain+ #:+avm2-fn-cls+
    #:+avm2-fn-method+ #:+avm2-fn-native+ #:+avm2-fn-rtag+ #:+avm2-fn-rval+ #:+avm2-fn-unit+
    #:+avm2-obj-flags+ #:+avm2-obj-data+ #:+avm2-obj-elems+ #:+avm2-obj-dcap+ #:+of-xml+ #:+of-name+ #:avm2-obj-flag #:avm2-eq #:avm2-eq-needs-prim #:+avm2-obj-length+ #:+avm2-obj-proto+ #:+cf-cinit+ #:+cf-final+ #:+cf-indexed+
    #:+cf-interface+ #:+cf-script+ #:+cf-sealed+ #:+cf-shared+ #:+ent-hidden+ #:+ns-any+ #:+of-fixed+
    #:+ty-any+ #:+ty-bool+ #:+ty-int+ #:+ty-num+ #:+ty-obj+ #:+ty-str+ #:+ty-uint+ #:+ve-atom+ #:+ve-get+
    #:avm2-strict-eq #:avm2-mn-has-ns #:+ve-kind+ #:+ve-ns+ #:+ve-type+ #:+ve-own+ #:+ve-set+ #:+ve-size+ #:+ve-slot+ #:+ve-sown+ #:+vk-accessor+ #:+vk-const+
    #:+vk-method+ #:+vk-slot+ #:+vt-cap+ #:+vt-ents+ #:+vt-n+ #:avm2-atom #:avm2-atom-bytes #:avm2-atom-reset
    #:avm2-bytes-index #:avm2-iter-name #:avm2-iter-value #:avm2-str-num #:+avm2-cls-svt+ #:+ty-void+ #:avm2-qname-atom #:*tr-meta* #:*tr-kind* #:*tr-method* #:*tr-name* #:avm2-trait-next #:avm2-mn-entry #:avm2-ns-id #:avm2-bytes-same #:avm2-abc-atom #:avm2-chain #:avm2-chain-capture #:avm2-chain-get #:avm2-class-family #:avm2-cls
    #:avm2-coerce-val #:avm2-concat-str #:avm2-define-class #:avm2-define-script #:avm2-deliver
    #:avm2-dom-class #:avm2-domain #:avm2-elem-get #:avm2-elem-room #:avm2-elem-set #:avm2-ent-add
    #:avm2-ent-del #:avm2-ent-put #:avm2-global-scope #:avm2-holder #:avm2-ic-reset #:avm2-intf-ns
    #:avm2-unit-intfs #:*avm2-intfs* #:avm2-index-atom
    #:avm2-index-str #:avm2-iter-next #:avm2-is-type #:avm2-make-fn #:avm2-mn-bytes #:avm2-mn-lazy-p #:avm2-mn-static
    #:avm2-mn-type #:avm2-obj-del #:avm2-obj-ent #:avm2-obj-get-bytes #:avm2-obj-indexed #:avm2-obj-slot
    #:avm2-obj-tag #:avm2-prim-str #:avm2-qname-join #:avm2-rec-type #:avm2-sb #:avm2-set-length
    #:avm2-slot-type #:avm2-str-tmp #:avm2-table-of #:avm2-type-default #:avm2-val-class #:avm2-vt-add
    #:avm2-vt-exact #:avm2-vt-find #:avm2-vt-new #:do-vt-named
    ;; step and run loop (exec.lisp)
    #:avm2-insn-length #:avm2-decode #:avm2-execute #:avm2-step #:avm2-run
    ;; assembler (asm.lisp)
    #:avm2-assemble #:avm2-abc-bytes #:avm2-swf-bytes))
