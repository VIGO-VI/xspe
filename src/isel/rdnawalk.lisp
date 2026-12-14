;;;; rdnawalk.lisp - RDNA's walk semantics: the scalar ALU, as the AMD program walk reads it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The ISA's, not a pair's: GW-SALU-RDNA is what gcn-walk-program (amdwalk.lisp) calls to follow an
;;;; instruction's effect on the SGPRs, and the semantics are src/isa/rdna's. It loads with RDNA's
;;;; pairs, so a build whose GPU pair is not the SPIR-V one still has the walk.

(in-package :isel)
  (defun rdnaspv-sem-ops (fmts)
    "(index name width body) of every RDNA opcode with semantics in a family of FMTS (lower-case strings)"
    (loop for e in (isa.rdna::rdna-encodings) for i from 0
          for sem = (isa.rdna:find-rdna-sem (first e))
          when (and sem (member (string-downcase (string (second e))) fmts :test #'string=))
            collect (list i (first e) (isa.rdna::rdnas-width sem) (isa.rdna::rdnas-body sem))))

(defmacro define-rdna-walk-salu ()
  (let ((branches nil))
    (dolist (o (rdnaspv-sem-ops '("sop2" "sop1" "sopk" "sopc")))
      (destructuring-bind (index name width sem-body) o
        (declare (ignore name))
        (when (isa.rdna::rdna-alu-sem-p sem-body)
          (let ((wide (= width 64)) (body (gw-bound-shifts sem-body)))
            (push `(,index
                    (let ((nd ,(if wide '(logior d (ash dh 32)) 'd)) (nscc scc) (nexec ex))
                      (declare (type u64 nd nexec) (type u32 nscc))
                      (macrolet ((isa.rdna::rdna-s (i) (if (= i 0) ',(if wide '(logior s0 (ash s0h 32)) 's0)
                                                           ',(if wide '(logior s1 (ash s1h 32)) 's1)))
                                 (isa.rdna::rdna-scc () 'scc)
                                 (isa.rdna::rdna-exec () 'ex)
                                 (isa.rdna::rdna-vcc () '(logand (aref (gw-sgpr w) 106) 1))
                                 (isa.rdna::rdna-simm16 () '(ldb (byte 16 0) lo))
                                 (isa.rdna::rdna-k () 0)
                                 (isa.rdna::rdna-lane (v) v)
                                 (isa.rdna::rdna-d (&optional (v nil vp)) (if vp `(setq nd ,v) ',(if wide '(logior d (ash dh 32)) 'd)))
                                 (isa.rdna::rdna-set-scc (v) `(setq nscc ,v))
                                 (isa.rdna::rdna-set-vcc (v) `(progn ,v nil))
                                 (isa.rdna::rdna-set-exec (v) `(setq nexec ,v)))
                        ,@body)
                      (unless (= nexec ex)
                        (setf (aref (gw-sgpr w) 126) (ldb (byte 32 0) nexec) (aref (gw-sgpr w) 127) (ldb (byte 32 32) nexec)))
                      (when (has-d)
                        (gw-set w dst (ldb (byte 32 0) nd))
                        ,@(when wide '((gw-set w (+ dst 1) (ldb (byte 32 32) nd)))))
                      (setf (gw-scc w) nscc)))
                  branches)))))
    `(defun gw-salu-rdna (w op lo s0 s1 s0h s1h dst d dh)
       "run RDNA's scalar opcode OP (index) as GW-SALU does GCN's, 64-bit operands whole -> 1, or 0 when it
        has no semantics"
       (declare (type gcn-walk w) (type s32 op) (type u32 lo s0 s1 s0h s1h dst d dh)
                (ignorable lo s0 s1 s0h s1h d dh))
       (let ((scc (gw-scc w)) (ex (logior (aref (gw-sgpr w) 126) (ash (aref (gw-sgpr w) 127) 32))))
         (declare (type u32 scc) (type u64 ex) (ignorable scc ex))
         (macrolet ((has-d () '(< dst 128)))
           (case op
             ,@(nreverse branches)
             (otherwise (return-from gw-salu-rdna 0)))))
       1)))

;; the SDWA source fields, which no pair owns: the reading both back ends do
(defun rdna-sdwa-p (f lo)
  "1 when the instruction (family F, first dword LO) is VOP1/VOP2/VOPC with SDWA's word"
  (declare (type u32 f lo))
  (if (and (or (= f (gfmt vop1)) (= f (gfmt vop2)) (= f (gfmt vopc))) (= (ldb (byte 9 0) lo) isa.rdna:+src-sdwa+)) 1 0))

(defun rdna-dpp-p (f lo)
  "1 when the instruction is VOP1/VOP2/VOPC with a DPP word (not translated)"
  (declare (type u32 f lo))
  (let ((s (ldb (byte 9 0) lo)))
    (if (and (or (= f (gfmt vop1)) (= f (gfmt vop2)) (= f (gfmt vopc)))
             (or (= s isa.rdna:+src-dpp16+) (= s isa.rdna:+src-dpp8+) (= s isa.rdna:+src-dpp8fi+)))
        1 0)))

(defun rdna-sdwa-src (f lo sd i)
  "source I's operand number (9 bits, 256 + a VGPR) of the instruction whose SDWA word is SD, #xFFFF when
   it has none"
  (declare (type u32 f lo sd i))
  (cond ((= (rdna-sdwa-p f lo) 0) #xFFFF)
        ((= i 0) (if (logbitp 23 sd) (ldb (byte 8 0) sd) (+ 256 (ldb (byte 8 0) sd))))
        ((= i 1) (if (logbitp 31 sd) (ldb (byte 8 9) lo) (+ 256 (ldb (byte 8 9) lo))))
        (t #xFFFF)))
