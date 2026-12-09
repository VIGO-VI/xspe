;;;; io.lisp - extended memory as the CP sees it, with none attached: a machine defines these again.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;;   (cdc60-ecs-block cpu write cm ecs n)  copy N words between central
;;;;        memory at relative CM and extended memory at relative ECS
;;;;        (WRITE 1: to ECS); -> 1 done, 0 aborted (the next instruction
;;;;        runs), 2 no extended memory (an error exit, [DTCYBER]
;;;;        cpuEcsTransfer)
;;;;   (cdc60-ecs-word cpu write a v)  one word at relative A: read (-> the
;;;;        word) or write V (-> 0); more than 60 bits when there is no
;;;;        extended memory (an error exit)
;;;;
;;;; A machine with ECS or ESM (the 865's) sets XSPE_CDC60_IO OFF and
;;;; defines them, checking RAE and FLE (the state's rae, fle).

(in-package :isa.cdc60)

(defun cdc60-ecs-block (cpu write cm ecs n)
  (declare (type cdc60 cpu) (type (unsigned-byte 8) write) (type (unsigned-byte 32) cm ecs n)
           (ignore cpu write cm ecs n))
  (the (unsigned-byte 8) 2))

(defun cdc60-ecs-word (cpu write a v)
  (declare (type cdc60 cpu) (type (unsigned-byte 8) write) (type (unsigned-byte 64) a v)
           (ignore cpu write a v))
  (the (unsigned-byte 64) (ash 1 60)))
