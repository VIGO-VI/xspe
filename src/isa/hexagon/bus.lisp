;;;; bus.lisp - a machine's memory map under Hexagon's loads, stores and fetches (XSPE_HEXAGON_BUS).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Loaded after state.lisp when the build's machine sets XSPE_HEXAGON_BUS
;;;; (src/isa/hexagon/files.cmake): a machine with devices in the physical
;;;; address space (the QCS6490 DSPs' L2VIC and QTimer, src/sys/adsp/dev.lisp)
;;;; routes every access through functions it defines again (core's
;;;; DEFBUSMAP, src/core/bus.lisp), instead of the flat memory of
;;;; src/core/mem.lisp. The accesses reach the bus with the physical
;;;; address, after the TLB (sys.lisp); core's mem and set-mem become
;;;;
;;;;   (hex-bus-read8 pa) .. (hex-bus-read64 pa)     -> the value, little-endian
;;;;   (hex-bus-write8 pa v) .. (hex-bus-write64 pa v)
;;;;
;;;; and a packet's words are read from memory, not the bus (state.lisp
;;;; HEX-FETCH32: no device holds code). The definitions here are the flat
;;;; memory (what a build without the bus has, so the ISA's tests print the
;;;; same with it).
;;;;
;;;; A build without XSPE_HEXAGON_BUS does not load this file: the semantics
;;;; then read the flat memory directly, and pay nothing for the bus.

(in-package :isa.hexagon)

(defbus hex-bus hexagon :order :le :addr-width 32 :sizes (8 16 32 64))
