;;;; vtcm.lisp - HVX's gathers and scatters: vgather, vscatter, vscatter +=, and the scatter release.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A gather reads an element for each offset of a vector, from a region
;;;; (Rt, Mu bytes) of memory, into the packet's vtmp, which a .new store of
;;;; the same packet writes; a scatter writes an element of a vector at each
;;;; offset, or adds it there. The region is meant to be in the VTCM (the
;;;; machine's: src/sys/adsp/dev.lisp); like QEMU nothing here checks it.
;;;; Facts from QEMU [QEMUHEX] target/hexagon/mmvec/macros.h (fGATHER_INIT,
;;;; GATHER_FUNCTION, fSCATTER_INIT, SCATTER_FUNCTION, fVLOG_VTCM_*,
;;;; SCATTER_OP_WRITE_TO_MEM, fSTORERELEASE), mmvec/system_ext_mmvec.c,
;;;; op_helper.c (HELPER(commit_hvx_stores), HELPER(gather_store)),
;;;; genptr.c (gen_vreg_store), translate.c (is_gather_store_insn, the
;;;; barrier of a scatter release) and decode_ext_mmvec.c (a gather as a
;;;; .new producer), read and written again here. The Qualcomm HVX PRM was
;;;; not read: the order and release rules below are QEMU's (marked), the
;;;; hardware's are *unverified*.
;;;;
;;;;   the region   Rt aligned down to the element (fVALIGN), Mu's last byte
;;;;                of an element (fVLASTBYTE); an element whose offset is
;;;;                above Mu is dropped, every byte of it
;;;;   the address  Rt + the offset, not aligned (an element may straddle);
;;;;                a scatter-add aligns the offset down to the element, its
;;;;                offset register unchanged. QEMU writes the aligned offsets
;;;;                back into a single offset vector Vv (its helper gets a
;;;;                pointer to the register and macros.h's fVALIGN assigns),
;;;;                not into a pair Vvv (copied first): a QEMU idiosyncrasy
;;;;   the log      a byte per vector byte (QEMU's vtcm_log): element i's
;;;;                bytes are log bytes i * size ... ; a byte is logged when
;;;;                its element is in the region and (the Q forms) its bit of
;;;;                Qs is set. The physical address of a logged byte is taken
;;;;                when it is logged (a fault then stops the packet before
;;;;                its commit, as QEMU's probe of the scatter does)
;;;;   gathers      read at once (the memory before the packet's commit), into
;;;;                vtmp; the .new store of vtmp in the packet writes the
;;;;                logged bytes only, at its address not aligned (QEMU's
;;;;                gather_store: a QEMU idiosyncrasy for an address that is
;;;;                not aligned, *unverified*)
;;;;   scatters     written at the commit, after the vector stores, the log's
;;;;                bytes in order: a later element wins a byte two write. A
;;;;                scatter-add reads, adds and writes element by element, so
;;;;                two elements at one address both add (QEMU's
;;;;                SCATTER_OP_WRITE_TO_MEM)
;;;;   release      vmem(Rt):scatter_release orders the scatters before the
;;;;                accesses after it (QEMU: a memory barrier, TCG_BAR_STRL);
;;;;                here a scatter is written at its packet's commit, before
;;;;                any later access: nothing more to do. Its address is only
;;;;                checked for alignment by a warning in QEMU (fV_AL_CHECK)
;;;;
;;;; QEMU keeps a scatter's log pending when its packet faults and writes it
;;;; with the next packet's vector stores (a QEMU idiosyncrasy); here a
;;;; faulting packet drops it.

(in-package :isa.hexagon)

;; log byte J <- B, logged when ON (1); PA its physical address
(defmacro vtcm-log (j on b pa)
  `(let ((j ,j))
     (setf (hex-velt +vb-vtcm+ 8 j 31) ,b)
     (setf (aref (hex-vbuf cpu) (+ +qb-vtcm+ (ash j -5)))
           (if (= ,on 1)
               (logior (aref (hex-vbuf cpu) (+ +qb-vtcm+ (ash j -5))) (ash 1 (logand j 31)))
               (logand (aref (hex-vbuf cpu) (+ +qb-vtcm+ (ash j -5))) (logxor #xFFFFFFFF (ash 1 (logand j 31))))))
     (setf (aref (hex-vtcm-pa cpu) j) ,pa)))

;; Q's bit N (a predicate at base QB), or 1 without a predicate (QB -1)
(defmacro vtcm-qbit (qb n)
  `(if (< ,qb 0) 1 (ldb (byte 1 (logand ,n 31)) (aref (hex-vbuf cpu) (+ ,qb (ash ,n -5))))))

;; fGATHER_INIT, fSCATTER_INIT: the log emptied; a scatter's to be written at the commit
(defhexfn vtcm-init ((scatter (unsigned-byte 8)))
  (dotimes (j 4) (setf (aref (hex-vbuf cpu) (+ +qb-vtcm+ j)) 0))
  (when (= scatter 1) (setf (hex-vtcm-on cpu) 1 (hex-vtcm-op cpu) 0))
  0)

;; GATHER_FUNCTION: the element of SIZE bytes at EA into vtmp's bytes from J0 (the log's too), when its
;; OFFSET is at most END, the bytes Q (a predicate's base, or -1) selects
(defhexfn vgather-elt ((ea (unsigned-byte 32)) (offset (unsigned-byte 32)) (end (unsigned-byte 32))
                       (j0 (unsigned-byte 8)) (size (unsigned-byte 8)) (q (signed-byte 32)))
  (dotimes (k size)
    (let* ((j (+ j0 k)) (on (if (and (<= offset end) (= (vtcm-qbit q j) 1)) 1 0)) (b 0))
      (declare (type (unsigned-byte 8) b))
      (when (= on 1)
        (let ((pa (mcall xlate (wrap 32 (+ ea k)) 0)))
          (when (/= (hex-exc cpu) 0) (return-from hex-sem 0))
          (setq b (mem 8 pa))
          (setf (hex-velt +vb-gtmp+ 8 j 31) b)))
      (vtcm-log j on b 0)))
  0)

;; SCATTER_FUNCTION and the scatter-adds' fVLOG_VTCM_*_INCREMENT: IN's bytes from J0 (a vector at base IN)
;; logged for EA, when OFFSET is at most END, the bytes Q (or -1) selects
(defhexfn vscatter-elt ((ea (unsigned-byte 32)) (offset (unsigned-byte 32)) (end (unsigned-byte 32))
                        (j0 (unsigned-byte 8)) (size (unsigned-byte 8)) (q (signed-byte 32)) (in (unsigned-byte 32)))
  (dotimes (k size)
    (let* ((j (+ j0 k)) (on (if (and (<= offset end) (= (vtcm-qbit q j) 1)) 1 0)) (pa 0))
      (declare (type (unsigned-byte 32) pa))
      (when (= on 1)
        (setq pa (mcall xlate (wrap 32 (+ ea k)) 1))
        (when (/= (hex-exc cpu) 0) (return-from hex-sem 0)))
      (vtcm-log j on (hex-velt in 8 j 31) pa)))
  0)

;; the commit of the packet's scatter (op_helper.c HELPER(commit_hvx_stores)): the logged bytes in order,
;; or for a scatter-add each logged element: memory + the element, of the element's size
(defhexfn commit-vtcm ()
  (let ((op (hex-vtcm-op cpu)))
    (if (= op 0)
        (dotimes (j (hex-vbytes))
          (when (logbitp (logand j 31) (aref (hex-vbuf cpu) (+ +qb-vtcm+ (ash j -5))))
            (set-mem 8 (aref (hex-vtcm-pa cpu) j) (hex-velt +vb-vtcm+ 8 j 31))))
        (dotimes (e (floor (hex-vbytes) op))
          (let ((j (* e op)))
            (when (logbitp (logand j 31) (aref (hex-vbuf cpu) (+ +qb-vtcm+ (ash j -5))))
              (let ((dst 0) (inc 0))
                (declare (type (unsigned-byte 32) dst inc))
                (dotimes (k op)
                  (setq dst (logior dst (ash (mem 8 (aref (hex-vtcm-pa cpu) (+ j k))) (* 8 k)))
                        inc (logior inc (ash (hex-velt +vb-vtcm+ 8 (+ j k) 31) (* 8 k)))))
                (setq dst (wrap 32 (+ dst inc)))
                (dotimes (k op)
                  (set-mem 8 (aref (hex-vtcm-pa cpu) (+ j k)) (ldb (byte 8 (* 8 k)) dst))))))))
    (setf (hex-vtcm-on cpu) 0))
  0)

;;; ---- the f-macros -----------------------------------------------------------------------------------

(defcprim fGATHER_INIT (rt mu size) (declare (ignore rt mu size)) (values '(mcall vtcm-init 0) :void))
(defcprim fSCATTER_INIT (rt mu size) (declare (ignore rt mu size)) (values '(mcall vtcm-init 1) :void))
(defcrw fGATHER_FINISH () '(:nop))
(defcrw fSCATTER_FINISH (op) (declare (ignore op)) '(:nop))
;; a scatter-add of elements of SIZE bytes
(defcprim fLOG_SCATTER_OP (size) (values `(setf (hex-vtcm-op cpu) ,(cs-expr size)) :void))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun vtcm-u32 (x) (multiple-value-bind (f ft) (cs-expr x) (ct-conv ft :u32 f)))
  (defun vtcm-gather (ea off idx end size q)
    (values `(mcall vgather-elt ,(vtcm-u32 ea) ,(vtcm-u32 off) ,(vtcm-u32 end)
                    (wrap 8 (* ,size ,(cs-expr idx))) ,size ,(if q (hex-vec-arg q "a gather's Q") -1))
            :void))
  (defun vtcm-scatter (ea off in idx end size q)
    (values `(mcall vscatter-elt ,(vtcm-u32 ea) ,(vtcm-u32 off) ,(vtcm-u32 end)
                    (wrap 8 (* ,size ,(cs-expr idx))) ,size ,(if q (hex-vec-arg q "a scatter's Q") -1)
                    ,(hex-vec-arg in "a scatter's data"))
            :void)))

;; the log index of an element is its IDX (the DV forms' IDX2 and IDX_H name its bank: not modelled)
(defcprim fVLOG_VTCM_GATHER_WORD (ea off idx end) (vtcm-gather ea off idx end 4 nil))
(defcprim fVLOG_VTCM_GATHER_HALFWORD (ea off idx end) (vtcm-gather ea off idx end 2 nil))
(defcprim fVLOG_VTCM_GATHER_HALFWORD_DV (ea off idx i2 ih end) (declare (ignore i2 ih)) (vtcm-gather ea off idx end 2 nil))
(defcprim fVLOG_VTCM_GATHER_WORDQ (ea off idx q end) (vtcm-gather ea off idx end 4 q))
(defcprim fVLOG_VTCM_GATHER_HALFWORDQ (ea off idx q end) (vtcm-gather ea off idx end 2 q))
(defcprim fVLOG_VTCM_GATHER_HALFWORDQ_DV (ea off idx i2 ih q end) (declare (ignore i2 ih)) (vtcm-gather ea off idx end 2 q))
(defcprim fVLOG_VTCM_WORD (ea off in idx end) (vtcm-scatter ea off in idx end 4 nil))
(defcprim fVLOG_VTCM_HALFWORD (ea off in idx end) (vtcm-scatter ea off in idx end 2 nil))
(defcprim fVLOG_VTCM_HALFWORD_DV (ea off in idx i2 ih end) (declare (ignore i2 ih)) (vtcm-scatter ea off in idx end 2 nil))
(defcprim fVLOG_VTCM_WORDQ (ea off in idx q end) (vtcm-scatter ea off in idx end 4 q))
(defcprim fVLOG_VTCM_HALFWORDQ (ea off in idx q end) (vtcm-scatter ea off in idx end 2 q))
(defcprim fVLOG_VTCM_HALFWORDQ_DV (ea off in idx q i2 ih end) (declare (ignore i2 ih)) (vtcm-scatter ea off in idx end 2 q))
(defcprim fVLOG_VTCM_WORD_INCREMENT (ea off in idx align end) (declare (ignore align)) (vtcm-scatter ea off in idx end 4 nil))
(defcprim fVLOG_VTCM_HALFWORD_INCREMENT (ea off in idx align end) (declare (ignore align)) (vtcm-scatter ea off in idx end 2 nil))
(defcprim fVLOG_VTCM_HALFWORD_INCREMENT_DV (ea off in idx i2 ih align end) (declare (ignore i2 ih align))
  (vtcm-scatter ea off in idx end 2 nil))

;; vmem(Rt):scatter_release: the scatters before it are written at their commit already
(defcrw fSTORERELEASE (ea type) (declare (ignore ea type)) '(:nop))
