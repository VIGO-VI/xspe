;;;; dialog.lisp - the system dialogs a game opens: messages (libSceMsgDialog), text input (libSceImeDialog), web pages (libSceWebBrowserDialog).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; No dialog has a picture: each is answered at once, as no one at the
;;;; console would answer it otherwise. A message finishes at its first
;;;; status update after it opens with its first button (OK or YES, id 1)
;;;; pressed; a progress bar runs until the game closes it. Text input
;;;; finishes at once, canceled, its text empty. A web page finishes closed
;;;; as it opens: the user went back. savedata.lisp's dialog is the same
;;;; model.
;;;;
;;;; The message and web dialogs are CommonDialog ones: statuses 0 none, 1
;;;; initialized, 2 running, 3 finished; their error codes are savedata.lisp's
;;;; +cdlg-error-...+. SceMsgDialogParam: the common base (48 bytes), size
;;;; (u64) at 48, mode (s32: 1 user message, 2 progress bar, 3 system message)
;;;; at 56. SceMsgDialogResult: mode at 0, result (s32: 0 OK) at 4, buttonId
;;;; at 8, 32 reserved bytes. The web dialog's result: its result (s32: 1
;;;; closed by the user) at 0. As [ANYPS5] core/libs/prx/libSceMsgDialog.native
;;;; and libSceWebBrowserDialog (Export.cpp) and [KYTYPS5] src/libs/dialog.cpp.
;;;;
;;;; The text input dialog has its own statuses (0 none, 1 running, 2
;;;; finished) and end statuses (0 OK, 1 canceled, 2 aborted).
;;;; SceImeDialogParam (#x60 bytes): the text's buffer (char16*) at #x28.
;;;; SceImeDialogResult (16 bytes): endstatus (u32) at 0. As [KYTYPS5]
;;;; src/libs/imeDialog.cpp and imeDialog.h.

(in-package :sys.orbis)

(defconstant +cdlg-error-result-none+ #x80B80007)
(defconstant +cdlg-none+ 0)
(defconstant +cdlg-initialized+ 1)
(defconstant +cdlg-running+ 2)
(defconstant +cdlg-finished+ 3)

(defmacro define-cdlg-init (lib name var)
  "LIB's Initialize NAME: a dialog not yet initialized becomes so"
  `(defhle ,lib ,name ()
     (if (= ,var +cdlg-none+)
         (progn (setq ,var +cdlg-initialized+) 0)
         +cdlg-error-already-initialized+)))

;;; ---- messages ------------------------------------------------------------------------------------

(declaim (type u32 *msgd-status* *msgd-mode* *msgd-button*))
(defparameter *msgd-status* 0)
(defparameter *msgd-mode* 0)
(defparameter *msgd-button* 0)

(define-cdlg-init "libSceMsgDialog" "sceMsgDialogInitialize" *msgd-status*)
(defhle "libSceMsgDialog" "sceMsgDialogOpen" (param)
  (cond ((= *msgd-status* +cdlg-none+) +cdlg-error-not-initialized+)
        ((= *msgd-status* +cdlg-running+) +cdlg-error-invalid-state+)
        ((= param 0) +cdlg-error-arg-null+)
        (t (setq *msgd-mode* (mem-read 32 (+ param 56) :le) *msgd-button* 0 *msgd-status* +cdlg-running+)
           (say 1 "msgdialog: opened (mode " (udec *msgd-mode* ) "), answered with its first button")
           0)))
;; a running message is answered here; a progress bar keeps running
(defun msgd-update ()
  (when (and (= *msgd-status* +cdlg-running+) (/= *msgd-mode* 2))
    (setq *msgd-button* 1 *msgd-status* +cdlg-finished+))
  *msgd-status*)
(defhle "libSceMsgDialog" "sceMsgDialogUpdateStatus" () (msgd-update))
(defhle "libSceMsgDialog" "sceMsgDialogGetStatus" () *msgd-status*)
(defhle "libSceMsgDialog" "sceMsgDialogClose" ()
  (if (= *msgd-status* +cdlg-running+)
      (progn (setq *msgd-status* +cdlg-finished+) 0)
      +cdlg-error-not-running+))
(defhle "libSceMsgDialog" "sceMsgDialogGetResult" (result)
  (cond ((= result 0) +cdlg-error-arg-null+)
        ((/= *msgd-status* +cdlg-finished+) +cdlg-error-not-finished+)
        (t (guest-zero (wrap 32 result) 44)
           (mem-write 32 result *msgd-mode* :le)
           (mem-write 32 (+ result 8) *msgd-button* :le)
           0)))
(defhle "libSceMsgDialog" "sceMsgDialogTerminate" ()
  (if (= *msgd-status* +cdlg-none+)
      +cdlg-error-not-initialized+
      (progn (setq *msgd-status* +cdlg-none+) 0)))

;;; ---- web pages -----------------------------------------------------------------------------------

(declaim (type u32 *webd-status*))
(defparameter *webd-status* 0)

(define-cdlg-init "libSceWebBrowserDialog" "sceWebBrowserDialogInitialize" *webd-status*)
(defhle "libSceWebBrowserDialog" "sceWebBrowserDialogOpen" (param)
  (cond ((= *webd-status* +cdlg-none+) +cdlg-error-not-initialized+)
        ((= *webd-status* +cdlg-running+) +cdlg-error-invalid-state+)
        ((= param 0) +cdlg-error-arg-null+)
        (t (setq *webd-status* +cdlg-finished+)
           (say 1 "webbrowserdialog: opened, closed at once (no browser)")
           0)))
(defhle "libSceWebBrowserDialog" "sceWebBrowserDialogUpdateStatus" () *webd-status*)
(defhle "libSceWebBrowserDialog" "sceWebBrowserDialogGetStatus" () *webd-status*)
(defhle "libSceWebBrowserDialog" "sceWebBrowserDialogGetResult" (result)
  (cond ((= result 0) +cdlg-error-arg-null+)
        ((/= *webd-status* +cdlg-finished+) +cdlg-error-not-finished+)
        (t (mem-write 32 result 1 :le) 0)))
(defhle "libSceWebBrowserDialog" "sceWebBrowserDialogTerminate" ()
  (cond ((= *webd-status* +cdlg-none+) +cdlg-error-not-initialized+)
        ((= *webd-status* +cdlg-running+) +cdlg-error-result-none+)
        (t (setq *webd-status* +cdlg-none+) 0)))

;;; ---- text input ----------------------------------------------------------------------------------

(defconstant +imed-error-busy+ #x80BC0001)
(defconstant +imed-error-invalid-address+ #x80BC0031)
(defconstant +imed-error-not-running+ #x80BC0105)
(defconstant +imed-error-not-finished+ #x80BC0106)
(defconstant +imed-error-not-in-use+ #x80BC0107)
(declaim (type u32 *imed-status* *imed-end*))
(defparameter *imed-status* 0)                 ; 0 none, 1 running, 2 finished
(defparameter *imed-end* 0)                    ; 0 OK, 1 canceled, 2 aborted

(defhle "libSceImeDialog" "sceImeDialogInit" (param extended)
  (cond ((/= *imed-status* 0) +imed-error-busy+)
        ((= param 0) +imed-error-invalid-address+)
        (t (let ((text (mem-read 64 (+ param #x28) :le)))
             (when (/= text 0) (mem-write 16 text 0 :le)))
           (setq *imed-status* 1 *imed-end* 0)
           (say 1 "imedialog: opened, canceled at once (no keyboard)")
           0)))
(defhle "libSceImeDialog" "sceImeDialogGetStatus" ()
  (when (= *imed-status* 1) (setq *imed-status* 2 *imed-end* 1))
  *imed-status*)
(defhle "libSceImeDialog" "sceImeDialogAbort" ()
  (cond ((= *imed-status* 0) +imed-error-not-in-use+)
        ((/= *imed-status* 1) +imed-error-not-running+)
        (t (setq *imed-status* 2 *imed-end* 2) 0)))
(defhle "libSceImeDialog" "sceImeDialogGetResult" (result)
  (cond ((= *imed-status* 0) +imed-error-not-in-use+)
        ((= result 0) +imed-error-invalid-address+)
        ((/= *imed-status* 2) +imed-error-not-finished+)
        (t (guest-zero (wrap 32 result) 16) (mem-write 32 result *imed-end* :le) 0)))
(defhle "libSceImeDialog" "sceImeDialogTerm" ()
  (cond ((= *imed-status* 0) +imed-error-not-in-use+)
        ((/= *imed-status* 2) +imed-error-not-finished+)
        (t (setq *imed-status* 0) 0)))
