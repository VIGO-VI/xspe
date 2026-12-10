;;;; libc-wide.lisp - the nn functions of the family libc-wide with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook libc-iswalnum "iswalnum"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswalpha "iswalpha"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswdigit "iswdigit"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswgraph "iswgraph"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswlower "iswlower"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswprint "iswprint"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswspace "iswspace"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswupper "iswupper"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-iswxdigit "iswxdigit"
  :family libc-wide :ret :i32 :args ((wc :u32)))

(defhook libc-towlower "towlower"
  :family libc-wide :ret :u32 :args ((wc :u32)))

(defhook libc-towupper "towupper"
  :family libc-wide :ret :u32 :args ((wc :u32)))

(defhook libc-wcscasecmp "wcscasecmp"
  :family libc-wide :ret :i32 :args ((a :addr) (b :addr)))

(defhook libc-wcscat "wcscat"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr)))

(defhook libc-wcschr "wcschr"
  :family libc-wide :ret :addr :args ((s :addr) (wc :u32)))

(defhook libc-wcscmp "wcscmp"
  :family libc-wide :ret :i32 :args ((a :addr) (b :addr)))

(defhook libc-wcscpy "wcscpy"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr)))

(defhook libc-wcslen "wcslen"
  :family libc-wide :ret :u64 :args ((s :addr)))

(defhook libc-wcsncat "wcsncat"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr) (n :u64)))

(defhook libc-wcsncmp "wcsncmp"
  :family libc-wide :ret :i32 :args ((a :addr) (b :addr) (n :u64)))

(defhook libc-wcsncpy "wcsncpy"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr) (n :u64)))

(defhook libc-wcsnlen "wcsnlen"
  :family libc-wide :ret :u64 :args ((s :addr) (n :u64)))

(defhook libc-wcsrchr "wcsrchr"
  :family libc-wide :ret :addr :args ((s :addr) (wc :u32)))

(defhook libc-wcsstr "wcsstr"
  :family libc-wide :ret :addr :args ((s :addr) (sub :addr)))

(defhook libc-wcstod "wcstod"
  :family libc-wide :ret :f64 :args ((s :addr) (end :addr)))

(defhook libc-wcstof "wcstof"
  :family libc-wide :ret :f32 :args ((s :addr) (end :addr)))

(defhook libc-wcstok "wcstok"
  :family libc-wide :ret :addr :args ((s :addr) (delim :addr) (save :addr)))

(defhook libc-wcstol "wcstol"
  :family libc-wide :ret :i64 :args ((s :addr) (end :addr) (base :i32)))

(defhook libc-wcstoll "wcstoll"
  :family libc-wide :ret :i64 :args ((s :addr) (end :addr) (base :i32)))

(defhook libc-wcstoul "wcstoul"
  :family libc-wide :ret :u64 :args ((s :addr) (end :addr) (base :i32)))

(defhook libc-wcstoull "wcstoull"
  :family libc-wide :ret :u64 :args ((s :addr) (end :addr) (base :i32)))

(defhook libc-wmemchr "wmemchr"
  :family libc-wide :ret :addr :args ((s :addr) (wc :u32) (n :u64)))

(defhook libc-wmemcmp "wmemcmp"
  :family libc-wide :ret :i32 :args ((a :addr) (b :addr) (n :u64)))

(defhook libc-wmemcpy "wmemcpy"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr) (n :u64)))

(defhook libc-wmemmove "wmemmove"
  :family libc-wide :ret :addr :args ((dst :addr) (src :addr) (n :u64)))

(defhook libc-wmemset "wmemset"
  :family libc-wide :ret :addr :args ((dst :addr) (wc :u32) (n :u64)))
