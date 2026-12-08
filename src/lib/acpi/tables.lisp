;;;; tables.lisp - the system description tables' layouts: the header, RSDP, FADT, FACS, MADT, HPET, MCFG, SRAT, ...
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Offsets and widths from [ACPI63] chapter 5.2 (sections named at each layout); the HPET's from [HPET10A] 3.2.4,
;;;; the MCFG's from [PCIFW30] 4.1.2, WAET's from [WAET10], SPCR's from [SPCR], DBG2's from [DBG2]. Keys are the
;;;; specifications' field names in lower case, words joined by `-'.

(in-package :lib.acpi)

;;; ---- the common header ([ACPI63] 5.2.6, Table 5-28) -----------------------------------------

(defconstant +hdr-size+ 36)

(defun put-header (ea)
  "the header's fields of the table at EA, after its head symbol: :rev :oem :oem-table :oem-rev :creator :creator-rev"
  (declare (type u32 ea))
  (host-write-string " :rev ") (host-write-dec (mem-read 8 (+ ea 8)))
  (host-write-string " :oem ") (put-sig (le-read (+ ea 10) 6) 6)
  (host-write-string " :oem-table ") (put-sig (le-read (+ ea 16) 8) 8)
  (host-write-string " :oem-rev ") (put-hex (le-read (+ ea 24) 4))
  (host-write-string " :creator ") (put-sig (le-read (+ ea 28) 4) 4)
  (host-write-string " :creator-rev ") (put-hex (le-read (+ ea 32) 4))
  nil)

;;; ---- RSDP ([ACPI63] 5.2.5.3, Table 5-27): no common header; 20 bytes in revision 0, 36 from 2 ---------------

(define-acpi-layout rsdp (:hdr 0 :desc "Root System Description Pointer")
  (signature 0 8 :text)
  (checksum 8 1)
  (oem-id 9 6 :text)
  (revision 15 1)
  (rsdt-address 16 4 :ptr)
  (length 20 4)
  (xsdt-address 24 8 :ptr)
  (extended-checksum 32 1)
  (reserved 33 3 :res))

;;; ---- RSDT and XSDT ([ACPI63] 5.2.7, 5.2.8): the header, then 4- or 8-byte addresses -------------------

(define-acpi-layout rsdt (:sig "RSDT" :hdr 36 :desc "Root System Description Table"))
(define-acpi-layout xsdt (:sig "XSDT" :hdr 36 :desc "Extended System Description Table"))

;;; ---- FADT ([ACPI63] 5.2.9, Table 5-33): signature FACP, 276 bytes in revision 6 ---------------------------

(define-acpi-layout fadt (:sig "FACP" :hdr 36 :desc "Fixed ACPI Description Table")
  (firmware-ctrl 36 4 :ptr)
  (dsdt 40 4 :ptr)
  (reserved 44 1 :res)                  ; INT_MODEL in ACPI 1.0
  (preferred-pm-profile 45 1)
  (sci-int 46 2)
  (smi-cmd 48 4)
  (acpi-enable 52 1)
  (acpi-disable 53 1)
  (s4bios-req 54 1)
  (pstate-cnt 55 1)
  (pm1a-evt-blk 56 4)
  (pm1b-evt-blk 60 4)
  (pm1a-cnt-blk 64 4)
  (pm1b-cnt-blk 68 4)
  (pm2-cnt-blk 72 4)
  (pm-tmr-blk 76 4)
  (gpe0-blk 80 4)
  (gpe1-blk 84 4)
  (pm1-evt-len 88 1)
  (pm1-cnt-len 89 1)
  (pm2-cnt-len 90 1)
  (pm-tmr-len 91 1)
  (gpe0-blk-len 92 1)
  (gpe1-blk-len 93 1)
  (gpe1-base 94 1)
  (cst-cnt 95 1)
  (p-lvl2-lat 96 2)
  (p-lvl3-lat 98 2)
  (flush-size 100 2)
  (flush-stride 102 2)
  (duty-offset 104 1)
  (duty-width 105 1)
  (day-alrm 106 1)
  (mon-alrm 107 1)
  (century 108 1)
  (iapc-boot-arch 109 2)
  (reserved2 111 1 :res)
  (flags 112 4)
  (reset-reg 116 12 :gas)
  (reset-value 128 1)
  (arm-boot-arch 129 2)
  (minor-version 131 1)
  (x-firmware-ctrl 132 8 :ptr)
  (x-dsdt 140 8 :ptr)
  (x-pm1a-evt-blk 148 12 :gas)
  (x-pm1b-evt-blk 160 12 :gas)
  (x-pm1a-cnt-blk 172 12 :gas)
  (x-pm1b-cnt-blk 184 12 :gas)
  (x-pm2-cnt-blk 196 12 :gas)
  (x-pm-tmr-blk 208 12 :gas)
  (x-gpe0-blk 220 12 :gas)
  (x-gpe1-blk 232 12 :gas)
  (sleep-control-reg 244 12 :gas)
  (sleep-status-reg 256 12 :gas)
  (hypervisor-vendor-identity 268 8))

