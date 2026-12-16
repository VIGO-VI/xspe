;;;; gcnwalk.lisp - GCN's walk semantics: the scalar ALU, as the AMD program walk reads it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The ISA's, not a pair's: GW-SALU is what gcn-walk-program (amdwalk.lisp) calls to follow an
;;;; instruction's effect on the SGPRs, and the semantics are src/isa/gcn's. It loads with GCN's
;;;; pairs, so a build whose GPU pair is not the SPIR-V one still has the walk.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun gcn-format-shared-index (name)
    "the GCN format index of the shared family NAME (SMEM is GCN's SMRD), or nil"
    (let* ((n (if (string= (symbol-name name) "SMEM") "SMRD" (symbol-name name)))
           (f (find n isa.gcn::*gcn-formats* :key (lambda (f) (symbol-name (isa.gcn::gcnf-name f))) :test #'string=)))
      (and f (isa.gcn::gcnf-index f)))))

(defmacro define-gcn-afmt ()
  `(defun gcn-afmt (lo)
     "the shared family (GFMT) of the GCN instruction whose first dword is LO, 255 for one the translator has not"
     (declare (type u32 lo))
     (case (isa.gcn::gcn-format-of lo)
       ,@(loop for f in *amd-families* for i from 0
               for g = (gcn-format-shared-index f)
               when g collect `(,g ,i))
       (otherwise 255))))
(define-gcn-afmt)

(defun gcn-literal-of (lo)
  "1 when the instruction whose first dword is LO carries a 32-bit literal after it"
  (declare (type u32 lo))
  (let ((f (gcn-afmt lo)) (s0 (ldb (byte 8 0) lo)) (s1 (ldb (byte 8 8) lo)) (v0 (ldb (byte 9 0) lo)))
    (cond ((or (= f (gfmt vop2)) (= f (gfmt vop1)) (= f (gfmt vopc)))
           (if (or (= v0 255)
                   (and (= f (gfmt vop2)) (or (= (ldb (byte 6 25) lo) 32) (= (ldb (byte 6 25) lo) 33)))) ; v_madmk, v_madak: K
               1 0))
          ((or (= f (gfmt sop2)) (= f (gfmt sopc))) (if (or (= s0 255) (= s1 255)) 1 0))
          ((= f (gfmt sop1)) (if (= s0 255) 1 0))
          ((= f (gfmt smrd)) (if (and (= (ldb (byte 1 8) lo) 0) (= (ldb (byte 8 0) lo) 255)) 1 0))
          (t 0))))

(defun gcn-insn-dwords (lo)
  (declare (type u32 lo))
  (+ (isa.gcn:gcn-insn-size lo) (gcn-literal-of lo)))

(defun gcn-literal (at lo)
  "the literal of the instruction at AT whose first dword is LO, 0 for none"
  (declare (type u32 at lo))
  (if (= (gcn-literal-of lo) 1) (mem-read 32 (+ at (* 4 (isa.gcn:gcn-insn-size lo))) :le) 0))

