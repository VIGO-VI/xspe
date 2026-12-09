;;;; options.lisp - the build options other than the defaults: unaligned accesses in hardware, out-of-frame reads of the physical registers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded on the tukwila model with :unaligned :hardware and
;;;; :out-of-frame-read :physical (tests.cmake): a load within 8 bytes and a
;;;; store within 16 are done, wider ones, those with PSR.ac 1 and the
;;;; semaphores fault; a read past the frame gives the physical register and
;;;; its NaT.

(in-package :isa.ia64)

(defmacro nopm () '(ia64-slot nop.m))
(defmacro nopi () '(ia64-slot nop.i))

(defun mem1 (slot &key (a #x9002) (ac 0))
  "a CPU that ran the M-unit SLOT once, r3 the address A, r2 a value, PSR.ac AC"
  (let ((cpu (setup (list (ia64-bundle :mii slot (nopi) (nopi))))))
    (set-grs cpu 3 a 2 #x1122334455667788)
    (setf (ia64-psr cpu) (dpb ac (byte 1 3) (ia64-psr cpu)))
    (mem-write 64 #x9000 #x0706050403020100 :le)
    (mem-write 64 #x9008 #x0F0E0D0C0B0A0908 :le)
    (steps cpu 1)))

(let ((cpu (mem1 (ia64-slot ld4/r1.mr3 :r1 4 :r3 3))))
  (check "ld4 within 8" (list (ia64-exc cpu) (rgr cpu 4)) (list 0 #x05040302)))
(check "ld4 across 8" (ia64-exc (mem1 (ia64-slot ld4/r1.mr3 :r1 4 :r3 3) :a #x9006)) +exc-unaligned-load+)
(check "ld4 psr.ac" (ia64-exc (mem1 (ia64-slot ld4/r1.mr3 :r1 4 :r3 3) :ac 1)) +exc-unaligned-load+)
(let ((cpu (mem1 (ia64-slot ld4.s/r1.mr3 :r1 4 :r3 3) :a #x9006)))
  (check "ld4.s across 8 defers" (list (ia64-exc cpu) (rnat cpu 4)) (list 0 1)))
(let ((cpu (mem1 (ia64-slot st8/mr3.r2 :r3 3 :r2 2) :a #x9004)))
  (check "st8 within 16" (list (ia64-exc cpu) (mem-read 64 #x9004 :le)) (list 0 #x1122334455667788)))
(check "st8 across 16" (ia64-exc (mem1 (ia64-slot st8/mr3.r2 :r3 3 :r2 2) :a #x900C)) +exc-unaligned-store+)
(check "xchg4 unaligned" (ia64-exc (mem1 (ia64-slot xchg4 :r1 4 :r3 3 :r2 2))) +exc-unaligned-store+)

;; a frame of 2 at BOF 0: GR37 names the physical register 5, GR38 the 6th
(let ((cpu (setup (list (ia64-bundle :mii (nopm) (ia64-slot add/r1.r2.r3 :r1 8 :r2 37 :r3 0)
                                     (ia64-slot add/r1.r2.r3 :r1 9 :r2 38 :r3 0)))
                  :sof 2 :sol 2)))
  (setf (aref (ia64-stk cpu) 5) #x55 (aref (ia64-stk cpu) 6) #x66 (aref (ia64-stk-nat cpu) 6) 1
        (aref (ia64-gr cpu) 37) #x99)
  (steps cpu 1)
  (check "out of frame physical" (list (ia64-exc cpu) (rgr cpu 8) (rnat cpu 8) (rnat cpu 9)) (list 0 #x55 0 1)))

(done)