;;; ---- FACS ([ACPI63] 5.2.10, Table 5-37): no checksum, 64 bytes, 64-byte aligned ------------------------

(define-acpi-layout facs (:sig "FACS" :hdr 8 :desc "Firmware ACPI Control Structure")
  (hardware-signature 8 4)
  (firmware-waking-vector 12 4)
  (global-lock 16 4)
  (flags 20 4)
  (x-firmware-waking-vector 24 8)
  (version 32 1)
  (reserved 33 3 :res)
  (ospm-flags 36 4)
  (reserved2 40 24 :res))

;;; ---- DSDT and SSDT ([ACPI63] 5.2.11): the header, then AML ---------------------------------------------

(define-acpi-layout dsdt (:sig "DSDT" :hdr 36 :desc "Differentiated System Description Table"))
(define-acpi-layout ssdt (:sig "SSDT" :hdr 36 :desc "Secondary System Description Table"))

;;; ---- MADT ([ACPI63] 5.2.12, Table 5-43): signature APIC, then interrupt controller structures ------------

(define-acpi-layout madt (:sig "APIC" :hdr 36 :desc "Multiple APIC Description Table")
  (local-apic-address 36 4)
  (flags 40 4))

;; each structure: Type (byte 0) and Length (byte 1), then its fields ([ACPI63] Table 5-45)
(define-acpi-layout local-apic (:parent madt :type 0 :hdr 2 :desc "Processor Local APIC, 5.2.12.2")
  (processor-uid 2 1)
  (apic-id 3 1)
  (flags 4 4))

(define-acpi-layout io-apic (:parent madt :type 1 :hdr 2 :desc "I/O APIC, 5.2.12.3")
  (io-apic-id 2 1)
  (reserved 3 1 :res)
  (address 4 4)
  (gsi-base 8 4))

(define-acpi-layout interrupt-override (:parent madt :type 2 :hdr 2 :desc "Interrupt Source Override, 5.2.12.5")
  (bus 2 1)
  (source 3 1)
  (gsi 4 4)
  (flags 8 2))

(define-acpi-layout nmi-source (:parent madt :type 3 :hdr 2 :desc "NMI Source, 5.2.12.6")
  (flags 2 2)
  (gsi 4 4))

(define-acpi-layout local-apic-nmi (:parent madt :type 4 :hdr 2 :desc "Local APIC NMI, 5.2.12.7")
  (processor-uid 2 1)
  (flags 3 2)
  (lint 5 1))

(define-acpi-layout local-apic-override (:parent madt :type 5 :hdr 2 :desc "Local APIC Address Override, 5.2.12.8")
  (reserved 2 2 :res)
  (address 4 8))

(define-acpi-layout local-x2apic (:parent madt :type 9 :hdr 2 :desc "Processor Local x2APIC, 5.2.12.12")
  (reserved 2 2 :res)
  (x2apic-id 4 4)
  (flags 8 4)
  (processor-uid 12 4))

