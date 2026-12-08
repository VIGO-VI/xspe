;;;; ifbot.lisp - an IF whose branches both leave (a RETURN and a RETURN-FROM) gives no value and lowers
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;; In a LOOP's last form, a COND whose last two clauses were (return) and (return-from fn nil): both branches of
;; that IF have the type of no value (they never end), their join too, and ctil declared a result variable of C
;; type void for it, which no C compiler takes (src/lib/fdt/dtb.lisp's token walk). tests/CMakeLists.txt:
;; lower_ifbot (tests/golden/lower_ifbot.out).
(in-package :core)

(defun ib-walk (base)
  "the tokens at BASE: 4 passed, 9 the end (-> T), any other refused (-> NIL)"
  (declare (type (unsigned-byte 32) base))
  (let ((at 0))
    (declare (type (unsigned-byte 32) at))
    (loop
      (let ((tok (mem-read 32 (+ base at))))
        (declare (type (unsigned-byte 32) tok))
        (cond ((= tok 4) (setq at (+ at 4)))
              ((= tok 9) (return))
              (t (return-from ib-walk nil))))))
  t)

(define-entry main "main" ()
  (mem-write 32 #x1000 4) (mem-write 32 #x1004 4) (mem-write 32 #x1008 9)
  (mem-write 32 #x2000 4) (mem-write 32 #x2004 7)
  (host-write-string "4 4 9: ") (host-write-string (if (ib-walk #x1000) "end" "refused")) (host-newline)
  (host-write-string "4 7: ") (host-write-string (if (ib-walk #x2000) "end" "refused")) (host-newline))

#-ctil (main)
