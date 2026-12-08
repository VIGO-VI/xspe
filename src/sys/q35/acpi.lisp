;;;; acpi.lisp - the Q35 machine's ACPI tables, made with lib.acpi and given to the firmware through fw_cfg.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; SeaBIOS (and OVMF) take a QEMU machine's tables from fw_cfg: the files
;;;; etc/acpi/tables, etc/acpi/rsdp and etc/table-loader, the script that
;;;; places them and patches their pointers and checksums ([QEMU-FWCFG];
;;;; src/lib/acpi/README.md, "A machine's table set"). With the script
;;;; there, SeaBIOS moves the PM block to 600h ("Moving pm_base to 0x600",
;;;; QEMU 11.1.2's run), where the FADT says it is.
;;;;
;;;; The set ([ACPI] 6.5): the FACS; a DSDT with \_SB.PCI0 (its resources
;;;; and _PRT), the LPC bridge's ISA devices (RTC, i8042 keyboard and mouse,
;;;; COM1), the HPET and \_S5; an ACPI 2.0 FADT (the ICH9 PM block at 600h,
;;;; SCI IRQ 9, the APM port B2h with F1h/F0h, the reset register CF9h with
;;;; 6, the RTC's century at 32h); the MADT (one local APIC, the I/O APIC at
;;;; FEC00000h, IRQ0 on GSI 2, the SCI level and active high); the HPET; the
;;;; MCFG (ECAM at B0000000h, buses 0-FFh); the WAET. The _PRT gives each
;;;; device's INTA-INTD the GSI of its PIRQ (board.lisp's PIN-PIRQ: PIRQA-D
;;;; at GSI 16-19, active low and level as PCI's are): the APIC mode's
;;;; routing only, so a guest that runs its interrupts through the 8259s
;;;; (Linux's noapic, acpi=noirq) reads the devices' Interrupt Line instead.

(in-package :sys.q35)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun q35-prt-entries ()
    "the _PRT's packages: devices 1-31, pins 0-3 (INTA-INTD) -> (address pin 0 GSI)"
    (loop for dev from 1 to 31
          append (loop for pin from 0 to 3
                       collect `(package 4 ,(logior (ash dev 16) #xFFFF) ,pin 0
                                         ,(+ 16 (if (>= dev 25) pin (logand (+ dev pin) 3))))))))

(defmacro define-q35-acpi ()
  (let ((prt (q35-prt-entries)))
    `(lib.acpi:define-acpi-form q35-acpi (ram-top)
       (acpi-tables
         (facs)
         (definition-block "DSDT" 1 "XSPE" "Q35" 1
           (scope \\_SB
             (device PCI0
               (name _HID (eisaid "PNP0A08"))
               (name _CID (eisaid "PNP0A03"))
               (name _ADR 0)
               (name _UID 0)
               (name _CRS (resource-template
                 (word-bus-number :general-flags #xC :maximum #xFF :length #x100)
                 (io :information 1 :minimum #xCF8 :maximum #xCF8 :alignment 1 :length 8)
                 (word-io :general-flags #xC :type-flags 3 :minimum 0 :maximum #xCF7 :length #xCF8)
                 (word-io :general-flags #xC :type-flags 3 :minimum #xD00 :maximum #xFFFF :length #xF300)
                 (dword-memory :general-flags #xC :type-flags 3 :minimum #xA0000 :maximum #xBFFFF :length #x20000)
                 (dword-memory :general-flags #xC :type-flags 3 :minimum #xC0000000 :maximum #xFEBFFFFF
                               :length #x3EC00000)))
               (name _PRT (package ,(length prt) ,@prt))
               (device LPC
                 (name _ADR #x001F0000)
                 (device RTC
                   (name _HID (eisaid "PNP0B00"))
                   (name _CRS (resource-template
                     (io :information 1 :minimum #x70 :maximum #x70 :alignment 1 :length 8)
                     (irq-no-flags :mask #x100))))
                 (device KBD
                   (name _HID (eisaid "PNP0303"))
                   (name _STA #xF)
                   (name _CRS (resource-template
                     (io :information 1 :minimum #x60 :maximum #x60 :alignment 1 :length 1)
                     (io :information 1 :minimum #x64 :maximum #x64 :alignment 1 :length 1)
                     (irq-no-flags :mask #x2))))
                 (device MOU
                   (name _HID (eisaid "PNP0F13"))
                   (name _STA #xF)
                   (name _CRS (resource-template (irq-no-flags :mask #x1000))))
                 (device COM1
                   (name _HID (eisaid "PNP0501"))
                   (name _UID 1)
                   (name _STA #xF)
                   (name _CRS (resource-template
                     (io :information 1 :minimum #x3F8 :maximum #x3F8 :alignment 0 :length 8)
                     (irq-no-flags :mask #x10)))))
               (device HPET
                 (name _HID (eisaid "PNP0103"))
                 (name _UID 0)
                 (name _STA #xF)
                 (name _CRS (resource-template (memory32-fixed :information 0 :base #xFED00000 :length #x400))))))
           (name \\_S5 (package 4 0 0 0 0)))
         (fadt :rev 3 :length 244
           :firmware-ctrl (ref "FACS") :dsdt (ref "DSDT")
           :sci-int 9 :smi-cmd #xB2 :acpi-enable #xF1 :acpi-disable #xF0
           :pm1a-evt-blk #x600 :pm1a-cnt-blk #x604 :pm-tmr-blk #x608 :gpe0-blk #x620
           :pm1-evt-len 4 :pm1-cnt-len 2 :pm-tmr-len 4 :gpe0-blk-len 16
           :century #x32 :flags #x84A5
           :reset-reg (gas system-io 8 0 0 #xCF9) :reset-value 6)
         (madt :local-apic-address #xFEE00000 :flags 1
           (local-apic :processor-uid 0 :apic-id 0 :flags 1)
           (io-apic :io-apic-id 0 :address #xFEC00000 :gsi-base 0)
           (interrupt-override :bus 0 :source 0 :gsi 2 :flags 0)
           (interrupt-override :bus 0 :source 9 :gsi 9 :flags #xD)
           (local-apic-nmi :processor-uid #xFF :flags 0 :lint 1))
         (hpet :event-timer-block-id #x8086A201 :base-address (gas system-memory 0 0 0 #xFED00000))
         (mcfg (mcfg-allocation :base-address #xB0000000 :segment 0 :start-bus 0 :end-bus #xFF))
         (waet :emulated-device-flags 2)
         (rsdt)))))

(define-q35-acpi)

(defun acpi-items ()
  "the tables, their RSDP and the loader's script as fw_cfg files (FWCFG-ITEMS, after the others); said and left out
   when the form is refused"
  (lib.acpi:aml-reset (stage-alloc #x100000) #x100000)
  (if (= (lib.acpi:form-set (q35-acpi *ram-top*) #x10000) 0)
      (progn
        (fwcfg-add-file *fwcfg* (stage-string "etc/acpi/rsdp") lib.acpi:*set-rsdp* lib.acpi:*set-rsdp-size*)
        (fwcfg-add-file *fwcfg* (stage-string "etc/acpi/tables") lib.acpi:*set-tables* lib.acpi:*set-tables-size*)
        (fwcfg-add-file *fwcfg* (stage-string "etc/table-loader") lib.acpi:*set-loader* lib.acpi:*set-loader-size*)
        (say 1 "q35: ACPI tables " (udec lib.acpi:*set-tables-size*) " bytes"))
      (say 0 "q35: the ACPI tables' form was refused: the firmware has none"))
  nil)
