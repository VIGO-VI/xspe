;;;; sem.lisp - the IA-64 semantics on sample values: what the reference programs (qemu/*.s) cannot show.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The ALAT's hits, the RSE's stores and loads with the NaT collections,
;;;; the faults (target checks, alloc, p1 = p2, break, privilege), the
;;;; refused encodings and the model's absent ones (itanium2: no clz,
;;;; ld16).

(in-package :isa.ia64)

(defmacro nopm () '(ia64-slot nop.m))
(defmacro nopi () '(ia64-slot nop.i))
(defmacro nopb () '(ia64-slot nop.b))

(defun run1 (bundles &rest keys)
  "a CPU of BUNDLES (setup's KEYS), one bundle run"
  (steps (apply #'setup bundles keys) 1))

;; add with a NaT source: the result's NaT
(let ((cpu (setup (list (ia64-bundle :mii (nopm) (ia64-slot add/r1.r2.r3 :r1 3 :r2 1 :r3 2) (nopi))))))
  (set-grs cpu 1 40 2 2)
  (setf (aref (ia64-nat cpu) 2) 1)
  (steps cpu 1)
  (check "add" (rgr cpu 3) 42)
  (check "add nat" (rnat cpu 3) 1))

;; the target checks: GR0, a stacked register past the frame
(check "add r0" (ia64-exc (run1 (list (ia64-bundle :mii (nopm) (ia64-slot add/r1.r2.r3 :r1 0 :r2 1 :r3 2) (nopi)))))
       +exc-illegal+)
(check "add r40, sof 8" (ia64-exc (run1 (list (ia64-bundle :mii (nopm) (ia64-slot add/r1.r2.r3 :r1 40 :r2 1 :r3 2)
                                                           (nopi)))
                                        :sof 8 :sol 8))
       +exc-illegal+)

;; a compare with p1 = p2
(check "cmp p1=p2" (ia64-exc (run1 (list (ia64-bundle :mii (nopm) (ia64-slot cmp.eq/p1.p2.r2.r3 :p1 6 :p2 6 :r2 1 :r3 2)
                                                      (nopi)))))
       +exc-illegal+)

;; the ALAT: ld8.a, a store elsewhere keeps the entry (ld8.c.nc keeps the
;; value it has), a store over it drops it (ld8.c.nc loads)
(let ((cpu (setup (list (ia64-bundle :mii (ia64-slot ld8.a/r1.mr3 :r1 4 :r3 5) (nopi) (nopi) :stop t)
                        (ia64-bundle :mii (ia64-slot st8/mr3.r2 :r3 6 :r2 7) (nopi) (nopi) :stop t)
                        (ia64-bundle :mii (ia64-slot ld8.c.nc/r1.mr3 :r1 4 :r3 5) (nopi) (nopi) :stop t)
                        (ia64-bundle :mii (ia64-slot st8/mr3.r2 :r3 5 :r2 7) (nopi) (nopi) :stop t)
                        (ia64-bundle :mii (ia64-slot ld8.c.nc/r1.mr3 :r1 4 :r3 5) (nopi) (nopi) :stop t)))))
  (mem-write 64 #x9000 #x1111 :le)
  (set-grs cpu 5 #x9000 6 #x9008 7 #x2222)
  (steps cpu 2)
  (check "ld8.a" (rgr cpu 4) #x1111)
  (setf (aref (ia64-gr cpu) 4) #x3333)            ; a hit keeps this
  (steps cpu 1)
  (check "ld8.c.nc hit" (rgr cpu 4) #x3333)
  (steps cpu 2)
  (check "ld8.c.nc after a store over it" (rgr cpu 4) #x2222))

;; alloc: SOR changed with an rrb not 0 is a Reserved Register/Field fault
(let ((cpu (setup (list (ia64-bundle :mii (ia64-slot alloc :r1 33 :sof 16 :sol 16 :sor 2) (nopi) (nopi)))
                  :sof 16 :sol 16 :sor 8)))
  (setf (ia64-cfm cpu) (logior (ia64-cfm cpu) (ash 3 18)))
  (steps cpu 1)
  (check "alloc sor with rrb" (ia64-exc cpu) +exc-reserved-reg+))

;; the RSE: a call over a full register file stores the caller's registers,
;; a NaT collection among them; the return loads them back
(let ((cpu (setup nil :sof 90 :sol 90)))
  (setf (aref (ia64-ar cpu) +ar-bspstore+) #x801F0)   ; slot 62 of a collection group
  (dotimes (i 90) (setf (aref (ia64-gr cpu) (+ 32 i)) (+ #x100 i)))
  (setf (aref (ia64-nat cpu) 32) 1 (aref (ia64-nat cpu) 33) 1)
  (ia64-set-frame cpu (ia64-frame-cfm 90 90 0) 90)
  (check "spilled" (ia64-ndirty cpu) 6)
  (check "bspstore" (aref (ia64-ar cpu) +ar-bspstore+) (+ #x801F0 (* 8 86)))   ; 84 registers, two collections
  (check "first spilled" (mem-read 64 #x801F0 :le) #x100)
  (check "the NaT collection" (mem-read 64 #x801F8 :le) (ash 1 62))
  (check "after it" (mem-read 64 #x80200 :le) #x101)
  (ia64-set-frame cpu (ia64-frame-cfm 90 90 0) -90)
  (check "filled" (loop for i below 90 always (= (rgr cpu (+ 32 i)) (+ #x100 i))) t)
  (check "filled nats" (list (rnat cpu 32) (rnat cpu 33) (rnat cpu 34)) '(1 1 0))
  (check "bspstore back" (aref (ia64-ar cpu) +ar-bspstore+) #x801F0))

;; cover: the frame becomes the callers', an empty one
(let ((cpu (run1 (list (ia64-bundle :mib (nopm) (nopi) (ia64-slot cover))) :sof 10 :sol 4)))
  (check "cover cfm" (ia64-cfm cpu) 0)
  (check "cover ndirty" (ia64-ndirty cpu) 10))

;; break: a Break Instruction fault with IIM its immediate
(let ((cpu (run1 (list (ia64-bundle :mii (ia64-slot break.m :imm20a #x1234) (nopi) (nopi))))))
  (check "break" (list (ia64-exc cpu) (ia64-iim cpu)) (list +exc-break+ #x1234)))

;; a privileged instruction at CPL 3
(check "rsm" (ia64-exc (run1 (list (ia64-bundle :mii (ia64-slot rsm) (nopi) (nopi))))) +exc-privileged+)

;; fpma: a pair of singles, 1.5 x 2 + 0.25 and -1 x 3 + 1; refused: loadrs
(let ((cpu (setup (list (ia64-bundle :mfi (nopm) (ia64-slot fpma.s0 :f1 6 :f2 7 :f3 8 :f4 9) (nopi))))))
  (setf (aref (ia64-fr cpu) 8) (fr-pair #x3FC00000 #xBF800000)
        (aref (ia64-fr cpu) 9) (fr-pair #x40000000 #x40400000)
        (aref (ia64-fr cpu) 7) (fr-pair #x3E800000 #x3F800000))
  (steps cpu 1)
  (check "fpma" (aref (ia64-fr cpu) 6) (fr-pair #x40500000 #xC0000000)))
(let ((cpu (run1 (list (ia64-bundle :mii (ia64-slot loadrs) (nopi) (nopi))))))
  (check "loadrs refused" (list (ia64-stop cpu) (ia64-refused cpu)) (list 3 +refused-rse+)))

;; absent from itanium2: clz, ld16
(check "clz" (ia64-exc (run1 (list (ia64-bundle :mii (nopm) (ia64-slot clz :r1 3 :r3 2) (nopi))))) +exc-illegal+)
(check "ld16" (ia64-exc (run1 (list (ia64-bundle :mii (ia64-slot ld16 :r1 3 :r3 2) (nopi) (nopi))))) +exc-illegal+)

(done)
