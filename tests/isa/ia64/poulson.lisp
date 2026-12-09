;;;; poulson.lisp - the 9500 model's instructions: clz, mpy4, mpyshl4, ld16 and st16, absent before it.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.ia64)

(defmacro nopm () '(ia64-slot nop.m))
(defmacro nopi () '(ia64-slot nop.i))

(let ((cpu (setup (list (ia64-bundle :mii (nopm) (ia64-slot clz :r1 3 :r3 2) (ia64-slot mpy4 :r1 4 :r2 2 :r3 5))
                        (ia64-bundle :mii (ia64-slot st16 :r3 6 :r2 2) (nopi) (nopi) :stop t)
                        (ia64-bundle :mii (ia64-slot ld16 :r1 7 :r3 6) (nopi) (nopi))))))
  (set-grs cpu 2 #x00F0000000000001 5 #x100000003 6 #x9000)
  (setf (aref (ia64-ar cpu) +ar-csd+) #xABCD)
  (steps cpu 1)
  (check "clz" (rgr cpu 3) 8)
  (check "mpy4" (rgr cpu 4) 3)
  (steps cpu 1)
  (setf (aref (ia64-ar cpu) +ar-csd+) 0)
  (steps cpu 1)
  (check "st16 ld16" (list (rgr cpu 7) (aref (ia64-ar cpu) +ar-csd+)) (list #x00F0000000000001 #xABCD))
  (check "exc" (ia64-exc cpu) 0))

(done)
