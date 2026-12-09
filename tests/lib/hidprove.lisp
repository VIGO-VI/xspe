;; hidprove.lisp - a guest pad's solve shown, and its button transform proved (src/lib/hid.lisp, src/isel/prove.lisp).
;; SPDX-License-Identifier: GPL-3.0-or-later
;;
;; Loaded after src/isel/prove.lisp by lib_hid and each machine's hid test. HID-CHECK-PAD prints the solve of a
;; DEFHID-PAD (each guest control, the abstract control that serves it, its cost) and proves by SAT, for every
;; value of the sample's 33 bits:
;;
;;   rule      the transform (HID-PAD-BUTTONS's expansion) equals the per-control rule (each guest bit from
;;             its abstract control, the active-low bits inverted: HID-PAD-BUTTONS-SPEC);
;;   before    when the caller gives one, the transform equals the machine's hand-written mapping before the
;;             abstract state (its expression of the sample, copied from the commit before), so the port
;;             changed nothing the guest sees.

(in-package :lib)

(defun hid-show-pad (name)
  (format t "~(~a~): ~d controls~%" name (length (hid-pad-map name)))
  (dolist (m (hid-pad-map name))
    (let ((g (cdr (assoc (car m) (get name :hid-pad)))))
      (format t "  ~(~8a~) ~(~8a~) -> ~(~a~)~@[ cost ~d~]~%" (car m) (getf g :kind)
              (if (cdr m) (car (cdr m)) "(unmapped)")
              (and (cdr m) (hid-cost g (cdr m)))))))

(defun hid-prove (what a b v)
  (let ((r (isel:prove-same a b :fields (list (cons v 33)))))
    (format t "  ~a: ~(~a~)~%" what (car r))
    (unless (eq (car r) :proved) (format t "    ~s~%" r))))

(defun hid-check-pad (name &optional before)
  "show NAME's solve, prove its transform against its rule and, given BEFORE (an expression of the sample B),
   against the mapping before"
  (hid-show-pad name)
  ;; B, the sample, is the caller's symbol (its package's), as BEFORE names it
  (let* ((v (intern "B" *package*)) (expr (hid-pad-buttons-expr name v 0)))
    (format t "  transform: ~(~s~)~%" expr)
    (hid-prove "rule" (hid-pad-buttons-spec name v) expr v)
    (when before (hid-prove "before" before expr v))))
