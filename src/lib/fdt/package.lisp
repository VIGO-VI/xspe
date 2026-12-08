;;;; package.lisp - the LIB.FDT package: the flattened devicetree, as a blob (DTB) and as source text (DTS).
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :lib.fdt
  (:use :cl :core :lib)
  (:export
    ;; errors, the arenas (tree.lisp)
    #:fdt-init #:fdt-reset #:*fdt-err* #:fdt-failed #:fdt-e-format #:fdt-e-syntax #:fdt-e-full #:fdt-e-ref
    #:fdt-e-notfound #:fdt-e-value #:fdt-e-io #:fdt-e-version #:fdt-say-bytes #:fdt-say-error-code
    #:fdt-alloc #:fdt-copy #:fdt-scratch #:fdt-scratch-lit
    ;; the tree (tree.lisp)
    #:+fdt-root+ #:fdt-name-intern #:fdt-name-lit #:fdt-name-ea #:fdt-name-len
    #:fdt-node-add #:fdt-child #:fdt-child-any #:fdt-child-loose #:fdt-node-delete #:fdt-node-live-p
    #:fdt-node-path #:fdt-node-depth #:fdt-path-lookup #:fdt-path-lookup-loose #:fdt-node-first #:fdt-prop-first
    #:node-parent #:node-child #:node-next #:node-prop #:node-name-ea #:node-name-len #:node-flags
    #:prop-next #:prop-name #:prop-val #:prop-len #:prop-flags #:prop-node
    #:fdt-prop-find #:fdt-prop-set #:fdt-prop-delete #:fdt-prop-live-p #:fdt-node-count #:fdt-prop-count
    #:fdt-label-add #:fdt-label-find #:fdt-node-phandle #:fdt-phandle-node #:fdt-phandle-assign
    #:*fdt-phandle-style* #:fdt-rsv-add #:*fdt-rsv-n* #:*fdt-rsv-addr* #:*fdt-rsv-size* #:*fdt-boot-cpu*
    #:*fdt-val* #:fdt-val-open #:fdt-val-u8 #:fdt-val-u16 #:fdt-val-u32 #:fdt-val-u64 #:fdt-val-bytes
    #:fdt-val-close #:fdt-prop-u32 #:fdt-node-cells
    ;; the output arena (out.lisp)
    #:*fdt-out* #:*fdt-out-len* #:out-reset #:out-byte #:out-lit #:out-bytes #:out-hex #:out-udec #:out-dec
    #:out-spaces #:out-indent
    ;; the blob (dtb.lisp)
    #:fdt-dtb-parse #:fdt-dtb-build #:fdt-dtb-check-header #:*fdt-version* #:*fdt-pad* #:*fdt-align*
    #:*fdt-min-size* #:*fdt-rsv-extra* #:*fdt-dtb-version* #:*fdt-dtb-last-comp*
    ;; the printer (dtsout.lisp)
    #:fdt-dts-print #:fdt-guess #:fdt-guess-dump #:fdt-out-value #:*fdt-print-labels*
    ;; the source (dts.lisp)
    #:fdt-dts-parse #:fdt-name-props #:fdt-dts-parse-text #:fdt-dts-push-file #:fdt-dts-push-text #:fdt-dts-include-dir
    #:*fdt-plugin* #:*fdt-symbols* #:*fdt-fixups* #:*fdt-quiet*
    ;; a machine's builder (build.lisp)
    #:fdt-node #:fdt-node-at #:fdt-prop-empty #:fdt-prop-str #:fdt-prop-strs #:fdt-prop-text #:fdt-prop-cells
    #:fdt-prop-u32-set #:fdt-prop-u64-set #:fdt-prop-phandle #:fdt-reg #:fdt-ranges #:fdt-interrupts
    #:fdt-interrupt-parent #:fdt-memreserve #:fdt-blob))
