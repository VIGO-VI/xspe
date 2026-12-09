;;;; params.lisp - the Q35 machine's sizes and clocks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; RAM is the wide space at its physical address (README.md, "Physical
;;;; memory and DMA"; mem.lisp): below 4 GiB to the PCI hole, the rest from
;;;; 4 GiB, as QEMU's q35 splits it. The flat space keeps the staging area
;;;; (the firmware image, fw_cfg's items, the VGA's memory). The clocks: the CPU runs one instruction a tick of
;;;; +CPU-HZ+ (a choice: the TSC, the local APIC's bus and the HPET count at
;;;; it); the PIT, the RTC and the PM timer count at their own rates, read
;;;; from the same ticks.

(in-package :sys.q35)

(defconstant +cpu-hz+ 100000000)
(defconstant +ram-max-mib+ 129024)        ; 126 GiB: RAM's top at most 128 GiB (+RAM-MAX-TOP+)
(defconstant +ram-max-top+ #x2000000000)  ; the wide space below 128 GiB: RAM at its physical address
(defconstant +ver-base+ #x3000000000)     ; at 192 GiB: each RAM page's version, 4 bytes (mem.lisp)
(defconstant +wide-bits-min+ 39)          ; the wide space reserved: 512 GiB at least (sata.lisp's overlays above 256 GiB)
(defconstant +bios-max+ #x400000)          ; 4 MiB: SeaBIOS is 256 KiB, OVMF's code 2-4 MiB
(defconstant +page+ 4096)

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
;; *CPU* is the one x86 system level's (ISA.I386::*CPU*, src/isa/i386/long.lisp, imported by package.lisp):
;; a struct global is its own storage, so a second name for it would be a copy
(declaim (type u64 *ticks* *insns*))
(defparameter *ticks* 0)
(defparameter *insns* 0)
