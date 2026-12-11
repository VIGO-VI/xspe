;;;; fmtflt.lisp - FORMAT's ~F, fixed point (CLHS 22.3.3.1): the digits after the point, the width,
;;;; ~@F's sign, an integer argument, and the fewest digits with no D.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(print (format nil "~,4F" 1.3333333333d0))
(print (format nil "~,2F" 0.5d0))
(print (format nil "~8,3F|" 3.14159d0))
(print (format nil "~,1@F" 2.0d0))
(print (format nil "~,2F" 7))
(print (format nil "~F" 1.5d0))
(print (format nil "~F" 0.1d0))
(print (format nil "~,3F" -0.25d0))
(print (format nil "~F" 'none))
