;;;; errata.lisp - GCN semantics the generated file reads wrongly, corrected after it loads.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gen/sem.lisp is generated from the guide's descriptions by tools/gcngen/sem.c. A
;;;; description that misleads the generator is corrected here, after the generated body
;;;; registered, so the corrected body is the one every reader sees. The generator's own
;;;; errata (k_sem_errata) is the long-term home; this file keeps a correction usable in a
;;;; tree whose guide text is not present.

(in-package :isa.gcn)

;; The guide prints "D.u = SCC = (D.u <= SIMM16)." for S_CMPK_LE_U32 [AMDCI] 5.2 SOPK opcode
;; 14. The instruction reads D and writes only SCC, as every other S_CMPK form does. The
;; generated file read the leading D.u as a D write of SCC (G-15).
(defgcnsem-hand s_cmpk_le_u32 32 "G-15: the guide's 'D.u = SCC = ...' is a compare, not a D write"
  (gcn-set-scc (b2i (<= (gcn-d) (gcn-simm16)))))
