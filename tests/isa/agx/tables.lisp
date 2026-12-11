;;;; tables.lisp - the AGX tables (src/isa/agx/gen): counts, the decoder on words Mesa's compiler wrote, the encoder back.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The words are those of tests/isa/agx/vkfill.comp as Mesa's Asahi compiler ([MESAAGX]) wrote it for
;;;; G13G, and the names its disassembler gave each: the main shader and its preamble (AGX_MESA_DEBUG=shaders
;;;; on Mesa's no-op drm-shim, the bytes in the listing's order, here as little-endian integers). Our own
;;;; program's code, no game's. Each is decoded by the tables (its name and length must be the disassembler's)
;;;; and the decoder's choice is checked against the decoding at compile time.

(in-package :isa.agx)

(format t "agx: ~D instructions, ~D operand encodings, ~D enumerations~%"
        (agx-insn-count) (length *agx-encodings*) (length *agx-enums*))

(defun hex-le (s)
  "the little-endian integer of the hex bytes S"
  (let ((v 0))
    (dotimes (i (floor (length s) 2) v)
      (setq v (logior v (ash (parse-integer s :start (* 2 i) :end (+ 2 (* 2 i)) :radix 16) (* 8 i)))))))

(defparameter *mesa-words*
  ;; bytes, Mesa's mnemonic, our instruction
  '(("f2011004" "mov" "mfsr") ("8e01c08658000000" "iadd" "iadd") ("05090c0e00c01200" "load" "load")
    ("8e09920564000000" "iadd" "iadd") ("3800" "wait" "wait") ("1e05c20659c40600" "imadd" "imadd")
    ("45090c0e00c01200" "store" "store") ("8800" "stop" "stop")
    ;; the preamble
    ("0501500d00c87200" "load" "load") ("2e0100002c050000" "shl" "shl") ("c500803d00803000" "mov" "uniform_store")
    ("0501040d00c0f200" "load" "load") ("c500c03d0080f000" "mov" "uniform_store")
    ("0501d00d03c43200" "load" "load") ("c500003d0180f000" "mov" "uniform_store")))

(defun agx-decode-rt (w) (agx-decode-index w))

(let ((ok 0))
  (dolist (m *mesa-words*)
    (destructuring-bind (bytes mnem want) m
      (let* ((w (hex-le bytes)) (i (agx-decode-rt w)) (name (and (>= i 0) (agx-index-name i)))
             (ct (agx-decode-ct w)) (len (if (>= i 0) (agx-insn-length i w) 0)))
        (format t "~16A ~8A -> ~A, ~D bytes~%" bytes mnem name len)
        (if (and (equal name want) (= len (/ (length bytes) 2)) ct (string= (first ct) name))
            (incf ok)
            (format t "  MISMATCH: want ~A of ~D bytes (compile-time decode: ~A)~%" want (/ (length bytes) 2)
                    (and ct (first ct)))))))
  (format t "decoded: ~D of ~D~%" ok (length *mesa-words*)))

;; the encoder against the same words: Mesa's main shader rewritten with AGX-WORD, the long forms
(defun agx-le-hex (w n) (format nil "~{~2,'0x~}" (loop for i below n collect (ldb (byte 8 (* 8 i)) w))))