(define-acpi-layout local-x2apic-nmi (:parent madt :type 10 :hdr 2 :desc "Local x2APIC NMI, 5.2.12.13")
  (flags 2 2)
  (processor-uid 4 4)
  (lint 8 1)
  (reserved 9 3 :res))

(define-acpi-layout gicc (:parent madt :type 11 :hdr 2 :desc "GIC CPU Interface, 5.2.12.14 (80 bytes in 6.3; 82 with TRBE)")
  (reserved 2 2 :res)
  (cpu-interface-number 4 4)
  (processor-uid 8 4)
  (flags 12 4)
  (parking-protocol-version 16 4)
  (performance-interrupt-gsiv 20 4)
  (parked-address 24 8)
  (physical-base-address 32 8)
  (gicv 40 8)
  (gich 48 8)
  (vgic-maintenance-interrupt 56 4)
  (gicr-base-address 60 8)
  (mpidr 68 8)
  (power-efficiency-class 76 1)
  (reserved2 77 1 :res)
  (spe-overflow-interrupt 78 2)
  (trbe-interrupt 80 2))    ; 6.5's: [ACPI65] *unverified*, iasl 20250807's template has it

(define-acpi-layout gicd (:parent madt :type 12 :hdr 2 :desc "GIC Distributor, 5.2.12.15")
  (reserved 2 2 :res)
  (gic-id 4 4)
  (physical-base-address 8 8)
  (system-vector-base 16 4)
  (gic-version 20 1)
  (reserved2 21 3 :res))

(define-acpi-layout gic-msi-frame (:parent madt :type 13 :hdr 2 :desc "GIC MSI Frame, 5.2.12.16")
  (reserved 2 2 :res)
  (msi-frame-id 4 4)
  (physical-base-address 8 8)
  (flags 16 4)
  (spi-count 20 2)
  (spi-base 22 2))

(define-acpi-layout gicr (:parent madt :type 14 :hdr 2 :desc "GIC Redistributor, 5.2.12.17")
  (reserved 2 2 :res)
  (discovery-range-base-address 4 8)
  (discovery-range-length 12 4))

(define-acpi-layout gic-its (:parent madt :type 15 :hdr 2 :desc "GIC Interrupt Translation Service, 5.2.12.18")
  (reserved 2 2 :res)
  (gic-its-id 4 4)
  (physical-base-address 8 8)
  (reserved2 16 4 :res))

(define-acpi-layout mp-wakeup (:parent madt :type 16 :hdr 2 :desc "Multiprocessor Wakeup, [ACPI65] 5.2.12.19, unverified")
  (mailbox-version 2 2)
  (reserved 4 4 :res)
  (mailbox-address 8 8))

;;; ---- HPET ([HPET10A] 3.2.4, Table 3): 56 bytes ----------------------------------------------------------

(define-acpi-layout hpet (:sig "HPET" :hdr 36 :desc "IA-PC High Precision Event Timer Table")
  (event-timer-block-id 36 4)
  (base-address 40 12 :gas)
  (hpet-number 52 1)
  (minimum-clock-tick 53 2)
  (page-protection 55 1))

;;; ---- MCFG ([PCIFW30] 4.1.2, Tables 4-2 and 4-3): 8 reserved bytes, then 16-byte allocations ------------

(define-acpi-layout mcfg (:sig "MCFG" :hdr 36 :desc "PCI Express memory mapped configuration space")
  (reserved 36 8 :res))

(define-acpi-layout mcfg-allocation (:parent mcfg :hdr 0 :desc "Configuration Space Base Address Allocation")
  (base-address 0 8)
  (segment 8 2)
  (start-bus 10 1)
  (end-bus 11 1)
  (reserved 12 4 :res))

;;; ---- SRAT ([ACPI63] 5.2.16, Table 5-69): 12 reserved bytes (the first 4 hold 1), then affinity structures

(define-acpi-layout srat (:sig "SRAT" :hdr 36 :desc "System Resource Affinity Table")
  (table-revision 36 4)
  (reserved 40 8 :res))

