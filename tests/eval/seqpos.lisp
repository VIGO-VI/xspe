;;;; seqpos.lisp - POSITION, POSITION-IF and COUNT-IF on lists, vectors and strings, with :START, :END,
;;;; :FROM-END and :KEY (CLHS 17.3): a vector walked by its index and a list up to :END, neither copied.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(let ((v (vector 3 1 4 1 5 9 2 6)) (l (list 3 1 4 1 5 9 2 6)))
  (print (list (position 1 v) (position 1 l)))                         ; 1 1
  (print (list (position 1 v :from-end t) (position 1 l :from-end t))) ; 3 3
  (print (list (position 1 v :start 2) (position 1 l :start 2)))       ; 3 3
  (print (list (position 1 v :end 3) (position 1 l :end 3)))           ; 1 1
  (print (list (position 1 v :start 2 :end 3) (position 1 l :start 2 :end 3))) ; NIL NIL
  (print (list (position 1 v :start 0 :end 4 :from-end t)
               (position 1 l :start 0 :end 4 :from-end t)))            ; 3 3
  (print (list (position-if #'evenp v) (position-if #'evenp l :from-end t))) ; 2 7
  (print (list (position 7 v) (position 7 l)))                         ; NIL NIL
  (print (list (position 2 v :key #'1+) (position 2 l :key #'1+)))     ; 1 1
  (print (list (count-if #'oddp v) (count-if #'oddp l)))               ; 5 5
  (print (list (count-if #'oddp v :start 1 :end 5) (count-if #'oddp l :start 1 :end 5))) ; 3 3
  (print (list (count 1 v) (count 1 l :end 3))))                       ; 2 1

(let ((s "hello"))
  (print (list (position #\l s) (position #\l s :from-end t) (position #\z s) (count #\l s)))) ; 2 3 NIL 2

(let ((m (make-array 6 :initial-element 0)))
  (setf (aref m 0) 5 (aref m 1) 7)
  (print (list (position 7 m :end 2) (position 0 m :end 2) (position 0 m)))) ; 1 NIL 2
