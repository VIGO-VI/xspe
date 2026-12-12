;; SPDX-License-Identifier: GPL-3.0-or-later
;; PI, a constant of the standard, bound by a LOOP's FOR: refused, as ECL refuses it
(loop for p in '(a b) for pi from 0 collect (list p pi))
