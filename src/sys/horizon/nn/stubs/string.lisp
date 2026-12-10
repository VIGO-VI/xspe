;;;; string.lisp - the nn functions of the family string with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook string-find-last-of "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE12find_last_ofEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-find-first-of "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE13find_first_ofEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-find-last-not-of "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE16find_last_not_ofEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-find-first-not-of "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE17find_first_not_ofEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-at "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE2atEm"
  :family string :ret :addr :args ((self :addr) (n :u64)))

(defhook string-at "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE2atEm"
  :family string :ret :addr :args ((self :addr) (n :u64)))

(defhook string-copy-out "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE4copyEPcmm"
  :family string :ret :u64 :args ((self :addr) (dst :addr) (n :u64) (pos :u64)))

(defhook string-find "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE4findEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-find-char "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE4findEcm"
  :family string :ret :u64 :args ((self :addr) (ch :u8) (pos :u64)))

(defhook string-rfind "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE5rfindEPKcmm"
  :family string :ret :u64 :args ((self :addr) (s :addr) (pos :u64) (n :u64)))

(defhook string-rfind-char "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE5rfindEcm"
  :family string :ret :u64 :args ((self :addr) (ch :u8) (pos :u64)))

(defhook string-compare-cstr "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7compareEPKc"
  :family string :ret :i32 :args ((self :addr) (s :addr)))

(defhook string-compare-sub-cstr "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7compareEmmPKc"
  :family string :ret :i32 :args ((self :addr) (pos :u64) (n1 :u64) (s :addr)))

(defhook string-compare-sub "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7compareEmmPKcm"
  :family string :ret :i32 :args ((self :addr) (pos :u64) (n1 :u64) (s :addr) (n2 :u64)))

(defhook string-compare-sub-sub "_ZNKSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7compareEmmRKS5_mm"
  :family string :ret :i32 :args ((self :addr) (pos1 :u64) (n1 :u64) (str :addr) (pos2 :u64) (n2 :u64)))

(defhook string-grow-by-and-replace "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE21__grow_by_and_replaceEmmmmmmPKc"
  :family string :ret :void :args ((self :addr) (old-cap :u64) (delta-cap :u64) (old-size :u64) (n-copy :u64) (n-del :u64) (n-add :u64) (s :addr)))

(defhook string-erase "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE5eraseEmm"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n :u64)))

(defhook string-init "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6__initEPKcm"
  :family string :ret :void :args ((self :addr) (s :addr) (n :u64)))

(defhook string-init-reserve "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6__initEPKcmm"
  :family string :ret :void :args ((self :addr) (s :addr) (n :u64) (reserve :u64)))

(defhook string-init-fill "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6__initEmc"
  :family string :ret :void :args ((self :addr) (n :u64) (ch :u8)))

(defhook string-init-range "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6__initIPKcEENS_9enable_ifIXsr21__is_forward_iteratorIT_EE5valueEvE4typeESA_SA_"
  :family string :ret :void :args ((self :addr) (first :addr) (last :addr)))

(defhook string-init-range "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6__initIPcEENS_9enable_ifIXsr21__is_forward_iteratorIT_EE5valueEvE4typeES9_S9_"
  :family string :ret :void :args ((self :addr) (first :addr) (last :addr)))

(defhook string-append-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6appendEPKc"
  :family string :ret :addr :args ((self :addr) (s :addr)))

(defhook string-append "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6appendEPKcm"
  :family string :ret :addr :args ((self :addr) (s :addr) (n :u64)))

(defhook string-append-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6appendERKS5_mm"
  :family string :ret :addr :args ((self :addr) (str :addr) (pos :u64) (n :u64)))

(defhook string-append-fill "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6appendEmc"
  :family string :ret :addr :args ((self :addr) (n :u64) (ch :u8)))

(defhook string-assign-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6assignEPKc"
  :family string :ret :addr :args ((self :addr) (s :addr)))

(defhook string-assign "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6assignEPKcm"
  :family string :ret :addr :args ((self :addr) (s :addr) (n :u64)))

(defhook string-assign-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6assignERKS5_mm"
  :family string :ret :addr :args ((self :addr) (str :addr) (pos :u64) (n :u64)))

(defhook string-assign-fill "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6assignEmc"
  :family string :ret :addr :args ((self :addr) (n :u64) (ch :u8)))

