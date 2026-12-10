;;;; libc-str.lisp - the nn functions of the family libc-str with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook libc-fpclassifyf "__fpclassifyf"
  :family libc-str :ret :i32 :args ((v :f32)))

(defhook libc-atof "atof"
  :family libc-str :ret :f64 :args ((s :addr)))

(defhook libc-bsearch "bsearch"
  :family libc-str :ret :addr :args ((key :addr) (base :addr) (n :u64) (size :u64) (compare :addr)))

(defhook libc-fabs "fabs"
  :family libc-str :ret :f64 :args ((v :f64)))

(defhook libc-frexp "frexp"
  :family libc-str :ret :f64 :args ((v :f64) (e :addr)))

(defhook libc-ldexp "ldexp"
  :family libc-str :ret :f64 :args ((v :f64) (e :i32)))

(defhook libc-modf "modf"
  :family libc-str :ret :f64 :args ((v :f64) (ip :addr)))

(defhook libc-qsort "qsort"
  :family libc-str :ret :void :args ((base :addr) (n :u64) (size :u64) (compare :addr)))

(defhook libc-strtod "strtod"
  :family libc-str :ret :f64 :args ((s :addr) (end :addr)))

(defhook libc-strtof "strtof"
  :family libc-str :ret :f32 :args ((s :addr) (end :addr)))
