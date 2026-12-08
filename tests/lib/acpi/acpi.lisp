;;;; acpi.lisp - src/lib/acpi: AML and tables made from forms, read back, written again; a set run as firmware would.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; 1. PkgLength ([ACPI63] 20.2.4): a Buffer of each size about the 1-, 2- and 3-byte limits (63 and 4095
;;;;    bytes of content) written, its encoding's byte count, read back and written again the same (pkglen.lisp
;;;;    has the 4-byte limit, lowered only: ctil --eval takes minutes over a MiB).
;;;; 2. An SSDT made from a form with a parameter: its length, its checksum (the byte sum 0, counted here
;;;;    apart from the library), its AML read back as a form and as ASL, and written again to the same bytes.
;;;; 3. A q35-shaped set (FORM-SET): its script run as firmware runs it ([QEMU-LOADER]): etc/acpi/rsdp put at
;;;;    F0000h and etc/acpi/tables at 100000h of a 1 MiB + 4 KiB image, each pointer and checksum command done by this
;;;;    file's own reading of the command, then the image checked as a memory image (RSDP found, pointers
;;;;    followed, checksums summed).
;;;; The numbers of the golden lines were checked apart (tests.cmake says how).

(in-package :lib.acpi)

;;; ---- 2. an SSDT ------------------------------------------------------------------------------

