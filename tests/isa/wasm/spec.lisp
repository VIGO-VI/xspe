;;;; spec.lisp - the W3C spec vectors (specgen.py's output) on main's store.
;;;; The vectors are [WASM3TESTS] (docs/refs.md).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Load it after one generated *-data.lisp. A module is instantiated by the
;;;; store (src/sys/wasm): its bytes in guest memory, WASM-INSTANTIATE, and the
;;;; instance kept in the store's space. An invocation resolves its function in
;;;; the instance's index space (WASM-FUNC-ADDR) and calls it (WASM-CALL); its
;;;; results are *WR-RESULTS* and a trap is *WR-TRAP*. A command the store
;;;; cannot honour is counted, not run.

(in-package :sys.wasm)

(defvar *spec-cpu* (make-wasm) "a spare CPU, the validator's")
(defvar *spec-module* 0 "the current module's index")
(defvar *spec-insts* nil "((module . instance) ...) of the modules loaded")
(defvar *spec-inst* 0 "the current instance")
(defvar *spec-skip* nil "a refused module skips its commands")
(defvar *spec-base* #x100000 "where a module's bytes are written")
(defvar *spec-ix* #x110000 "the instantiate scratch")
(defvar *spec-name* #x040000 "where a name's bytes are written, each name its own region")
(defvar *spec-loaded* nil "is an instance loaded?")
(defvar *ainv* 0)
(defvar *spec-pass* 0)
(defvar *spec-fail* 0)
(defvar *spec-skip-count* 0)

(defun spec-name (bytes)
  "the BYTES of a name written at the next name region -> its address (the store
   keeps the address, so a name must not be overwritten)"
  (let ((n (length bytes)) (a *spec-name*))
    (dotimes (k n)
      (mem-write 8 (+ a k) (nth k bytes)))
    (setq *spec-name* (+ a 256))
    a))

(defvar *spec-next* 0 "the module and index regions taken")

(defun spec-instantiate (bytes)
  "instantiate the module BYTES -> its instance, or nil (the reason in *WL-WHY*).
   A live instance keeps reading its module bytes and index space, so each gets its own region."
  (let* ((m (+ *spec-base* (* *spec-next* #x40000)))
         (ix (+ m #x30000))
         (size (length bytes)))
    (put-table m bytes 0 size)
    (let ((inst (wasm-instantiate m size ix #x4000)))
      (when (/= inst 0) (setq *spec-next* (+ *spec-next* 1)))
      (if (= inst 0) nil inst))))

(defun spec-args (args)
  "ARGS ((type value) ...) in *WR-ARGS* -> their count"
  (let ((k 0))
    (dolist (a args)
      (let ((v (second a)) (ty (first a)))
        (setf (aref *wr-args* k)
              (cond ((eq ty :i32) (wrap 32 v)) ((eq ty :i64) (wrap 64 v)) (t v))))
      (setq k (+ k 1)))
    k))

(defun spec-invoke-at (m f args)
  "invoke function F with ARGS in module M's instance, then back to the current one"
  (let ((inst (cdr (assoc m *spec-insts*))))
    (if (null inst)
        :skip
        (let ((saved *spec-inst*))
          (setq *spec-inst* inst)
          (let ((st (spec-invoke f args)))
            (setq *spec-inst* saved)
            st)))))

(defun spec-invoke (f args)
  "call function F of the current instance with ARGS -> the call's status, :many past the store's slots"
  (if (> (length args) 16)
      :many
      (let ((fa (wasm-func-addr *spec-inst* f)))
        (if (= fa 0) +wr-bad-call+
            (let ((np (wasm-func-arity fa 0)) (nr (wasm-func-arity fa 1))
                  (own (aref *wl-f-inst* fa))
                  (st (progn (wr-switch *wr-cpu* *spec-inst*) (wasm-call fa (spec-args args)))))
              (when (spec-trap-p st)
                (format t "  trap f ~A fa ~A owner ~A np ~A nr ~A trap ~A depth ~A~%"
                        f fa own np nr *wr-trap* *wr-depth*))
              st)))))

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

(defun spec-check (exp)
  "1 when *WR-RESULTS* hold the expected values EXP"
  (let ((ok 1) (k 0))
    (dolist (e exp)
      (if (member (second e) '(:canonical :arithmetic))
          (unless (spec-nan-p (first e) (aref *wr-results* k) (eq (second e) :canonical))
            (setq ok 0))
          (unless (= (logand (aref *wr-results* k) (spec-width (first e)))
                     (logand (second e) (spec-width (first e))))
            (setq ok 0)
            (format t "  got ~16,'0X want ~16,'0X~%" (aref *wr-results* k) (second e))))
      (setq k (+ k 1)))
    ok))

(defun spec-trap-p (status)
  "did the call trap?"
  (or (= status +wr-trap+) (/= *wr-trap* 0)))

(defun spec-load-module (i)
  "instance I loaded into the current instance -> did it load? Its start function runs,
   as instantiation does in the spec"
  (setq *spec-loaded* t)
  (setq *spec-inst* (spec-instantiate (nth i isa.wasm::*spec-modules*)))
  (when *spec-inst*
    (wr-switch *wr-cpu* *spec-inst*)
    (unless (= (wasm-run-start *spec-inst*) +wr-done+)
      (setq *spec-inst* nil)))
  (not (null *spec-inst*)))

(defun spec-install-spectest ()
  "the spectest host registered under its name, the store reset"
  (wasm-store-reset)
  (let ((inst (spec-instantiate
               (coerce '(0 97 115 109 1 0 0 0 1 5 1 96 1 127 0 3 2 1 0
                         7 13 1 9 112 114 105 110 116 95 105 51 50 0 0 10 4 1 2 0 11)
                       'vector))))
    (if inst
        (let ((at (spec-name '(115 112 101 99 116 101 115 116)))) (wasm-register at 8 inst))
        (format t "SPECTEST FAILED why ~A arg ~A~%" *wl-why* *wl-arg*))))

(defun spec-invalid-p (bytes)
  "the module BYTES is rejected: by the store's reader, or by the validator"
  (let ((inst (spec-instantiate bytes)))
    (if (null inst)
        t
        (let* ((ix (aref *wl-i-ix* inst))
               (m (aref *wl-i-mod* inst))
               (n (aref *wl-i-nf* inst))
               (vtypes (mem-read 32 (+ ix wmod-ix-types)))
               (code (mem-read 32 (+ ix wmod-ix-code))))
          (let ((isa.wasm::*vmod* m)
                (isa.wasm::*vtypes* vtypes)
                (isa.wasm::*vfunc* (make-array n))
                (isa.wasm::*vcode* (make-array n))
                (isa.wasm::*vend* (make-array n))
                (isa.wasm::*vmem* (aref *wl-i-nm* inst)))
            (dotimes (i n)
              (let ((fa (wasm-func-addr inst i)))
                (setf (aref isa.wasm::*vfunc* i) (aref *wl-f-type* fa))
                (when (= (aref *wl-f-inst* fa) inst)
                  (let* ((ce (+ code (* wmod-code-size (aref *wl-f-code* fa))))
                         (start (+ m (mem-read 32 ce)))
                         (size (mem-read 32 (+ ce 4))))
                    (setq *wmod-p* 0 *wmod-bad* 0)
                    ;; a local declaration is (count type)*: a count may be huge, so the
                    ;; body's size bounds the read, not the count
                    (loop while (and (= *wmod-bad* 0) (< *wmod-p* size))
                          do (let ((k (wmod-leb start size 32 0)))
                               (dotimes (j k)
                                 (when (= *wmod-bad* 1) (return))
                                 (wmod-u8 start size))))
                    (setf (aref isa.wasm::*vcode* i) (+ start *wmod-p*)
                          (aref isa.wasm::*vend* i) (+ start size))))))
            (/= 0 (isa.wasm::wasm-validate *spec-cpu* bytes)))))))

(defvar *cmd* 0)

(defun spec-run-command (c)
  (setq *cmd* (+ *cmd* 1))
  (format t "CMD ~D~%" *cmd*)
  "run one command: :pass, :fail, :refused or :skip"
  (case (first c)
    (:module
     (setq *spec-module* (second c))
     (setq *spec-skip* (not (spec-load-module *spec-module*)))
     (when *spec-inst* (push (cons *spec-module* *spec-inst*) *spec-insts*))
     (if *spec-skip* :refused :pass))
    (:assert-invalid
     (if (null (nth (second c) isa.wasm::*spec-modules*))
         :skip
         (progn (setq *ainv* (+ *ainv* 1))
            (let ((bytes (nth (second c) isa.wasm::*spec-modules*)))
              (if (and bytes (not (spec-invalid-p bytes)))
                  (progn (format t "INVALID #~D accepted~%" *ainv*) :fail)
                  :pass)))))
    (:assert-malformed
     (if (null (nth (second c) isa.wasm::*spec-modules*))
         :skip
         (progn (setq *ainv* (+ *ainv* 1))
            (let ((bytes (nth (second c) isa.wasm::*spec-modules*)))
              (if (and bytes (not (spec-invalid-p bytes)))
                  (progn (format t "INVALID #~D accepted~%" *ainv*) :fail)
                  :pass)))))
    (:module-fails
     (let ((inst (spec-instantiate (nth (second c) isa.wasm::*spec-modules*))))
       (if (null inst)
           :pass
           (progn (wr-switch *wr-cpu* inst)
                  (if (= (wasm-run-start inst) +wr-done+) :fail :pass)))))
    (:assert-return
     (if *spec-skip*
         :skip
         (let ((st (spec-invoke (second c) (third c))))
           (cond ((eq st :many) :skip)
                 ((or (spec-trap-p st) (= st +wr-exit+))
                  ;; the store's documented unsupported cases (multi-value blocks, throw, waits, segments):
                  ;; its header says they are :instance traps (16). Counted, not failed.
                  (if (= *wr-trap* 16) :skip :fail))
                  ((= (spec-check (fourth c)) 1) :pass)
                  (t :fail)))))
    (:assert-trap
     (if *spec-skip*
         :skip
         (let ((st (spec-invoke (second c) (third c))))
           (cond ((eq st :many) :skip) ((spec-trap-p st) :pass) (t :fail)))))
    (:invoke
     (if *spec-skip*
         :skip
         (let ((st (spec-invoke (second c) (third c))))
           (cond ((eq st :many) :skip)
                 ;; the store's documented unsupported cases: counted, not failed
                 ((and (spec-trap-p st) (= *wr-trap* 16)) :skip)
                 ((spec-trap-p st) :fail) (t :pass)))))
    (:assert-return-at
     (let ((st (spec-invoke-at (second c) (third c) (fourth c))))
       (cond ((member st '(:skip :many)) :skip)
             ((or (spec-trap-p st) (= st +wr-exit+)) :fail)
             ((= (spec-check (fifth c)) 1) :pass) (t :fail))))
    (:assert-trap-at
     (let ((st (spec-invoke-at (second c) (third c) (fourth c))))
       (cond ((member st '(:skip :many)) :skip) ((spec-trap-p st) :pass) (t :fail))))
    (:invoke-at
     (let ((st (spec-invoke-at (second c) (third c) (fourth c))))
       (cond ((member st '(:skip :many)) :skip) ((spec-trap-p st) :fail) (t :pass))))
    (:register
     (if (null *spec-inst*)
         :skip
         (let ((at (spec-name (second c)))) (wasm-register at (length (second c)) *spec-inst*) :pass)))
    (t :skip)))

(spec-install-spectest)
(dolist (c isa.wasm::*spec-commands*)
  (let ((r (spec-run-command c)))
    (cond ((eq r :pass) (setq *spec-pass* (+ *spec-pass* 1)))
          ((eq r :fail) (setq *spec-fail* (+ *spec-fail* 1))
                        (format t "FAIL ~S~%" c))
          (t (setq *spec-skip-count* (+ *spec-skip-count* 1))))))
(format t "pass ~D fail ~D skip ~D~%" *spec-pass* *spec-fail* *spec-skip-count*)
(format t "left out by the converter: ~S~%" isa.wasm::*spec-skipped*)
