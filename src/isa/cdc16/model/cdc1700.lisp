;;;; cdc1700.lisp - the CDC 1700 (the 1704 processor): 32768 words of 16 bits, the basic instruction set.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.cdc16)

(defcdc16 cdc1700
  :doc "CDC 1700 / 1704: A, Q, the mask M, 16-bit one's complement, storage to 32768 words"
  :mwords 32768)