(defun gcnspv-sem-ops (fmts)
    "(index name width body) of every GCN opcode with semantics in a family of FMTS (lower-case strings)"
    (loop for o in (isa.gcn::gcn-op-list)
          for sem = (isa.gcn:find-gcn-sem (isa.gcn:gcno-name o))
          when (and sem (member (string-downcase (symbol-name (isa.gcn:gcno-format o))) fmts :test #'string=))
            collect (list (isa.gcn:gcno-index o) (isa.gcn:gcno-name o) (isa.gcn:gcns-width sem) (isa.gcn:gcns-body sem))))

(defmacro define-gcn-walk-salu ()
  (let ((branches nil))
    (dolist (o (gcnspv-sem-ops '("sop2" "sop1" "sopk" "sopc")))
      (destructuring-bind (index name width sem-body) o
        (let ((sem (isa.gcn:find-gcn-sem name)))
          (when (isa.gcn:gcn-alu-sem-p sem-body)
            (let* ((wide (= width 64))
                   (hand (and sem (isa.gcn:gcns-hand sem)))
                   (body (gw-bound-shifts sem-body)))
              (if (and wide hand)
                  (push `(,index
                          (let ((nd (logior d (ash dh 32))) (nscc scc)
                                (nexec (logior (aref (gw-sgpr w) 126) (ash (aref (gw-sgpr w) 127) 32))))
                            (declare (type u64 nd nexec) (type u32 nscc))
                            (macrolet ((isa.gcn::gcn-s (i) (if (= i 0) '(logior s0 (ash s0h 32)) '(logior s1 (ash s1h 32))))
                                       (isa.gcn::gcn-scc () 'scc)
                                       (isa.gcn::gcn-exec () '(logior (aref (gw-sgpr w) 126) (ash (aref (gw-sgpr w) 127) 32)))
                                       (isa.gcn::gcn-vcc () '(logand (aref (gw-sgpr w) 106) 1))
                                       (isa.gcn::gcn-simm16 () '(ldb (byte 16 0) lo))
                                       (isa.gcn::gcn-k () 0)
                                       (isa.gcn::gcn-lane (v) v)
                                       (isa.gcn::gcn-d (&optional (v nil vp)) (if vp `(setq nd ,v) '(logior d (ash dh 32))))
                                       (isa.gcn::gcn-set-scc (v) `(setq nscc ,v))
                                       (isa.gcn::gcn-set-vcc (v) `(progn ,v nil))
                                       (isa.gcn::gcn-set-exec (v) `(setq nexec ,v)))
                              ,@body)
                            (setf (aref (gw-sgpr w) 126) (ldb (byte 32 0) nexec)
                                  (aref (gw-sgpr w) 127) (ldb (byte 32 32) nexec))
                            (when (has-d)
                              (gw-set w dst (ldb (byte 32 0) nd))
                              (gw-set w (+ dst 1) (ldb (byte 32 32) nd)))
                            (setf (gw-scc w) nscc)))
                        branches)
                  (flet ((half (h)
                           `(macrolet ((isa.gcn::gcn-s (i) (if (= i 0) ',(if h 's0h 's0) ',(if h 's1h 's1)))
                                       (isa.gcn::gcn-scc () 'scc)
                                       (isa.gcn::gcn-exec () ',(if h '(aref (gw-sgpr w) 127) '(aref (gw-sgpr w) 126)))
                                       (isa.gcn::gcn-vcc () '(logand (aref (gw-sgpr w) 106) 1))
                                       (isa.gcn::gcn-simm16 () '(ldb (byte 16 0) lo))
                                       (isa.gcn::gcn-k () 0)
                                       (isa.gcn::gcn-lane (v) v)
                                       (isa.gcn::gcn-d (&optional (v nil vp)) (if vp `(setq nd ,v) ',(if h 'dh 'd)))
                                       (isa.gcn::gcn-set-scc (v) `(setq nscc ,v))
                                       (isa.gcn::gcn-set-vcc (v) `(progn ,v nil))
                                       (isa.gcn::gcn-set-exec (v) `(setq nexec ,v)))
                              ,@(remove-if (lambda (f) (and h (string= (symbol-name (car f)) "GCN-SET-SCC"))) body))))
                    (push `(,index
                            (let ((nd d) (nscc scc) (nexec (aref (gw-sgpr w) 126)))
                              (declare (type u32 nd nscc nexec))
                              ,(half nil)
                              ,@(when wide
                                  `((let ((lo-d nd) (lo-exec nexec))
                                      (declare (type u32 lo-d lo-exec))
                                      (setq nd dh nexec (aref (gw-sgpr w) 127))
                                      ,(half t)
                                      (when (has-d) (gw-set w (+ dst 1) nd))
                                      (unless (= nexec (aref (gw-sgpr w) 127)) (setf (aref (gw-sgpr w) 127) nexec))
                                      (setq nd lo-d nexec lo-exec))))
                              (when (has-d) (gw-set w dst nd))
                              (setf (aref (gw-sgpr w) 126) nexec (gw-scc w) nscc)))
                          branches))))))))
    `(defun gw-salu (w op lo s0 s1 s0h s1h dst d dh)
       "run the SALU opcode OP (index) with sources S0 S1 (high dwords S0H S1H), destination DST whose
        value is D (DH) -> 1, or 0 when it has no semantics"
       (declare (type gcn-walk w) (type s32 op) (type u32 lo s0 s1 s0h s1h dst d dh)
                (ignorable lo s0 s1 s0h s1h d dh))
       (let ((scc (gw-scc w)))
         (declare (type u32 scc) (ignorable scc))
         (macrolet ((has-d () '(< dst 128)))
           (case op
             ,@(nreverse branches)
             (otherwise (return-from gw-salu 0)))))
       1)))
