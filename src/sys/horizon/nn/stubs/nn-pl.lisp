;;;; nn-pl.lisp - the nn functions of the family nn-pl with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook nnpl-get-shared-font "_ZN2nn2pl13GetSharedFontEPiPNS0_14SharedFontDataEiNS_8settings12LanguageCodeE"
  :family nn-pl :ret :bool :args ((count :addr) (data :addr) (max :i32) (language :u64)))

(defhook nnpl-get-shared-font-size "_ZN2nn2pl17GetSharedFontSizeENS0_14SharedFontTypeE"
  :family nn-pl :ret :usize :args ((type :i32))
  :a32 1)

(defhook nnpl-get-shared-font-address "_ZN2nn2pl20GetSharedFontAddressENS0_14SharedFontTypeE"
  :family nn-pl :ret :addr :args ((type :i32))
  :a32 1)

(defhook nnpl-request-shared-font-load "_ZN2nn2pl21RequestSharedFontLoadENS0_14SharedFontTypeE"
  :family nn-pl :ret :void :args ((type :i32))
  :a32 1)

(defhook nnpl-get-shared-font-load-state "_ZN2nn2pl22GetSharedFontLoadStateENS0_14SharedFontTypeE"
  :family nn-pl :ret :i32 :args ((type :i32))
  :a32 1)

(defhook nnpl-get-shared-font-in-order-of-priority "_ZN2nn2pl30GetSharedFontInOrderOfPriorityEPiPNS0_14SharedFontTypeEPPKvPmiNS_8settings12LanguageCodeE"
  :family nn-pl :ret :bool :args ((count :addr) (types :addr) (addresses :addr) (sizes :addr) (max :i32) (language :u64)))

(defhook nnpl-get-shared-font-in-order-of-priority-for-system "_ZN2nn2pl39GetSharedFontInOrderOfPriorityForSystemEPiPNS0_23SharedFontTypeForSystemEPPKvPmiNS_8settings12LanguageCodeE"
  :family nn-pl :ret :bool :args ((count :addr) (types :addr) (addresses :addr) (sizes :addr) (max :i32) (language :u64)))
