;;;; c60.lisp - CDC 60-bit -> CDC 60-bit: the 6600 and the 865 on themselves, the 6600's code on the 865; every covering checked on random state.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
(print-c60-c60 'isa.cdc60::cdc6600 'isa.cdc60::cdc6600 50)
(print-c60-c60 'isa.cdc60::cyber865 'isa.cdc60::cyber865 50)
(print-c60-c60 'isa.cdc60::cdc6600 'isa.cdc60::cyber865 50)