(define-acpi-layout cpu-affinity (:parent srat :type 0 :hdr 2 :desc "Processor Local APIC/SAPIC Affinity, 5.2.16.1")
  (proximity-domain-lo 2 1)
  (apic-id 3 1)
  (flags 4 4)
  (local-sapic-eid 8 1)
  (proximity-domain-hi 9 3)
  (clock-domain 12 4))

(define-acpi-layout memory-affinity (:parent srat :type 1 :hdr 2 :desc "Memory Affinity, 5.2.16.2")
  (proximity-domain 2 4)
  (reserved 6 2 :res)
  (base-address 8 8)
  (length 16 8)
  (reserved2 24 4 :res)
  (flags 28 4)
  (reserved3 32 8 :res))

(define-acpi-layout x2apic-affinity (:parent srat :type 2 :hdr 2 :desc "Processor Local x2APIC Affinity, 5.2.16.3")
  (reserved 2 2 :res)
  (proximity-domain 4 4)
  (x2apic-id 8 4)
  (flags 12 4)
  (clock-domain 16 4)
  (reserved2 20 4 :res))

(define-acpi-layout gicc-affinity (:parent srat :type 3 :hdr 2 :desc "GICC Affinity, 5.2.16.4")
  (proximity-domain 2 4)
  (processor-uid 6 4)
  (flags 10 4)
  (clock-domain 14 4))

(define-acpi-layout its-affinity (:parent srat :type 4 :hdr 2 :desc "GIC ITS Affinity, 5.2.16.5")
  (proximity-domain 2 4)
  (reserved 6 2 :res)
  (its-id 8 4))

(define-acpi-layout initiator-affinity (:parent srat :type 5 :hdr 2 :desc "Generic Initiator Affinity, 5.2.16.6")
  (reserved 2 1 :res)
  (device-handle-type 3 1)
  (proximity-domain 4 4)
  (device-handle 8 8)
  (device-handle2 16 8)
  (flags 24 4)
  (reserved2 28 4 :res))

;;; ---- SLIT ([ACPI63] 5.2.17, Table 5-82): the count of localities, then the N x N distances ------------

(define-acpi-layout slit (:sig "SLIT" :hdr 36 :desc "System Locality Information Table")
  (localities 36 8))

;;; ---- WAET ([WAET10]): 40 bytes ------------------------------------------------------------------------

(define-acpi-layout waet (:sig "WAET" :hdr 36 :desc "Windows ACPI Emulated Devices Table")
  (emulated-device-flags 36 4))

;;; ---- BGRT ([ACPI63] 5.2.22, Table 5-107): 56 bytes --------------------------------------------------

(define-acpi-layout bgrt (:sig "BGRT" :hdr 36 :desc "Boot Graphics Resource Table")
  (version 36 2)
  (status 38 1)
  (image-type 39 1)
  (image-address 40 8)
  (image-offset-x 48 4)
  (image-offset-y 52 4))

;;; ---- SPCR ([SPCR], revision 2: 80 bytes) ------------------------------------------------------------

(define-acpi-layout spcr (:sig "SPCR" :hdr 36 :desc "Serial Port Console Redirection Table")
  (interface-type 36 1)
  (reserved 37 3 :res)
  (base-address 40 12 :gas)
  (interrupt-type 52 1)
  (irq 53 1)
  (gsi 54 4)
  (baud-rate 58 1)
  (parity 59 1)
  (stop-bits 60 1)
  (flow-control 61 1)
  (terminal-type 62 1)
  (language 63 1)
  (pci-device-id 64 2)
  (pci-vendor-id 66 2)
  (pci-bus 68 1)
  (pci-device 69 1)
  (pci-function 70 1)
  (pci-flags 71 4)
  (pci-segment 75 1)
  (uart-clock-frequency 76 4))

;;; ---- DBG2 ([DBG2] Tables 1-3): offset and count of the device information structures --------------

(define-acpi-layout dbg2 (:sig "DBG2" :hdr 36 :desc "Debug Port Table 2")
  (info-offset 36 4)
  (info-count 40 4))

