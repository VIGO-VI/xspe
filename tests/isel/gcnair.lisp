;;;; gcnair.lisp - every GCN ALU opcode on a Metal device: amdgrv.lisp's nodes through grvair.lisp (isel_gcnair_gpu)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The operands are the rows of tests/isa/gcn/vectors.lisp, read from the buffer, a row an invocation; the values
;;;; compared are that file's, a second reading of the guides, not the kit's. A kernel holds up to 32 opcodes, a vec4
;;;; each: D's dwords, VCC (a scalar opcode's: EXEC's low dword) and SCC (a vector one's: EXEC). SIMM16 and a literal
;;;; are part of the program, so an opcode that has one is a job for each of its first +GA-CONSTS+.
;;;; Every word is compared bit for bit, but for those in .skip: a value the guide does not give, and one an f32
;;;; subnormal reached, which Metal flushes (grvref.lisp's marks). The opcodes on AIR's bounded functions are
;;;; kernels of their own, compared within a tolerance.

(in-package :isel)

(defconstant +gca-consts+ 4)
(defvar *gca-cases* nil "airgpurun.m's lines of cases, the last first")
(defvar *gca-bounded* (list (grv-kind "fex2") (grv-kind "flg2") (grv-kind "fsin") (grv-kind "fcos") (grv-kind "fpow"))
  "the kinds GA-BOUNDED makes")
(defvar *gca-ops* 0) (defvar *gca-rows* 0)

(defun gca-jobs ()
  "(opcode row-numbers rows simm k wants) of each opcode, or one for each of the first constants it is given"
  (loop for (name sig . wants) in isa.gcn::*gcn-wants*
        for o = (find name (isa.gcn::gcn-op-list) :key #'isa.gcn:gcno-name)
        for simm-p = (string-equal (symbol-name (isa.gcn:gcno-format o)) "sopk")
        append (let ((groups nil))
                 (loop for r in (rest (assoc sig isa.gcn::*gcn-rows*)) for n from 0
                       for row = (loop for i below 9 collect (or (nth i r) 0))
                       for key = (list (if simm-p (ldb (byte 16 0) (nth 1 row)) 0) (ldb (byte 32 0) (nth 7 row)))
                       for g = (or (assoc key groups :test #'equal) (first (push (list key) groups)))
                       do (push (cons n row) (rest g)))
                 (loop for (key . rows) in (reverse groups) repeat +gca-consts+
                       collect (list o sig (reverse rows) (first key) (second key) wants)))))

(defun gca-load (w at) (grv "load" *ag-st* (grv "shl" (grv "add" (grv "shl" w (ag-c 8)) (ag-c at)) (ag-c 2)) :imm 0))
(defun gca-store (w at v)
  (setq *ag-st* (grv "store" *ag-st* (grv "shl" (grv "add" (grv "shl" w (ag-c 8)) (ag-c at)) (ag-c 2)) v :imm 0)))

(defun gca-job-nodes (job w at)
  "JOB's nodes, its operands at dword AT of invocation W -> 0 when it is refused"
  (destructuring-bind (o sig rows simm k wants) job
    (declare (ignore sig rows wants))
    (setq *ag-scc* (ag-b-of-u (gca-load w (+ at 8))))
    (gt-lane o '(0 2 4 6 9 10) simm k
             (lambda (file n v)
               (setf (aref file n) (if (eql v 1) (ag-c 1) (if (and (eql v 0) (= n 20)) (ag-c 0) (gca-load w (+ at v))))
                     (aref file (+ n 1)) (if (< v 8) (if (or (eql v 1) (= n 20)) (ag-c 0) (gca-load w (+ at v 1)))
                                             (if (= v 10) (gca-load w (+ at 11)) (ag-c 0))))))))

(defun gca-results (o)
  "the nodes of O's vec4, and what each is: a list of (node what)"
  (multiple-value-bind (file n wide) (gt-result o)
    (list (list (aref file n) :d0)
          (list (if wide (aref file (+ n 1)) (ag-c 0)) (if wide :d1 nil))
          (if (gt-scalar-p o) (list (aref *ag-sgpr* 126) :exec) (list (aref *ag-sgpr* (gt-carry o)) :vcc))
          (if (gt-scalar-p o) (list (ag-u-of-b *ag-scc*) :scc) (list (aref *ag-sgpr* 126) :exec)))))

(defun gca-expect (job n what)
  "row N's value of WHAT, nil: the guide gives none"
  (destructuring-bind (o sig rows simm k (&key d scc vcc exec)) job
    (declare (ignore sig simm k))
    (let* ((row (cdr (assoc n rows)))
           (v (case what
                ((:d0 :d1) (gt-want d n)) (:scc (gt-want scc n)) (:vcc (gt-want vcc n)) (:exec (gt-want exec n)))))
      (cond ((or (null v) (gt-inexact-p (gt-name o) row (list (gt-want d n)))) nil)
            ((eq what :d1) (ldb (byte 32 32) v))
            (t (ldb (byte 32 0) v))))))

(defun gca-case (name jobs bounded)
  "the kernel NAME of JOBS, ((job . its operands' dword) ...), and its case"
  (dotimes (i +gst-words+) (setf (aref *gst-mem* i) 0))
  (dotimes (i 8192) (setf (aref *gst-subw* i) 0))
  (loop for (job . at) in jobs for rows = (third job)
        do (dotimes (w +gst-n+)
             (destructuring-bind (s0 s1 s2 d scc vcc exec k lane) (rest (nth (mod w (length rows)) rows))
               (declare (ignore k lane))
               (loop for v in (list s0 (ash s0 -32) s1 (ash s1 -32) s2 (ash s2 -32) d (ash d -32) scc vcc exec (ash exec -32))
                     for i from 0 do (setf (aref *gst-mem* (+ (* 256 w) at i)) (ldb (byte 32 0) v))))))
  (dotimes (i +gst-words+) (setf (aref *gst-in* i) (aref *gst-mem* i)))
  (flet ((graph ()
           (grv-reset)
           (setq *ag-st* (grv "state0" :imm 0))
           (let ((w (gst-w)))
             (loop for (job . at) in jobs for slot from 0
                   do (gca-job-nodes job w at)
                      (loop for (x what) in (gca-results (first job)) for c from 0
                            when what do (gca-store w (+ 128 (* 4 slot) c) x))))
           (grv-root *ag-st*)))
    ;; the graph as the back end makes it, run by grvrun.lisp: what a subnormal reached, and the interpreter's own words
    (graph) (grv-expand-graph *grvair-expanded* +grvair-expand-slot+)
    (let ((why (gst-run 1))) (when (/= why 0) (error "~A: grvrun refused it, why ~D" name why)))
    (let ((apart 0) (given 0))
      (dotimes (i +gst-words+) (setf (aref *gst-want* i) (aref *gst-in* i)))
      (loop for (job) in jobs for slot from 0 for rows = (third job)
            do (incf *gca-rows* (length rows))
               (dotimes (w +gst-n+)
                 (loop for (nil what) in (gca-results (first job)) for c from 0
                       for at = (+ (* 256 w) 128 (* 4 slot) c)
                       for v = (and what (gca-expect job (first (nth (mod w (length rows)) rows)) what))
                       do (cond (v (setf (aref *gst-want* at) v) (incf given)
                                   (unless (or bounded (= v (aref *gst-mem* at))) (incf apart)))
                                (t (setf (aref *gst-subw* (+ (* 64 w) 32 slot))
                                         (logior (aref *gst-subw* (+ (* 64 w) 32 slot)) (ash 1 c))))))))
      (graph)
      (let ((n (grvair-compile)))
        (when (= n 0) (error "~A: refused, why ~D" name *grvair-why*))
        (format t "~A: ~D jobs, ~D bytes, approximate nodes ~D, ~D words given, ~D apart in grvrun~%" name (length jobs) n
                *ga-approx* given apart)
        (gpu-air-write-module name *ga-sh*)
        (flet ((out (ext words end) (file-out-words (format nil "~A.~A" name ext) words end)))
          (out "in" *gst-in* +gst-words+) (out "want" *gst-want* +gst-words+) (out "skip" *gst-subw* (* +gst-n+ 64)))
        (push (format nil "~A ~D ~X ~A~%" name +gst-n+ (- (ash 1 (length jobs)) 1) (if bounded "1e-5 1e-5" "-1 0"))
              *gca-cases*)))))

(defun gca-kind (job)
  "how JOB is lowered: :refused, :bounded or :exact"
  (grv-reset)
  (setq *ag-st* (grv "state0" :imm 0))
  (cond ((= (gca-job-nodes job (gst-w) 0) 0) :refused)
        ((loop for x below *grv-n* thereis (member (aref *grv-kind* x) *gca-bounded*)) :bounded)
        (t :exact)))

(let ((exact nil) (bounded nil) (refused nil))
  (dolist (job (gca-jobs))
    (ecase (gca-kind job)
      (:refused (pushnew (gt-name (first job)) refused :test #'string=))
      (:bounded (push job bounded))
      (:exact (push job exact))))
  (setq *gca-ops* (length (remove-duplicates (mapcar #'first (append exact bounded)))))
  (loop for (what jobs) in (list (list "op" (reverse exact)) (list "near" (reverse bounded)))
        do (let ((n 0) (sigs nil) (now nil))
             (flet ((flush ()
                      (when now (gca-case (format nil "~A~D" what n) (reverse now) (string= what "near")))
                      (incf n) (setq now nil sigs nil)))
               (dolist (job jobs)
                 ;; the operands of a row set are 12 dwords of the 128 an invocation reads
                 (let ((key (list (second job) (fourth job) (fifth job))))
                   (when (or (= (length now) 32) (and (= (length sigs) 10) (not (assoc key sigs :test #'equal)))) (flush))
                   (unless (assoc key sigs :test #'equal) (push (cons key (* 12 (length sigs))) sigs))
                   (push (cons job (cdr (assoc key sigs :test #'equal))) now)))
               (flush))))
  (format t "~D opcodes, ~D rows; ~D refused by name (isel_gcngrv lists them)~%" *gca-ops* *gca-rows* (length refused)))
(file-out-text "cases" (format nil "~{~A~}" (reverse *gca-cases*)))
