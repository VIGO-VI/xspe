;;;; mod.lisp - the module loader: one small module's spaces.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A module with one type () -> (), one function of it, a memory of one
;;;; page and an export of the function as "f", its body empty. Every
;;;; expected number below is that encoding read by hand, and a mismatch
;;;; fails the test.

(in-package :isa.wasm)

(defun check (what got want)
  (format t "~A ~D~A~%" what got (if (= got want) "" " WRONG"))
  (unless (= got want) (error "the module loader differs: ~A" what)))

(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00   ; magic, version
                     #x01 #x04 #x01 #x60 #x00 #x00             ; type: () -> ()
                     #x03 #x02 #x01 #x00                      ; function: type 0
                     #x05 #x03 #x01 #x00 #x01                 ; memory: min 1
                     #x07 #x05 #x01 #x01 #x66 #x00 #x00       ; export "f" func 0
                     #x0A #x04 #x01 #x02 #x00 #x0B)))         ; code: locals 0, end
  (check "length" (length bytes) 36)
  (check "load" (wasm-load cpu bytes) 0)
  (check "trap" (wasm-exc cpu) 0)
  (check "types" (wasm-tcount cpu) 1)
  (check "functions" (wasm-fcount cpu) 1)
  (check "exports" (wasm-ecount cpu) 1)
  (check "pages" (wasm-pages cpu) 1)
  (check "type 0 params" (aref (wasm-tparam cpu) 0) 0)
  (check "type 0 results" (aref (wasm-tresult cpu) 0) 0)
  (check "function 0 type" (aref (wasm-ftype cpu) 0) 0)
  (check "function 0 locals" (aref (wasm-flocal cpu) 0) 0)
  (check "function 0 code" (aref (wasm-fcode cpu) 0) 35)
  (check "function 0 end" (aref (wasm-fend cpu) 0) 36)
  (check "export 0 kind" (aref (wasm-ekind cpu) 0) 0)
  (check "export 0 index" (aref (wasm-eidx cpu) 0) 0))

;; a function (result i32) i32.const 1: valid, and one (result i32) i64.const 1: not
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F   ; type: () -> i32
                     #x03 #x02 #x01 #x00                ; function: type 0
                     #x0A #x06 #x01 #x04 #x00 #x41 #x01 #x0B))) ; code: i32.const 1, end
  (check "valid load" (wasm-load cpu bytes) 0))
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F
                     #x03 #x02 #x01 #x00
                     #x0A #x06 #x01 #x04 #x00 #x42 #x01 #x0B))) ; code: i64.const 1, end
  (check "invalid load traps" (wasm-load cpu bytes) 16))


;; (func (result i32) i32.const 0 i32.load) with one memory: valid; the same
;; with i64.load leaves an i64 where i32 is wanted: not
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F
                     #x03 #x02 #x01 #x00
                     #x05 #x03 #x01 #x00 #x01
                     #x0A #x09 #x01 #x07 #x00 #x41 #x00 #x28 #x02 #x00 #x0B)))
  (check "load memory" (wasm-load cpu bytes) 0))
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F
                     #x03 #x02 #x01 #x00
                     #x05 #x03 #x01 #x00 #x01
                     #x0A #x09 #x01 #x07 #x00 #x41 #x00 #x29 #x02 #x00 #x0B)))
  (check "i64.load result traps" (wasm-load cpu bytes) 16))

;; two functions of () -> i32, the first calling the second: the call stack
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F      ; type: () -> i32
                     #x03 #x03 #x02 #x00 #x00               ; two functions of it
                     #x0A #x0B #x02                        ; code
                     #x04 #x00 #x10 #x01 #x0B               ; func 0: call 1, end
                     #x04 #x00 #x41 #x07 #x0B)))            ; func 1: i32.const 7, end
  (check "call module" (wasm-load cpu bytes) 0)
  (setf (wasm-pc cpu) (aref (wasm-fcode cpu) 0))
  (setf (wasm-sp cpu) 0)
  (wasm-run cpu bytes)
  (check "call result" (aref (wasm-stack cpu) 0) 7))

;; a memory of one page and an active data segment "AB" at 0: it is in memory
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x05 #x03 #x01 #x00 #x01                  ; memory: min 1
                     #x0B #x08 #x01 #x00 #x41 #x00 #x0B #x02 #x41 #x42))) ; data "AB" at 0
  (check "data module" (wasm-load cpu bytes) 0)
  (check "data byte 0" (with-isa (wasm) (mem 8 0)) #x41)
  (check "data byte 1" (with-isa (wasm) (mem 8 1)) #x42))

;; a function that declares a result but has an empty body: not valid
(let ((cpu (make-wasm))
      (bytes (vector #x00 #x61 #x73 #x6D #x01 #x00 #x00 #x00
                     #x01 #x05 #x01 #x60 #x00 #x01 #x7F   ; type: () -> i32
                     #x03 #x02 #x01 #x00                ; function: type 0
                     #x0A #x04 #x01 #x02 #x00 #x0B)))    ; code: locals 0, end
  (check "missing result traps" (wasm-load cpu bytes) 16))
