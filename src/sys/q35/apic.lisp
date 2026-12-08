;;;; apic.lisp - the Q35 machine's local APIC, I/O APIC, HPET and ACPI PM block, and the RCRB window.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The models are src/dev's; here are their windows ([QEMU-Q35] runs: info
;;;; mtree -f): the I/O APIC at FEC00000h, the HPET at FED00000h (1 KiB),
;;;; ICH9's root complex register block at RCBA (16 KiB, chipset.lisp's
;;;; words), the local APIC at IA32_APIC_BASE (FEE00000h at reset, board.lisp
;;;; reads it there) and the PM block at PMBASE (128 bytes, the LPC's). The
;;;; interrupt routing they take part in is board.lisp's.

(in-package :sys.q35)

(declaim (type lapic *lapic*) (type ioapic *ioapic*) (type hpet *hpet*) (type acpipm *pm*))
(defparameter *lapic* (make-lapic))
(defparameter *ioapic* (make-ioapic))
(defparameter *hpet* (make-hpet))
(defparameter *pm* (make-acpipm))

(defun bus-now () *ticks*)
(defun pm-now () (floor (* *ticks* +acpipm-hz+) +cpu-hz+))

;;; ---- the I/O APIC ----------------------------------------------------------------------------------

(define-q35-mmio ioapic #xFEC00000 #x1000)

(defun ioapic-mmio-read (off size)
  (declare (type u32 off size) (ignorable size))
  (ldb (byte (* 8 size) (* 8 (logand off 3))) (ioapic-read *ioapic* (logand off #xFFC))))

(defun ioapic-mmio-write (off size v)
  (declare (type u32 off size v))
  (when (= (logand off 3) 0)
    (ioapic-write *ioapic* off (if (= size 4) v (logand v #xFF))))
  (apic-deliver)
  nil)

;;; ---- the HPET -------------------------------------------------------------------------------------

(define-q35-mmio hpetw #xFED00000 #x400)

(defun hpetw-mmio-read (off size)
  (declare (type u32 off size))
  (hpet-advance *hpet* (bus-now))
  (if (= size 4) (hpet-read *hpet* off 4) (ldb (byte (* 8 size) (* 8 (logand off 3))) (hpet-read *hpet* (logand off #x3FC) 4))))

(defun hpetw-mmio-write (off size v)
  (declare (type u32 off size v))
  (hpet-advance *hpet* (bus-now))
  (if (= size 4)
      (hpet-write *hpet* off 4 v)
      (let* ((old (hpet-read *hpet* (logand off #x3FC) 4)))
        (declare (type u32 old))
        (hpet-write *hpet* (logand off #x3FC) 4 (dev-merge old (wrap 32 (ash v (* 8 (logand off 3)))) (dev-lane-mask off size)))))
  (timers-sync)
  nil)

;;; ---- the local APIC (a window that moves: board.lisp asks LAPIC-AT-P) ------------------------------------

(defun lapic-base ()
  "the local APIC's window, 0 while IA32_APIC_BASE's global enable (bit 11) is clear"
  (let ((b (i386-apicbase *cpu*)))
    (declare (type u64 b))
    (if (logbitp 11 b) (logand b #xFFFFF000) 0)))

(defun lapic-at-p (pa)
  (declare (type u64 pa))
  (let ((b (lapic-base)))
    (declare (type u64 b))
    (and (/= b 0) (>= pa b) (< pa (+ b +lapic-size+)))))

(defun lapicw-read (pa size)
  (declare (type u64 pa) (type u32 size))
  (lapic-advance *lapic* (bus-now))
  (ldb (byte (* 8 size) (* 8 (logand pa 3))) (lapic-read *lapic* (wrap 32 (logand pa #xFFC)))))

(defun lapicw-write (pa size v)
  (declare (type u64 pa) (type u32 size v))
  (lapic-advance *lapic* (bus-now))
  (when (= (logand pa 3) 0)
    (lapic-write *lapic* (wrap 32 (logand pa #xFFC)) v))
  (let ((e (lapic-take-eoi *lapic*)))
    (declare (type u32 e))
    (when (/= e 0) (ioapic-eoi *ioapic* (- e 256)) (apic-deliver)))
  nil)

;;; ---- the PM block (at PMBASE: board.lisp asks PM-AT-P) --------------------------------------------------

(defun pm-at-p (port)
  (declare (type u32 port))
  (let ((b (pm-base)))
    (declare (type u32 b))
    (and (/= b 0) (>= port b) (< port (+ b #x80)))))

(defun pmw-read (port size)
  (declare (type u32 port size))
  (acpipm-advance *pm* (pm-now))
  (acpipm-read *pm* (- port (pm-base)) size))

(defun pmw-write (port size v)
  (declare (type u32 port size v))
  (acpipm-advance *pm* (pm-now))
  (acpipm-write *pm* (- port (pm-base)) size v)
  (timers-sync)
  nil)

;;; ---- the RCRB (at RCBA) ------------------------------------------------------------------------------

(defun rcrb-at-p (pa)
  (declare (type u64 pa))
  (let ((b (rcba)))
    (declare (type u32 b))
    (and (/= b 0) (>= pa b) (< pa (+ b +rcrb-size+)))))

(defun apic-reset ()
  (lapic-reset *lapic* 0)
  (ioapic-reset *ioapic*)
  ;; PIRQA-H at inputs 16-23 are active low: their wires idle high (board.lisp, PIRQ-SET)
  (dotimes (i 8) (ioapic-set-line *ioapic* (+ 16 i) (if (logbitp i *pirq-lines*) 0 1)))
  (hpet-reset *hpet*)
  (acpipm-reset *pm*)
  nil)