(define-acpi-form ssdt-form (base)
  (definition-block "SSDT" 2 "XSPE" "SAMPLE" 1
    (external \\_SB.EXTM method-obj 1)
    (scope \\_SB
      (device DEV0
        (name _HID (eisaid "PNP0C02"))
        (name _UID 1)
        (name PKG0 (package 3 1 "two" (package 1 3)))
        (operation-region REG0 system-memory ($ base) #x100)
        (field REG0 (dword-acc no-lock preserve)
          (CTRL 32)
          (:offset 8)
          (STAT 8)
          (:reserved 4)
          (FLAG 4))
        (mutex MUT0 0)
        (event EVT0)
        (method _STA 0
          (return #xF))
        (method WTST (1 serialized)
          (acquire MUT0 #xFFFF)
          (store 0 local0)
          (while (lless local0 arg0)
            (increment local0)
            (if (land (lequal STAT 1) (lnot (lequal FLAG 0)))
              (break)))
          (release MUT0)
          (notify DEV0 #x80)
          (return (call \\_SB.EXTM local0)))
        (name _CRS (resource-template
          (memory32-fixed :information 1 :base ($ base) :length #x100)
          (irq-no-flags :mask #x100)
          (interrupt :flags #x9 :interrupts (#x22))
          (qword-memory :general-flags #xC :type-flags 1 :minimum #x800000000 :maximum #x8FFFFFFFF
                        :length #x100000000)
          (i2c-serial-bus :general-flags 2 :type-flags 0 :speed 400000 :address #x50
                          :source "\\_SB.I2C0")))
        (method GCRS (0 serialized)
          (create-dword-field _CRS 4 BAS0)
          (store ($ base) BAS0)
          (return _CRS))))))

(defun t-ssdt ()
  (let* ((out (stage-alloc 4096)) (again (stage-alloc 4096)) (top (ssdt-form #xFED40000)))
    (declare (type u32 out again top))
    (ao-begin out 4096)
    (let* ((ea (form-table (sx-first top))) (len (if (= ea 0) 0 (le-read (+ ea 4) 4))))
      (declare (type u32 ea len))
      (host-write-string "ssdt: ") (host-write-dec len) (host-write-string " bytes, sum ")
      (host-write-dec (t-sum ea len)) (host-write-string ", form errors ") (host-write-dec *form-bad*)
      (host-newline)
      (when (> len 36)
        (acpi-print-lisp ea len)
        (host-newline)
        (let ((root (aml-decode (+ ea 36) (- len 36))))
          (declare (type u32 root))
          (aml-print-asl root ea)
          (ao-begin again 4096)
          (aml-encode root)
          (host-write-string (if (and (= *aml-bad* 0) (= (- *ao-pos* again) (- len 36))
                                      (t-same again (+ ea 36) (- len 36)))
                                 "ssdt: written again the same" "ssdt: written again DIFFERENT"))
          (host-newline)))))
  nil)

;;; ---- 3. a q35-shaped set, run as firmware ------------------------------------------------------------

(define-acpi-form q35-form (hpet)
  (acpi-tables
    (facs)
    (definition-block "DSDT" 1 "XSPE" "Q35" 1
      (scope \\_SB
        (device PCI0
          (name _HID (eisaid "PNP0A08"))
          (name _CID (eisaid "PNP0A03"))
          (name _UID 0))
        (device HPET
          (name _HID (eisaid "PNP0103"))
          (name _CRS (resource-template (memory32-fixed :information 0 :base ($ hpet) :length #x400))))))
    (fadt :rev 3 :length 244 :firmware-ctrl (ref "FACS") :dsdt (ref "DSDT") :sci-int 9 :smi-cmd #xB2
          :acpi-enable #xF1 :acpi-disable #xF0 :pm1a-evt-blk #x600 :pm1a-cnt-blk #x604 :pm-tmr-blk #x608
          :pm1-evt-len 4 :pm1-cnt-len 2 :pm-tmr-len 4 :flags #x84A5)
    (madt :local-apic-address #xFEE00000 :flags 1
      (local-apic :processor-uid 0 :apic-id 0 :flags 1)
      (io-apic :io-apic-id 0 :address #xFEC00000 :gsi-base 0)
      (interrupt-override :bus 0 :source 0 :gsi 2 :flags 0)
      (local-apic-nmi :processor-uid #xFF :flags 0 :lint 1))
    (hpet :event-timer-block-id #x8086A201 :base-address (gas system-memory 0 0 0 ($ hpet)))
    (mcfg (mcfg-allocation :base-address #xB0000000 :segment 0 :start-bus 0 :end-bus #xFF))
    (waet :emulated-device-flags 2)
    (rsdt)))

(defun t-file-at (img e)
  "the image address of the file a command names at E (its 56-byte name): etc/acpi/rsdp at F0000h, the rest
   (etc/acpi/tables) at 100000h"
  (declare (type u32 img e))
  (if (= (mem-read 8 (+ e 9)) 114) (+ img #xF0000) (+ img #x100000)))

(defun t-run-script (img)
  "the set's script on the 2 MiB image at IMG, as this file reads the commands"
  (declare (type u32 img))
  (dotimes (k (floor *set-loader-size* 128))
    (let* ((e (+ *set-loader* (* k 128))) (cmd (le-read e 4)))
      (declare (type u32 e cmd))
      (host-write-string "  ")
      (case cmd
        (1 (host-write-string "allocate ") (put-chars (+ e 4) (if (= (mem-read 8 (+ e 13)) 114) 13 15))
           (host-write-string " align ") (host-write-dec (le-read (+ e 60) 4))
           (host-write-string (if (= (mem-read 8 (+ e 64)) 2) " fseg" " high"))
           (let ((at (t-file-at img (+ e 4))) (from (if (= (mem-read 8 (+ e 13)) 114) *set-rsdp* *set-tables*))
                 (n (if (= (mem-read 8 (+ e 13)) 114) *set-rsdp-size* *set-tables-size*)))
             (declare (type u32 at from n))
             (dotimes (j n) (mem-write 8 (+ at j) (mem-read 8 (+ from j))))))
        (2 (let* ((dest (t-file-at img (+ e 4))) (src (- (t-file-at img (+ e 60)) img))
                  (off (le-read (+ e 116) 4)) (size (mem-read 8 (+ e 120))))
             (declare (type u32 dest src off size))
             (host-write-string "add-pointer at ") (put-hex off) (host-write-string " size ") (host-write-dec size)
             (le-write (+ dest off) size (+ (le-read (+ dest off) size) src))))
        (3 (let* ((f (t-file-at img (+ e 4))) (off (le-read (+ e 60) 4)) (start (le-read (+ e 64) 4))
                  (n (le-read (+ e 68) 4)))
             (declare (type u32 f off start n))
             (host-write-string "add-checksum at ") (put-hex off) (host-write-string " over ") (put-hex start)
             (host-write-string "+") (put-hex n)
             (mem-write 8 (+ f off) (logand (- (mem-read 8 (+ f off)) (t-sum (+ f start) n)) 255))))
        (t (host-write-string "command ") (host-write-dec cmd)))
      (host-newline)))
  nil)

(defun t-q35 ()
  (let ((top (q35-form #xFED00000)) (img (stage-alloc #x101000)))
    (declare (type u32 top img))
    ;; the RSDP's search range and the tables' page: the rest of the image is not read
    (loop for k from #xE0000 below #x101000 do (mem-write 8 (+ img k) 0))
    (if (< (form-set top #x10000) 0)
        (progn (host-write-string "q35: the set failed") (host-newline))
        (progn
          (host-write-string "q35: tables ") (host-write-dec *set-tables-size*) (host-write-string " bytes, rsdp ")
          (host-write-dec *set-rsdp-size*) (host-write-string ", script ") (host-write-dec (floor *set-loader-size* 128))
          (host-write-string " commands") (host-newline)
          (t-run-script img)
          (setq *in-count* 0)
          (acpi-input-load img #x101000)
          (host-write-string "q35: the image's tables") (host-newline)
          (acpi-check-tables)
          (dotimes (k *in-count*)
            (host-write-string "  ") (put-hex (aref *in-addr* k)) (host-write-char 32)
            (put-chars (in-table-ea k) (if (= k 0) 8 4)) (host-newline))
          ;; a byte of the HPET changed: its checksum is found wrong
          (let ((h (+ img #x100000 (- (set-find (sig "HPET")) *set-tables*))))
            (declare (type u32 h))
            (mem-write 8 (+ h 40) (logxor (mem-read 8 (+ h 40)) 1))
            (host-write-string "q35: one HPET byte changed") (host-newline)
            (acpi-check-tables)))))
  nil)

(define-entry main "main" ()
  (aml-reset (stage-alloc #x400000) #x400000)
  (t-pkglength 1) (t-pkglength 60) (t-pkglength 61) (t-pkglength 4090) (t-pkglength 4091)
  (t-ssdt)
  (t-q35))

#-ctil (main)