;; a Debug Device Information structure's fixed part ([DBG2] Table 3); the arrays it points to follow it
(define-acpi-layout dbg2-device (:parent dbg2 :hdr 0 :desc "Debug Device Information")
  (revision 0 1)
  (length 1 2)
  (register-count 3 1)
  (namespace-length 4 2)
  (namespace-offset 6 2)
  (oem-data-length 8 2)
  (oem-data-offset 10 2)
  (port-type 12 2)
  (port-subtype 14 2)
  (reserved 16 2 :res)
  (bar-offset 18 2)
  (size-offset 20 2))

;;; ---- from a signature, a type or a name to a layout (res.lisp, the last layouts' file, makes them) ------

(defmacro define-acpi-dispatch ()
  (let ((ls *acpi-layouts*))
    (flet ((fn (l suffix) (intern (format nil "~A-~A" (symbol-name (car l)) suffix)))
           (pos (name) (position name ls :key #'car))
           (g (l k) (getf (cdr l) k)))
      `(progn
         (defconstant +layout-count+ ,(length ls))
         ,@(loop for l in ls for i from 0
                 collect `(defconstant ,(intern (format nil "+L-~A+" (symbol-name (car l)))) ,i))
         (defun acpi-layout-of-sig (s)
           "the layout of the table whose signature is S (the u32 of its four bytes), or -1"
           (declare (type u64 s))
           (case s
             ,@(loop for l in ls for i from 0 when (g l :sig) collect `(,(ascii-value (g l :sig)) ,i))
             (t -1)))
         (defun acpi-layout-sig (id)
           (declare (type u32 id))
           (case id
             ,@(loop for l in ls for i from 0 when (g l :sig) collect `(,i ,(ascii-value (g l :sig))))
             (t 0)))
         (defun acpi-layout-size (id)
           "the bytes up to the end of its last field (its header's included)"
           (declare (type u32 id))
           (case id ,@(loop for l in ls for i from 0 collect `(,i ,(g l :size))) (t 0)))
         (defun acpi-layout-hdr (id)
           (declare (type u32 id))
           (case id ,@(loop for l in ls for i from 0 collect `(,i ,(g l :hdr))) (t 0)))
         (defun acpi-layout-type (id)
           "a subtable's type byte, or -1"
           (declare (type u32 id))
           (case id ,@(loop for l in ls for i from 0 when (g l :type) collect `(,i ,(g l :type))) (t -1)))
         (defun acpi-layout-parent (id)
           (declare (type u32 id))
           (case id ,@(loop for l in ls for i from 0 when (g l :parent) collect `(,i ,(pos (g l :parent))))
                 (t -1)))
         (defun acpi-sub-of-type (parent type)
           "the layout of PARENT's subtable of type TYPE, or -1"
           (declare (type u32 parent type))
           (cond ,@(loop for l in ls for i from 0 when (and (g l :parent) (g l :type))
                         collect `((and (= parent ,(pos (g l :parent))) (= type ,(g l :type))) ,i))
                 (t -1)))
         (defun acpi-layout-of-name (ea len)
           "the layout whose name is the symbol of LEN upper-case bytes at EA, or -1"
           (declare (type u32 ea len))
           (cond ,@(loop for l in ls for i from 0
                         collect `((tok= ea len ,(symbol-name (car l))) ,i))
                 (t -1)))
         (defun put-layout-name (id)
           (declare (type u32 id))
           (case id ,@(loop for l in ls for i from 0
                            collect `(,i (host-write-string ,(format nil "~(~A~)" (symbol-name (car l))))))
                 (t nil))
           nil)
         (defun acpi-layout-print (id ea len indent)
           (declare (type u32 id ea len indent))
           (case id ,@(loop for l in ls for i from 0 collect `(,i (,(fn l "PRINT") ea len indent))) (t nil))
           nil)
         (defun acpi-layout-field (id ea len)
           (declare (type u32 id ea len))
           (case id ,@(loop for l in ls for i from 0 collect `(,i (,(fn l "FIELD") ea len))) (t -1)))
         (defun acpi-layout-put (id base index sx)
           (declare (type u32 id base index sx))
           (case id ,@(loop for l in ls for i from 0 collect `(,i (,(fn l "PUT") base index sx))) (t -1)))))))
