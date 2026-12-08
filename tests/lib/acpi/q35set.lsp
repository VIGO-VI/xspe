;;;; q35set.lsp - a q35-shaped table set: what a machine hands to fw_cfg (README.md of src/lib/acpi).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(acpi-tables
  (facs)
  (definition-block "DSDT" 1 "XSPE" "Q35" 1
    (scope \\_SB
      (device PCI0
        (name _HID (eisaid "PNP0A08"))
        (name _CID (eisaid "PNP0A03"))
        (name _UID 0)
        (name _CRS (resource-template
          (word-bus-number :general-flags #xC :maximum #xFF :length #x100)
          (io :information 1 :minimum #xCF8 :maximum #xCF8 :alignment 1 :length 8)
          (dword-memory :general-flags #xC :type-flags 3 :minimum #xA0000 :maximum #xBFFFF :length #x20000)))
        (device HPET
          (name _HID (eisaid "PNP0103"))
          (name _CRS (resource-template (memory32-fixed :information 0 :base #xFED00000 :length #x400)))))))
  (fadt :rev 3 :length 244
    :firmware-ctrl (ref "FACS") :dsdt (ref "DSDT")
    :sci-int 9 :smi-cmd #xB2 :acpi-enable #xF1 :acpi-disable #xF0
    :pm1a-evt-blk #x600 :pm1a-cnt-blk #x604 :pm-tmr-blk #x608 :gpe0-blk #x620
    :pm1-evt-len 4 :pm1-cnt-len 2 :pm-tmr-len 4 :gpe0-blk-len 16
    :century #x32 :flags #x84A5)
  (madt :local-apic-address #xFEE00000 :flags 1
    (local-apic :processor-uid 0 :apic-id 0 :flags 1)
    (io-apic :io-apic-id 0 :address #xFEC00000 :gsi-base 0)
    (interrupt-override :bus 0 :source 0 :gsi 2 :flags 0)
    (interrupt-override :bus 0 :source 9 :gsi 9 :flags #xD)
    (local-apic-nmi :processor-uid #xFF :flags 0 :lint 1))
  (hpet :event-timer-block-id #x8086A201 :base-address (gas system-memory 0 0 0 #xFED00000))
  (mcfg (mcfg-allocation :base-address #xB0000000 :segment 0 :start-bus 0 :end-bus #xFF))
  (waet :emulated-device-flags 2)
  (rsdt))
