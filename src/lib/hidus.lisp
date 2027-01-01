;;;; hidus.lisp - a HID keyboard usage as its US character and as its Windows virtual key.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; For a machine whose programs read characters or virtual keys: host-key-event gives usages ([HID-UT] page 7).
;;;; The characters are those of a US layout (*our choice*: a host gives no layout), with Enter #x0d, Tab #x09,
;;;; Backspace #x08, Escape #x1b and Delete #x7f. The virtual keys are those of WinUser.h (VK_...).

(in-package :lib)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; rows of usages in order: the first usage, then the characters without and with Shift
  (defparameter *hid-us-rows*
    '((#x04 "abcdefghijklmnopqrstuvwxyz" "ABCDEFGHIJKLMNOPQRSTUVWXYZ")
      (#x1e "1234567890" "!@#$%^&*()")
      (#x2c " -=[]\\" " _+{}|")
      (#x33 ";'`,./" ":\"~<>?")))
  (defun hid-us-table (shifted)
    (let ((v (make-list 128 :initial-element 0)))
      (dolist (e *hid-us-rows*)
        (loop for c across (if shifted (third e) (second e)) for u from (first e)
              do (setf (nth u v) (char-code c))))
      (setf (nth #x28 v) #x0d (nth #x29 v) #x1b (nth #x2a v) #x08 (nth #x2b v) #x09 (nth #x4c v) #x7f)
      v))
  ;; the first usage, then the virtual keys in order
  (defparameter *hid-vk-rows*
    '((#x04 65 66 67 68 69 70 71 72 73 74 75 76 77 78 79 80 81 82 83 84 85 86 87 88 89 90)
      (#x1e 49 50 51 52 53 54 55 56 57 48)
      ;; Enter Escape Backspace Tab Space - = [ ] \
      (#x28 13 27 8 9 32 189 187 219 221 220)
      ;; ; ' ` , . / Caps Lock, F1 to F12, Print Screen, Scroll Lock, Pause
      (#x33 186 222 192 188 190 191 20 112 113 114 115 116 117 118 119 120 121 122 123 44 145 19)
      ;; Insert Home Page Up Delete End Page Down Right Left Down Up Num Lock
      (#x49 45 36 33 46 35 34 39 37 40 38 144)
      ;; the keypad: / * - + Enter 1 to 9 0 .
      (#x54 111 106 109 107 13 97 98 99 100 101 102 103 104 105 96 110)
      ;; Control Shift Alt Windows, left then right
      (#xe0 17 16 18 91 17 16 18 92)))
  (defun hid-vk-table ()
    (let ((v (make-list 256 :initial-element 0)))
      (dolist (e *hid-vk-rows* v)
        (loop for k in (rest e) for u from (first e) do (setf (nth u v) k))))))

(macrolet ((tables ()
             `(progn
                (declaim (type (simple-array u8 (128)) *hid-us-plain* *hid-us-shift*)
                         (type (simple-array u8 (256)) *hid-vk*))
                (defparameter *hid-us-plain* (make-array 128 :element-type 'u8 :initial-contents ',(hid-us-table nil)))
                (defparameter *hid-us-shift* (make-array 128 :element-type 'u8 :initial-contents ',(hid-us-table t)))
                (defparameter *hid-vk* (make-array 256 :element-type 'u8 :initial-contents ',(hid-vk-table))))))
  (tables))

(defun hid-us-char (event)
  "the US character of host-key-event's EVENT, with its Shift, or 0"
  (declare (type u32 event))
  (let ((usage (logand event #xffff)))
    (declare (type u32 usage))
    (cond ((>= usage 128) 0)
          ((or (logbitp 25 event) (logbitp 29 event)) (aref *hid-us-shift* usage))
          (t (aref *hid-us-plain* usage)))))

(defun hid-vk (event)
  "the Windows virtual key of host-key-event's EVENT, or 0"
  (declare (type u32 event))
  (let ((usage (logand event #xffff)))
    (declare (type u32 usage))
    (if (< usage 256) (aref *hid-vk* usage) 0)))
