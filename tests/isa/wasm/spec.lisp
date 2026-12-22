;;;; spec.lisp - the W3C spec vectors (specgen.py's output) against the interpreter.
;;;; The vectors are [WASM3TESTS] (docs/refs.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Load it after one generated *-data.lisp. A module is a host byte vector
;;;; (the loader's convention); an invocation enters its function through the
;;;; call stack (WASM-ENTER) and runs it; a trap is any non-zero exit. Commands
;;;; the interpreter cannot honour are counted, not run.

(in-package :isa.wasm)

(defvar *spec-cpu* (make-wasm))
(defvar *spec-module* 0 "the current module's index")
(defvar *spec-skip* nil "a refused module skips its commands")
(defvar *spec-instance* 0 "the instances loaded so far")
(defvar *spec-current* 0 "the loaded instance's id")
(defvar *spec-loaded* nil "is an instance loaded?")
(defvar *spec-states* nil "((instance bytes . snapshot) ...) of the instances not in the state")
(defvar *spec-registry* nil "((module field kind window pages limit) ...)")
(defvar *spec-pass* 0)
(defvar *spec-fail* 0)
(defvar *spec-skip-count* 0)

(defun spec-push (cpu v ty)
  "push V of type TY in its canonical form"
  (let ((x (cond ((eq ty :i32) (wrap 32 v)) ((eq ty :i64) (wrap 64 v)) (t v))))
    (with-isa (wasm)
      (set-reg slot (wrap 32 (reg sp)) (wrap 128 x))
      (set-reg sp (wrap 32 (+ (reg sp) 1))))))

(defun spec-width (ty)
  (cond ((eq ty :i32) #xFFFFFFFF) ((eq ty :v128) (ones 128)) (t (ones 64))))

(defun spec-nan-p (ty x canonical)
  "X is a NaN of TY (CANONICAL: the canonical one)"
  (if (eq ty :f32)
      (let ((m (logand x #x7FFFFF)))
        (and (= (logand x #x7F800000) #x7F800000) (/= m 0)
             (if canonical (= m #x400000) t)))
      (let ((m (logand x #xFFFFFFFFFFFFF)))
        (and (= (logand x #x7FF0000000000000) #x7FF0000000000000) (/= m 0)
             (if canonical (= m #x8000000000000) t)))))

(defun spec-check (cpu exp)
  "1 when the stack holds the expected values EXP"
  (let ((ok 1) (k 0))
    (dolist (e exp)
      (if (member (second e) '(:canonical :arithmetic))
          (unless (spec-nan-p (first e) (aref (wasm-stack cpu) k) (eq (second e) :canonical))
            (setq ok 0))
          (unless (= (logand (aref (wasm-stack cpu) k) (spec-width (first e)))
                     (logand (second e) (spec-width (first e))))
            (setq ok 0)
            (format t "  got ~16,'0X want ~16,'0X~%" (aref (wasm-stack cpu) k) (second e))))
      (setq k (+ k 1)))
    ok))

(defun spec-invoke (cpu f args bytes)
  "enter function F with ARGS and run it to its return"
  (setf (wasm-exc cpu) 0 (wasm-sp cpu) 0 (wasm-ccount cpu) 0 (wasm-lp cpu) 0)
  (dolist (a args) (spec-push cpu (second a) (first a)))
  (setf (wasm-npc cpu) (length bytes))
  (if (< f (wasm-fimp cpu))
      ;; the invoked function is an import: run it in its own instance
      (let* ((ti (aref (wasm-impinst cpu) (wrap 8 f)))
             (fn (aref (wasm-impfn cpu) (wrap 8 f)))
             (st (and (/= ti #xFFFFFFFF) (assoc ti *spec-states*)))
             (caller (spec-instance-swap cpu)))
        (if (null st)
            (setf (wasm-exc cpu) 12)
            (progn
              (spec-instance-swap cpu (cddr st))
              (wasm-enter cpu fn 0)
              (multiple-value-bind (r st2) (wasm-run cpu (second st) 100000000 *spec-states*)
                (declare (ignore r))
                (setq *spec-states* (acons ti (cons (second st) (spec-instance-swap cpu))
                                          (remove ti st2 :key (lambda (x) (first x))))))
              (spec-instance-swap cpu caller))))
      (progn
        (wasm-enter cpu f 0)
        ;; the instances a cross-instance call leaves keep their state
        (multiple-value-bind (r st) (wasm-run cpu bytes 100000000 *spec-states*)
          (declare (ignore r))
          (setq *spec-states* st)))))

(defun spec-install-spectest ()
  (let ((bytes (coerce '(0 97 115 109 1 0 0 0 1 5 1 96 1 127 0 3 2 1 0
                         7 13 1 9 112 114 105 110 116 95 105 51 50 0 0 10 4 1 2 0 11) 'vector)))
    (when *spec-loaded*
      (setq *spec-states*
            (acons *spec-current*
                   (cons (nth *spec-module* *spec-modules*) (spec-instance-swap *spec-cpu*))
                   *spec-states*)))
    (setq *spec-loaded* t)
    (setq *spec-cpu* (make-wasm))
    (setq *spec-current* *spec-instance*)
    (setf (wasm-mem-base *spec-cpu*) (wrap 32 (+ #x80000000 (ash *spec-instance* 20))))
    (setq *spec-instance* (+ *spec-instance* 1))
    (wasm-load *spec-cpu* bytes *spec-registry*)
    (push (list '(115 112 101 99 116 101 115 116) '(112 114 105 110 116 95 105 51 50) 0
                (wasm-mem-base *spec-cpu*) (wasm-pages *spec-cpu*) (wasm-limit *spec-cpu*)
                0 *spec-current* (spec-instance-swap *spec-cpu*))
          *spec-registry*)))

(defun spec-run-command (c)
  "run one command: :pass, :fail, :refused or :skip"
  (case (first c)
    (:module
     ;; the instance being left keeps its state for calls into it
     (when *spec-loaded*
       (setq *spec-states*
             (acons *spec-current*
                    (cons (nth *spec-module* *spec-modules*) (spec-instance-swap *spec-cpu*))
                    *spec-states*)))
     (setq *spec-loaded* t)
     (setq *spec-cpu* (make-wasm))
     ;; each instance's linear memory is its own window, at the top of the space
     (setf (wasm-mem-base *spec-cpu*) (wrap 32 (+ #x80000000 (ash *spec-instance* 20))))
     (setq *spec-instance* (+ *spec-instance* 1))
     (setq *spec-current* (- *spec-instance* 1))
     (setq *spec-module* (second c))
     (setq *spec-skip* (/= 0 (wasm-load *spec-cpu* (nth *spec-module* *spec-modules*) *spec-registry*)))
     (if *spec-skip* :refused :pass))
    (:assert-invalid
     (if (null (nth (second c) *spec-modules*))
         :skip
         (progn
           (setq *spec-cpu* (make-wasm))
           (if (= 0 (wasm-load *spec-cpu* (nth (second c) *spec-modules*))) :fail :pass))))
    (:assert-malformed
     (if (null (nth (second c) *spec-modules*))
         :skip
         (progn
           (setq *spec-cpu* (make-wasm))
           (if (= 0 (wasm-load *spec-cpu* (nth (second c) *spec-modules*))) :fail :pass))))
    (:assert-return
     (if *spec-skip*
         :skip
         (let ((bytes (nth *spec-module* *spec-modules*)))
           (spec-invoke *spec-cpu* (second c) (third c) bytes)
           (if (/= 0 (wasm-exc *spec-cpu*))
               :fail
               (if (= (spec-check *spec-cpu* (fourth c)) 1) :pass :fail)))))
    (:assert-trap
     (if *spec-skip*
         :skip
         (let ((bytes (nth *spec-module* *spec-modules*)))
           (spec-invoke *spec-cpu* (second c) (third c) bytes)
           (if (/= 0 (wasm-exc *spec-cpu*)) :pass :fail))))
    (:invoke
     (if *spec-skip*
         :skip
         (let ((bytes (nth *spec-module* *spec-modules*)))
           (spec-invoke *spec-cpu* (second c) (third c) bytes)
           (if (/= 0 (wasm-exc *spec-cpu*)) :fail :pass))))
    (:register
     (let ((name (second c)) (bytes (nth *spec-module* *spec-modules*)) (cpu *spec-cpu*))
       (dotimes (j (wasm-ecount cpu))
         (let ((fn nil))
           (dotimes (k (aref (wasm-enlen cpu) j) (setq fn (nreverse fn)))
             (push (aref bytes (+ (aref (wasm-ename cpu) j) k)) fn))
           (push (list name fn (aref (wasm-ekind cpu) j)
                       (wasm-mem-base cpu) (wasm-pages cpu) (wasm-limit cpu) (aref (wasm-eidx cpu) j) *spec-current*)
                 *spec-registry*)))
       :pass))
    (t :skip)))

(spec-install-spectest)
(dolist (c *spec-commands*)
  (let ((r (spec-run-command c)))
    (cond ((eq r :pass) (setq *spec-pass* (+ *spec-pass* 1)))
          ((eq r :fail) (setq *spec-fail* (+ *spec-fail* 1))
                        (format t "FAIL ~S~%" c))
          (t (setq *spec-skip-count* (+ *spec-skip-count* 1))))))
(format t "pass ~D fail ~D skip ~D~%" *spec-pass* *spec-fail* *spec-skip-count*)
(format t "left out by the converter: ~S~%" *spec-skipped*)