(defhook string-insert-at "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertENS_11__wrap_iterIPKcEEc"
  :family string :ret :addr :args ((self :addr) (at :addr) (ch :u8)))

(defhook string-insert-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertEmPKc"
  :family string :ret :addr :args ((self :addr) (pos :u64) (s :addr)))

(defhook string-insert "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertEmPKcm"
  :family string :ret :addr :args ((self :addr) (pos :u64) (s :addr) (n :u64)))

(defhook string-insert-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertEmRKS5_mm"
  :family string :ret :addr :args ((self :addr) (pos :u64) (str :addr) (pos2 :u64) (n :u64)))

(defhook string-insert-fill "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertEmmc"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n :u64) (ch :u8)))

(defhook string-insert-range "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6insertIPhEENS_9enable_ifIXaasr21__is_forward_iteratorIT_EE5valuesr38__libcpp_string_gets_noexcept_iteratorIS9_EE5valueENS_11__wrap_iterIPcEEE4typeENSA_IPKcEES9_S9_"
  :family string :ret :addr :args ((self :addr) (at :addr) (first :addr) (last :addr)))

(defhook string-resize "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE6resizeEmc"
  :family string :ret :void :args ((self :addr) (n :u64) (ch :u8)))

(defhook string-replace-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7replaceEmmPKc"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n1 :u64) (s :addr)))

(defhook string-replace "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7replaceEmmPKcm"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n1 :u64) (s :addr) (n2 :u64)))

(defhook string-replace-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7replaceEmmRKS5_mm"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n1 :u64) (str :addr) (pos2 :u64) (n2 :u64)))

(defhook string-replace-fill "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7replaceEmmmc"
  :family string :ret :addr :args ((self :addr) (pos :u64) (n1 :u64) (n2 :u64) (ch :u8)))

(defhook string-reserve "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE7reserveEm"
  :family string :ret :void :args ((self :addr) (n :u64)))

(defhook string-grow-by "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE9__grow_byEmmmmmm"
  :family string :ret :void :args ((self :addr) (old-cap :u64) (delta-cap :u64) (old-size :u64) (n-copy :u64) (n-del :u64) (n-add :u64)))

(defhook string-push-back "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEE9push_backEc"
  :family string :ret :void :args ((self :addr) (ch :u8)))

(defhook string-from-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC1B6v15007IDnEEPKc"
  :family string :ret :void :args ((self :addr) (s :addr)))

(defhook string-from-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC1B7v170006ILi0EEEPKc"
  :family string :ret :void :args ((self :addr) (s :addr)))

(defhook string-from-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC2B6v15007IDnEEPKc"
  :family string :ret :void :args ((self :addr) (s :addr)))

(defhook string-from-cstr "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC2B7v170006ILi0EEEPKc"
  :family string :ret :void :args ((self :addr) (s :addr)))

(defhook string-copy "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC1ERKS5_"
  :family string :ret :void :args ((self :addr) (str :addr)))

(defhook string-copy "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC2ERKS5_"
  :family string :ret :void :args ((self :addr) (str :addr)))

(defhook string-copy-alloc "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC1ERKS5_RKS4_"
  :family string :ret :void :args ((self :addr) (str :addr) (alloc :addr)))

(defhook string-copy-alloc "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC2ERKS5_RKS4_"
  :family string :ret :void :args ((self :addr) (str :addr) (alloc :addr)))

(defhook string-copy-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC1ERKS5_mmRKS4_"
  :family string :ret :void :args ((self :addr) (str :addr) (pos :u64) (n :u64) (alloc :addr)))

(defhook string-copy-sub "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEC2ERKS5_mmRKS4_"
  :family string :ret :void :args ((self :addr) (str :addr) (pos :u64) (n :u64) (alloc :addr)))

(defhook string-drop "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEED1Ev"
  :family string :ret :void :args ((self :addr)))

(defhook string-drop "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEED2Ev"
  :family string :ret :void :args ((self :addr)))

(defhook string-assign-string "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEaSERKS5_"
  :family string :ret :addr :args ((self :addr) (str :addr)))

(defhook string-assign-char "_ZNSt3__112basic_stringIcNS_11char_traitsIcEENS_9allocatorIcEEEaSEc"
  :family string :ret :addr :args ((self :addr) (ch :u8)))
