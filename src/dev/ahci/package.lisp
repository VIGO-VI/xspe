;;;; package.lisp - the DEV.AHCI package: an AHCI SATA host bus adapter, its ports' devices those of src/dev/ata.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(defpackage :dev.ahci
  (:use :cl :core :lib :dev :dev.blk :dev.ata :dev.pci)
  (:export
    #:ahci #:make-ahci #:ahci-reset #:ahci-set-memory #:ahci-set-high-memory #:ahci-set-drive #:ahci-set-disk #:ahci-set-overlay
    #:ahci-read #:ahci-write #:ahci-cfg-read #:ahci-cfg-write #:ahci-line #:ahci-irq #:ahci-abar
    #:ahci-set-source #:ahci-port #:ahci-commands #:+ahci-ports+))
