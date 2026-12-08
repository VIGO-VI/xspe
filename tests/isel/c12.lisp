;;;; c12.lisp - CDC 12-bit -> CDC 12-bit: each model on itself, the 160 on the 160-A and on the 6000's PP; every covering checked on random state.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isel)
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::cdc160 50)
(print-c12-c12 'isa.cdc12::cdc160a 'isa.cdc12::cdc160a 50)
(print-c12-c12 'isa.cdc12::pp6000 'isa.cdc12::pp6000 50)
(print-c12-c12 'isa.cdc12::pp170 'isa.cdc12::pp170 50)
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::cdc160a 50)
(print-c12-c12 'isa.cdc12::cdc160 'isa.cdc12::pp6000 50)
