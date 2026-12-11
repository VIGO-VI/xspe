;;;; exec.lisp - the AGX guest runs the code Mesa's compiler wrote for vkfill.comp, from a control stream of our own.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; vkfill.comp: v[i] = v[i] * mul + add + i, 32 threads a group. Its main shader and preamble are the words of
;;;; tables.lisp (Mesa's own compile, [MESAAGX] at its commit). What they read is laid out here as Mesa's
;;;; Vulkan driver lays it out, from what the code does: the preamble reads the dispatch's base group at the
;;;; root table + 80 (3 words), the storage buffer's descriptor through the root table + 8 (its first 64 bits
;;;; the buffer's address), the push constants at the root table + 488. Its uniforms du0 (the root table) and
;;;; du2 come from a USC Uniform word. The control stream is ours: a direct launch of N threads in groups of
;;;; 32, then a terminate, packed with defcmd.lisp's AGX-CMD-PACK.

(in-package :isa.agx)

(defun hex-le (s)
  (let ((v 0))
    (dotimes (i (floor (length s) 2) v)
      (setq v (logior v (ash (parse-integer s :start (* 2 i) :end (+ 2 (* 2 i)) :radix 16) (* 8 i)))))))

(defparameter *main* '("f2011004" "8e01c08658000000" "05090c0e00c01200" "8e09920564000000" "3800"
                       "1e05c20659c40600" "45090c0e00c01200" "8800"))
(defparameter *pre* '("0501500d00c87200" "3800" "2e0100002c050000" "c500803d00803000" "0501040d00c0f200" "3800"
                      "c500c03d0080f000" "0501d00d03c43200" "3800" "c500003d0180f000" "8800"))

(defun put-bytes (va hexes)
  "the instructions HEXES at VA: the address past them"
  (dolist (h hexes va)
    (let ((v (hex-le h)) (n (/ (length h) 2)))
      (dotimes (i n) (agx-vm-write (+ va i) 1 (ldb (byte 8 (* 8 i)) v)))
      (incf va n))))

(defun put32 (va v) (agx-vm-write va 4 (ldb (byte 32 0) v)))
(defun put64 (va v) (agx-vm-write va 8 v))

(defun run-fill (n mul add)
  (agx-dev-reset)
  (setq *agx-bos* nil *agx-bo-next* 0)
  ;; one buffer of 1 MiB at #x100000000; the USC base at #x100000000 too
  (let* ((base #x100000000) (bo (host-agx-bo-new #x100000)))
    (agx-vm-bind base #x100000 bo 0)
    (let ((main (+ base #x1000)) (pre (+ base #x1400)) (usc (+ base #x2000)) (unif (+ base #x3000))
          (root (+ base #x4000)) (desc (+ base #x5000)) (data (+ base #x10000)) (stream (+ base #x6000)))
      (put-bytes main *main*)
      (put-bytes pre *pre*)
      ;; the uniforms du0 (root) and du2 (the descriptor)
      (put64 unif root) (put64 (+ unif 8) desc)
      (put64 (+ root 8) desc)
      (put64 desc data)
      (put32 (+ root 80) 0) (put32 (+ root 84) 0) (put32 (+ root 88) 0)
      (put32 (+ root 488) mul) (put32 (+ root 492) add)
      (dotimes (i n) (put32 (+ data (* 4 i)) (+ 1000 i)))
      ;; the USC words: Uniform halves 0-7 from UNIF, Shader, Preshader (addresses from the USC base)
      (let ((at usc))
        (flet ((put (v bytes) (dotimes (i bytes) (agx-vm-write (+ at i) 1 (ldb (byte 8 (* 8 i)) v))) (incf at bytes)))
          (put (agx-cmd-pack "USC Uniform" ("Start (halfs)" 0) ("Size (halfs)" 8) ("Buffer" unif)) 8)
          (put (agx-cmd-pack "USC Shader" ("Code" (- main base))) 6)
          (put (agx-cmd-pack "USC Preshader" ("Code" (- pre base))) 8)))
      ;; the control stream
      (let ((at stream))
        (flet ((put (v bytes) (dotimes (i bytes) (agx-vm-write (+ at i) 1 (ldb (byte 8 (* 8 i)) v))) (incf at bytes)))
          (put (agx-cmd-pack "CDM Launch Word 0" ("Mode" 0) ("Uniform register count" 64)) 4)
          (put (agx-cmd-pack "CDM Launch Word 1" ("Pipeline" (- usc base))) 4)
          (put (agx-cmd-pack "CDM Global size" ("X" n) ("Y" 1) ("Z" 1)) 12)
          (put (agx-cmd-pack "CDM Local size" ("X" 32) ("Y" 1) ("Z" 1)) 12)
          (put (agx-cmd-pack "CDM Stream Terminate") 8)))
      (let ((r (agx-cdm-run base stream)) (ok 0) (h 2166136261))
        (dotimes (i n)
          (let ((got (agx-vm-read (+ data (* 4 i)) 4))
                (want (ldb (byte 32 0) (+ (* (+ 1000 i) mul) add i))))
            (dotimes (k 4) (setq h (ldb (byte 32 0) (* (logxor h (ldb (byte 8 (* 8 k)) got)) 16777619))))
            (if (= got want) (incf ok)
                (when (< (- i ok) 4) (format t "  word ~D: ~D, want ~D~%" i got want)))))
        (format t "fill N=~D mul=~D add=~D: stream refusal ~D (arg #x~X), refusal ~D (arg ~D), ~D launch, ~D groups, ~D steps, ~D faults; ~D of ~D words agree, hash ~8,'0x~%"
                n mul add *agx-cdm-refusal* *agx-cdm-refusal-arg* *agx-refusal* *agx-refusal-arg* *agx-launches* *agx-groups-run* *agx-steps* *agx-faults* ok n h)))))

(run-fill 64 3 7)
(run-fill 1024 5 11)
;; the instructions with a meaning here, and how many of the ISA's have none (refused by name when they run)
(format t "meanings: ~D (~{~A~^ ~})~%" (length (agx-sem-names)) (agx-sem-names))
(format t "instructions without a meaning: ~D of ~D~%" (length (agx-insns-not-described)) (agx-insn-count))