(let ((cases
        ;; mov $r0, thread_in_grid_x: dalu cache 1, size32 1, r0
        (list (list "f2011004" (agx-word "mfsr" :dests ((:reg 0 :cache 1 :size32 1))
                                         :mods (("sr" (agx-enum-value "sr" "thread_in_grid_x")))))
              ;; iadd $r0, ^r0.sx, u4.sx
              (list "8e01c08658000000"
                    (agx-word "iadd" :dests ((:reg 0 :size 32 :cache 1))
                                     :srcs ((:reg 0 :hint 3 :size32 1 :sx 1) (:uniform 8 :size32 1 :sx 1))
                                     :mods (("shift" 0) ("saturate" 0))))
              ;; load r1, du6, r0, i32, x, a (the memory operand: r1's halves 2, 32 bits, mask x; du6 is uniform
              ;; half 12; r0 zero-extended)
              (list "05090c0e00c01200"
                    (agx-word "load" :dests ((:reg 2 :size32 1 :mask 1)) :srcs ((:uniform 12) (:reg 0 :zx 1))
                                     :mods (("format" 2) ("mask" 1) ("shift" 0))))
              (list "45090c0e00c01200"
                    (agx-word "store" :srcs ((:reg 2 :size32 1 :mask 1) (:uniform 12) (:reg 0 :zx 1))
                                      :mods (("format" 2) ("mask" 1) ("shift" 0))))
              ;; imadd r1, ^r1.sx, u8.sx, ^r2.sx
              (list "1e05c20659c40600"
                    (agx-word "imadd" :dests ((:reg 2 :size 32))
                                      :srcs ((:reg 2 :hint 3 :size32 1 :sx 1) (:uniform 16 :size32 1 :sx 1)
                                             (:reg 4 :hint 3 :size32 1 :sx 1))
                                      :mods (("shift" 0) ("saturate" 0))))
              ;; stop
              (list "8800" (agx-word "stop")))))
  (dolist (c cases)
    (let* ((want (hex-le (first c))) (n (/ (length (first c)) 2)) (got (second c)))
      (format t "encode ~A: ~A~%" (first c) (if (= got want) "equal" (format nil "MISMATCH ~A" (agx-le-hex got n)))))))

;; the command structures: a USC Uniform word packed and read back, and the value by hand from cmdbuf.xml
;; (Tag 29 at bits 0-7, Start 8 at 8-15, Size 4 halfs at 20-25 as groups of 1, Buffer #x1234560 >> 2 at 26-63)
(format t "cmds: ~D structures, ~D enumerations~%" (length *agx-structs*) (length *agx-cenums*))
(defvar *packed* 0)
(defmacro packed-word (i) `(ldb (byte 32 (* 32 ,i)) *packed*))
(setq *packed* (agx-cmd-pack "USC Uniform" ("Start (halfs)" 8) ("Size (halfs)" 4) ("Buffer" #x1234560)))
(format t "USC Uniform: ~16,'0X ~A~%" *packed*
        (if (= *packed* (logior 29 (ash 8 8) (ash 4 20) (ash (ash #x1234560 -2) 26))) "as by hand" "MISMATCH"))
(format t "  read back: start ~D, size ~D, buffer #x~X, tag ~D~%"
        (agx-cmd-field "USC Uniform" "Start (halfs)" packed-word) (agx-cmd-field "USC Uniform" "Size (halfs)" packed-word)
        (agx-cmd-field "USC Uniform" "Buffer" packed-word) (agx-cmd-raw "USC Uniform" "Tag" packed-word))
;; a groups field at its top: 64 halfs is 0 in the field's 6 bits, and reads back as 64
(setq *packed* (agx-cmd-pack "USC Uniform" ("Size (halfs)" 64)))
(format t "  64 halfs: field ~D, read back ~D~%" (agx-cmd-raw "USC Uniform" "Size (halfs)" packed-word)
        (agx-cmd-field "USC Uniform" "Size (halfs)" packed-word))
;; the CDM's launch word 0: Mode 3 (direct), block type 0 (exact), 64 uniforms as groups of 64
(setq *packed* (agx-cmd-pack "CDM Launch Word 0" ("Mode" 3) ("Uniform register count" 64)))
(format t "CDM Launch Word 0: ~8,'0X~%" *packed*)
;; the request numbers of the Asahi interface
(dolist (n '("DRM_IOCTL_ASAHI_GET_PARAMS" "DRM_IOCTL_ASAHI_GEM_CREATE" "DRM_IOCTL_ASAHI_SUBMIT"))
  (format t "~A #x~8,'0X~%" n (agx-ioctl-number n)))
