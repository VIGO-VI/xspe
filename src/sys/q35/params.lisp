;;;; params.lisp - the Q35 machine's sizes and clocks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; RAM is the flat space at its physical address (README.md, "Physical
;;;; memory and DMA"): it ends below the staging area (lib's stage-base,
;;;; 60000000h), which holds the firmware image and fw_cfg's items, so at
;;;; most 1280 MiB. The clocks: the CPU runs one instruction a tick of
;;;; +CPU-HZ+ (a choice: the TSC, the local APIC's bus and the HPET count at
;;;; it); the PIT, the RTC and the PM timer count at their own rates, read
;;;; from the same ticks.

(in-package :sys.q35)

(defconstant +cpu-hz+ 100000000)
(defconstant +ram-max-mib+ 1280)
(defconstant +bios-max+ #x400000)          ; 4 MiB: SeaBIOS is 256 KiB, OVMF's code 2-4 MiB
(defconstant +page+ 4096)
(defconstant +pages+ 327680)            ; +ram-max-mib+ MiB in 4 KiB pages (mem.lisp declares its arrays so)

;; the map ([QEMU-Q35] runs: info mtree -f)
(defconstant +ecam-base+ #xB0000000)
(defconstant +ecam-size+ #x10000000)
(defconstant +ioapic-base+ #xFEC00000)
(defconstant +hpet-base+ #xFED00000)
(defconstant +rcrb-size+ #x4000)
(defconstant +lapic-size+ #x1000)

;; the slice a run of the CPU takes at most before the board looks at its timers again (ticks)
(defconstant +slice+ 20000)

;; the CPU and the machine's time: *TICKS* counts +CPU-HZ+ ticks since power-on (an instruction run is one,
;; a halted CPU's wait is the ticks to the next event), *INSNS* the instructions run
(declaim (type i386 *cpu*) (type u64 *ticks* *insns*))
(defparameter *cpu* (make-i386))
(defparameter *ticks* 0)
(defparameter *insns* 0)
