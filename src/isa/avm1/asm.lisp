;;;; asm.lisp - compile-time AVM1 assembler and minimal SWF builder for tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each instruction is either a symbol (label) or a list:
;;;;   (action-pop) / (action-add2) / ...        no-payload actions
;;;;   (action-push item ...)                    each item: (:str s) (:i32 n) (:f64 x) (:bool b) (:reg r) (:c8 i) (:c16 i) :null :undef
;;;;   (action-constant-pool s ...)              string table
;;;;   (action-store-register r)                 register byte
;;;;   (action-jump label) / (action-if label)   relative to end of instruction
;;;;   (action-define-function name (p...) body) inline function

(in-package :isa.avm1)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun avm1-u16le (v) (list (ldb (byte 8 0) v) (ldb (byte 8 8) v)))
  (defun avm1-u32le (v) (loop for s from 0 to 24 by 8 collect (ldb (byte 8 s) v)))
  (defun avm1-cstr (s)
    (append (loop for ch across s collect (char-code ch)) (list 0)))

  (defun avm1-push-item-bytes (item)
    (cond ((eq item :null) (list 2))
          ((eq item :undef) (list 3))
          ((and (consp item) (eq (car item) :str)) (cons 0 (avm1-cstr (second item))))
          ((and (consp item) (eq (car item) :reg)) (list 4 (ldb (byte 8 0) (second item))))
          ((and (consp item) (eq (car item) :bool)) (list 5 (if (second item) 1 0)))
          ((and (consp item) (eq (car item) :f64))
           (let ((bits (f64-bits (second item))))
             (cons 6 (append (avm1-u32le (ldb (byte 32 32) bits))
                             (avm1-u32le (ldb (byte 32 0) bits))))))
          ((and (consp item) (eq (car item) :i32))
           (cons 7 (avm1-u32le (ldb (byte 32 0) (second item)))))
          ((and (consp item) (eq (car item) :c8)) (list 8 (ldb (byte 8 0) (second item))))
          ((and (consp item) (eq (car item) :c16)) (cons 9 (avm1-u16le (second item))))
          (t (error "avm1-assemble: bad push item ~S" item))))

  (defun avm1-assemble (forms)
    "assemble FORMS into a list of bytes (with trailing ActionEnd 0x00 if omitted)"
    (let ((entries nil) (labels nil) (pc 0))
      (dolist (f forms)
        (if (symbolp f)
            (push (cons f pc) labels)
            (let* ((op (avm1-op-opcode (avm1-op (first f))))
                   (b (cond ((< op #x80) (list op))
                            ((= op #x96) ; ActionPush
                             (let ((pay (loop for it in (cdr f) append (avm1-push-item-bytes it))))
                               (append (list op) (avm1-u16le (length pay)) pay)))
                            ((= op #x88) ; ActionConstantPool
                             (let ((pay (append (avm1-u16le (length (cdr f)))
                                                (loop for s in (cdr f) append (avm1-cstr s)))))
                               (append (list op) (avm1-u16le (length pay)) pay)))
                            ((= op #x87) ; ActionStoreRegister
                             (list op 1 0 (ldb (byte 8 0) (second f))))
                            ((= op #x83) ; ActionGetURL url target
                             (destructuring-bind (url target) (cdr f)
                               (let ((pay (append (avm1-cstr url) (avm1-cstr target))))
                                 (append (list op) (avm1-u16le (length pay)) pay))))
                            ((= op #x9A) ; ActionGetURL2 flags
                             (append (list op) (avm1-u16le 1)
                                     (list (ldb (byte 8 0) (second f)))))
                            ((= op #x81) ; ActionGotoFrame
                             (append (list op) (avm1-u16le 2) (avm1-u16le (second f))))
                            ((or (= op #x99) (= op #x9D)) ; Jump / If (placeholder)
                             (list :branch op (second f) pc))
                            ((= op #x94) ; ActionWith body...
                             (let ((body (avm1-assemble (cdr f))))
                               (append (list op) (avm1-u16le (length body)) body)))
                            ((= op #x9B) ; ActionDefineFunction name params body
                             (destructuring-bind (name params body) (cdr f)
                               (let* ((body-bytes (avm1-assemble body))
                                      (hdr (append (avm1-cstr name)
                                                   (avm1-u16le (length params))
                                                   (loop for p in params append (avm1-cstr p))
                                                   (avm1-u16le (length body-bytes)))))
                                 (append (list op) (avm1-u16le (length hdr)) hdr body-bytes))))
                            ((= op #x8E) ; ActionDefineFunction2 name nregs flags params body
                             (destructuring-bind (name nregs flags params body) (cdr f)
                               (let* ((body-bytes (avm1-assemble body))
                                      (hdr (append (avm1-cstr name)
                                                   (avm1-u16le (length params))
                                                   (list (ldb (byte 8 0) nregs))
                                                   (avm1-u16le flags)
                                                   (loop for p in params
                                                         append (cons (ldb (byte 8 0) (first p))
                                                                      (avm1-cstr (second p))))
                                                   (avm1-u16le (length body-bytes)))))
                                 (append (list op) (avm1-u16le (length hdr)) hdr body-bytes))))
                            ((= op #x8F) ; ActionTry catch-spec try-body catch-body finally-body
                             (destructuring-bind (cspec tbody cbody fbody) (cdr f)
                               (let* ((tb (avm1-assemble tbody))
                                      (cb (if cspec (avm1-assemble cbody) nil))
                                      (fb (if fbody (avm1-assemble fbody) nil))
                                      (flags (logior (if cspec 1 0)
                                                     (if fbody 2 0)
                                                     (if (and cspec (eq (car cspec) :reg)) 4 0)))
                                      (target (cond ((null cspec) nil)
                                                    ((eq (car cspec) :reg)
                                                     (list (ldb (byte 8 0) (second cspec))))
                                                    ((eq (car cspec) :name)
                                                     (avm1-cstr (second cspec)))
                                                    (t (error "avm1-assemble: bad catch spec ~S" cspec))))
                                      (hdr (append (list flags)
                                                   (avm1-u16le (length tb))
                                                   (avm1-u16le (if cb (length cb) 0))
                                                   (avm1-u16le (if fb (length fb) 0))
                                                   target)))
                                 (append (list op) (avm1-u16le (length hdr)) hdr
                                         tb cb fb))))
                            (t (error "avm1-assemble: unsupported action ~S" f)))))
              (let ((len (if (and (consp b) (eq (car b) :branch)) 5 (length b))))
                (push b entries)
                (incf pc len)))))
      (let ((out nil))
        (dolist (e (nreverse entries))
          (if (and (consp e) (eq (car e) :branch))
              (destructuring-bind (tag op lbl at) e
                (declare (ignore tag))
                (let* ((target (if (symbolp lbl)
                                   (or (cdr (assoc lbl labels)) (error "avm1-assemble: missing label ~S" lbl))
                                   (+ at 5 lbl)))
                       (off (- target (+ at 5))))
                  (setq out (nconc out (list op 2 0) (avm1-u16le (ldb (byte 16 0) off))))))
              (setq out (nconc out (copy-list e)))))
        out)))

  (defun avm1-do-action-bytes (actions)
    "one DoAction tag's payload for ACTIONS"
    (let ((n (length actions)))
      (if (< n #x3F)
          (append (avm1-u16le (logior (ash 12 6) n)) actions)
          (append (avm1-u16le (logior (ash 12 6) #x3F)) (avm1-u32le n) actions))))

  (defun avm1-swf-bytes (actions &key (ver 8) (fps 25) frame-actions)
    "wrap compiled AVM1 ACTIONS byte list in a minimal uncompressed FWS SWF;
     FRAME-ACTIONS holds the compiled action lists of the frames after the first"
    (let* ((do-action (avm1-do-action-bytes actions))
           (rect (list #x00))
           (hdr2 (append rect (list 0 (ldb (byte 8 0) fps))
                         (avm1-u16le (+ 1 (length frame-actions)))))
           (show-frame (avm1-u16le (logior (ash 1 6) 0)))
           (end-tag (avm1-u16le 0))
           (extra nil))
      (dotimes (i (length frame-actions))
        (setq extra (append extra (avm1-do-action-bytes (nth i frame-actions)) show-frame)))
      (let* ((payload (append hdr2 do-action show-frame extra end-tag))
             (flen (+ 8 (length payload))))
        (append (list 70 87 83 (ldb (byte 8 0) ver))
                (avm1-u32le flen)
                payload)))))
