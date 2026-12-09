;;;; fcheck175.lisp - fcheck.lisp's operands under the Cyber 175's floating point limits (F175 1).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
(in-package :isa.cdc60)
(setq *f175* 1 *seed* 777)
(run-fcheck 300)
