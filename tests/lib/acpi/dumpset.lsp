;;;; dumpset.lsp - tables made to stand for a board's dump (acpi_tools: --acpi-merge, --acpi-tables).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(definition-block "DSDT" 2 "BOARD" "BOARD-01" 7
  (scope \\_SB
    (device PCI0
      (name _HID (eisaid "PNP0A08"))
      (name _UID 0))))
(definition-block "SSDT" 2 "BOARD" "CPUTABLE" 3
  (scope \\_SB
    (device CPU0 (name _HID "ACPI0007") (name _UID 0))))
(madt :oem "BOARD" :oem-table "BOARD-01" :local-apic-address #xFEE00000 :flags 1
  (local-apic :processor-uid 0 :apic-id 0 :flags 1)
  (local-apic :processor-uid 1 :apic-id 2 :flags 1)
  (io-apic :io-apic-id 8 :address #xFEC00000 :gsi-base 0))
(xsdt :oem "BOARD" :entries ())
