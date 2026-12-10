;;;; xmem.lisp - XMem: the title's allocator and its hooks (xgameruntime.dll, xmem.dll).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Facts from [BLACKWALL] (xgameruntime_abi.h, docs/ARCHITECTURE.md; the
;;;; behaviour as its xgameruntime shim gives it):
;;;; - XMemAllocDefault(size, attributes): zeroed memory, a size of 0 taken as
;;;;   16; XMemFreeDefault(address, attributes) gives it back.
;;;; - XMemAlloc and XMemFree call the title's hooks when it set them
;;;;   (XMemSetAllocationHooks), else the defaults.
;;;; - XMemSetAllocationHooks(alloc, free): both or neither, else
;;;;   E_INVALIDARG (80070057h); S_OK. XMemGetAllocationHooks(&alloc, &free):
;;;;   E_POINTER (80004003h) for a null pointer; the hooks set, else the
;;;;   defaults' addresses.
;;;;
;;;; The default allocator here: the heap +HEAP-BASE+ to +HEAP-END+
;;;; (layout.lisp), each block 16-byte aligned after a 16-byte header that
;;;; holds its size. A freed block is kept on a free list and reused first fit
;;;; when it is large enough (not split, not merged). The attributes'
;;;; alignment and memory type are not read yet *(their bit layout is not in
;;;; the reference)*: a block is 16-byte aligned. A heap that is full gives
;;;; NULL and says so once.
;;;;
;;;; A hook is guest code: it is called with GUEST-CALL (src/sys/x64), as
;;;; the console's xgameruntime calls it.

(in-package :sys.xsx)

(defconstant +e-invalidarg+ #x80070057)
(defconstant +e-pointer+ #x80004003)

(declaim (type u64 *heap-top* *heap-free* *mem-alloc-hook* *mem-free-hook*) (type u32 *heap-full-said*))
(defparameter *heap-top* +heap-base+)
(defparameter *heap-free* 0)                ; the first free block's header, 0: none (its next at +8)
(defparameter *mem-alloc-hook* 0)
(defparameter *mem-free-hook* 0)
(defparameter *heap-full-said* 0)

(defun xmem-reset ()
  (setq *heap-top* +heap-base+ *heap-free* 0 *mem-alloc-hook* 0 *mem-free-hook* 0 *heap-full-said* 0)
  nil)

(defun heap-alloc (size)
  "a zeroed block of SIZE bytes (0: 16) from the heap -> its address, 0 when the heap is full"
  (declare (type u64 size))
  (let* ((n (logand (+ (if (= size 0) 16 size) 15) (lognot 15))) (prev 0) (b *heap-free*) (found 0))
    (declare (type u64 n prev b found))
    ;; first fit on the free list
    (loop while (and (/= b 0) (= found 0))
          do (if (>= (mem-read 64 b :le) n)
                 (progn (setq found b)
                        (if (= prev 0)
                            (setq *heap-free* (mem-read 64 (+ b 8) :le))
                            (mem-write 64 (+ prev 8) (mem-read 64 (+ b 8) :le) :le)))
                 (setq prev b b (mem-read 64 (+ b 8) :le))))
    (when (and (= found 0) (<= (+ *heap-top* 16 n) +heap-end+))
      (setq found *heap-top* *heap-top* (+ *heap-top* 16 n))
      (mem-write 64 found n :le))
    (if (= found 0)
        (progn (when (= *heap-full-said* 0)
                 (setq *heap-full-said* 1)
                 (say 0 "xmem: the heap is full (" (hex (- +heap-end+ +heap-base+) 1) " bytes): NULL"))
               0)
        (progn (guest-zero (wrap 32 (+ found 16)) (wrap 32 (mem-read 64 found :le)))
               (+ found 16)))))

(defun heap-free (a)
  "give back the block at A (0: nothing)"
  (declare (type u64 a))
  (when (and (>= a (+ +heap-base+ 16)) (< a *heap-top*))
    (let ((b (- a 16)))
      (mem-write 64 (+ b 8) *heap-free* :le)
      (setq *heap-free* b)))
  nil)

(defxhle ("xgameruntime.dll" "xmem.dll") "XMemAllocDefault"
  (heap-alloc dw-size))

(defxhle ("xgameruntime.dll" "xmem.dll") "XMemFreeDefault"
  (heap-free lp-address))

(defxhle ("xgameruntime.dll" "xmem.dll") "XMemAlloc"
  (if (= *mem-alloc-hook* 0)
      (heap-alloc dw-size)
      (guest-call *mem-alloc-hook* dw-size dw-attributes 0 0)))

(defxhle ("xgameruntime.dll" "xmem.dll") "XMemFree"
  (if (= *mem-free-hook* 0)
      (heap-free lp-address)
      (guest-call *mem-free-hook* lp-address dw-attributes 0 0))
  0)

(defxhle "xgameruntime.dll" "XMemSetAllocationHooks"
  (if (/= (if (= alloc-func 0) 0 1) (if (= free-func 0) 0 1))
      +e-invalidarg+
      (progn (setq *mem-alloc-hook* alloc-func *mem-free-hook* free-func) 0)))

(defmacro hle-thunk-of (dll name)
  "the thunk address of the HLE function NAME of DLL, as an import of it binds"
  `(+ +thunk-base+ (* 16 (hle-resolve ,(import-key-of dll name)))))

(defxhle "xgameruntime.dll" "XMemGetAllocationHooks"
  (if (or (= alloc-func 0) (= free-func 0))
      +e-pointer+
      (progn
        (mem-write 64 alloc-func (if (= *mem-alloc-hook* 0) (hle-thunk-of "xgameruntime.dll" "XMemAllocDefault") *mem-alloc-hook*) :le)
        (mem-write 64 free-func (if (= *mem-free-hook* 0) (hle-thunk-of "xgameruntime.dll" "XMemFreeDefault") *mem-free-hook*) :le)
        0)))
