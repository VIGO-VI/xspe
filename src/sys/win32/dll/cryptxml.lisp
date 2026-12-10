;;;; cryptxml.lisp - cryptxml.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/cryptxml/cryptxml.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "cryptxml.dll" :path "C:\\Windows\\System32\\cryptxml.dll")

;;; STUBS (tools/winspec): 19. A stub says its name at its first call and returns 0.
(defwin32-stub "CryptXmlAddObject")
(defwin32-stdcall "CryptXmlClose" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "CryptXmlCreateReference")
(defwin32-stub "CryptXmlDigestReference")
(defwin32-stub "CryptXmlEncode")
(defwin32-stub "CryptXmlEnumAlgorithmInfo")
(defwin32-stub "CryptXmlFindAlgorithmInfo")
(defwin32-stub "CryptXmlGetAlgorithmInfo")
(defwin32-stdcall "CryptXmlGetDocContext" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "CryptXmlGetReference")
(defwin32-stdcall "CryptXmlGetSignature" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stdcall "CryptXmlGetStatus" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "CryptXmlGetTransforms")
(defwin32-stub "CryptXmlImportPublicKey")
(defwin32-stdcall "CryptXmlOpenToDecode" :ret :u64 :args ((ptr1 :addr) (long2 :i64) (ptr3 :addr) (long4 :i64) (ptr5 :addr) (ptr6 :addr)))
(defwin32-stub "CryptXmlOpenToEncode")
(defwin32-stub "CryptXmlSetHMACSecret")
(defwin32-stub "CryptXmlSign")
(defwin32-stdcall "CryptXmlVerifySignature" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64)))
