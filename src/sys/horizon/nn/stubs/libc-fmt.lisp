;;;; libc-fmt.lisp - the nn functions of the family libc-fmt with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook libc-perror "perror"
  :family libc-fmt :ret :void :args ((s :addr)))

(defhook libc-printf "printf"
  :family libc-fmt :ret :i32 :args ((fmt :addr)))

(defhook libc-putchar "putchar"
  :family libc-fmt :ret :i32 :args ((ch :i32)))

(defhook libc-puts "puts"
  :family libc-fmt :ret :i32 :args ((s :addr)))

(defhook libc-snprintf "snprintf"
  :family libc-fmt :ret :i32 :args ((dst :addr) (size :u64) (fmt :addr)))

(defhook libc-sprintf "sprintf"
  :family libc-fmt :ret :i32 :args ((dst :addr) (fmt :addr)))

(defhook libc-sscanf "sscanf"
  :family libc-fmt :ret :i32 :args ((s :addr) (fmt :addr)))

(defhook libc-vprintf "vprintf"
  :family libc-fmt :ret :i32 :args ((fmt :addr) (ap :addr)))

(defhook libc-vsnprintf "vsnprintf"
  :family libc-fmt :ret :i32 :args ((dst :addr) (size :u64) (fmt :addr) (ap :addr)))

(defhook libc-vsprintf "vsprintf"
  :family libc-fmt :ret :i32 :args ((dst :addr) (fmt :addr) (ap :addr)))

(defhook libc-vsscanf "vsscanf"
  :family libc-fmt :ret :i32 :args ((s :addr) (fmt :addr) (ap :addr)))
