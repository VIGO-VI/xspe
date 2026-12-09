;; SPDX-License-Identifier: GPL-3.0-or-later
;; #. evaluates its form as it is read, in the null environment: it sees the constants and functions the
;; file defined before it; under #+ of a missing feature it is not evaluated
(defconstant +word+ 60)
(defun mask (n) (1- (ash 1 n)))
(format t "plain ~S~%" #.(+ 1 2))
(format t "constant ~O~%" #.(mask +word+))
(format t "quoted list ~S~%" '(a #.(* 2 3) c))
(format t "in a case key ~S~%" (case 7 (#.(+ 3 4) 'seven) (t 'other)))
(format t "suppressed ~S~%" '(#+no-such-feature #.(error "not evaluated") kept))
(defvar *seen* 0)
#.(progn (setq *seen* 1) nil)
(format t "evaluated once ~S~%" *seen*)
