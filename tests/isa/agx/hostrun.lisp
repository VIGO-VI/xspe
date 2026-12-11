;;;; hostrun.lisp - the raw AGX host's steps (src/isa/agx/drm.lisp) on the AGX guest: vkfill's work, assembled from the description, dispatched through DRM.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The same work as tests/isa/agx/vkfill.comp, v[i] = v[i] * mul + add + i, as our own AGX program: each
;;;; instruction is AGX-WORD's (the encoder of src/isa/agx/defagx.lisp, which gives Mesa's own words back,
;;;; tables.lisp), the USC words and the control stream AGX-CMD-PACK's. The host opens the node, makes a VM, a
;;;; queue and a syncobj, two buffers (the code and the state, the data), writes them through its maps,
;;;; submits and waits; the guest (devref.lisp: core's reference kernel) runs it. The hash is the one of
;;;; Mesa's own driver and compiler on the same N, MUL and ADD (agx_mesa_vkfill_*): the two must agree.
;;;;
;;;; Registers (halves): r1 = 2 (the thread's index), r2 = 4 (the word); uniforms: du0 = 0 (the data's
;;;; address), u2 = 4 (mul), u3 = 6 (add).

(in-package :isa.agx)

(defparameter *fill-code*
  (list (agx-encode-ct "mfsr" :dests '((:reg 2 :size32 1)) :mods `(("sr" ,(agx-enum-value "sr" "thread_in_grid_x"))))
        (agx-encode-ct "load" :dests '((:reg 4 :size32 1 :mask 1)) :srcs '((:uniform 0) (:reg 2))
                              :mods '(("format" 2) ("mask" 1) ("shift" 0)))
        (agx-encode-ct "wait")
        (agx-encode-ct "imadd" :dests '((:reg 4 :size 32))
                               :srcs '((:reg 4 :size32 1) (:uniform 4 :size32 1) (:reg 2 :size32 1))
                               :mods '(("shift" 0) ("saturate" 0)))
        (agx-encode-ct "iadd" :dests '((:reg 4 :size 32)) :srcs '((:reg 4 :size32 1) (:uniform 6 :size32 1))
                              :mods '(("shift" 0) ("saturate" 0)))
        (agx-encode-ct "store" :srcs '((:reg 4 :size32 1 :mask 1) (:uniform 0) (:reg 2))
                               :mods '(("format" 2) ("mask" 1) ("shift" 0)))
        (agx-encode-ct "stop"))
  "the program's words, in order")

(defun fill-lengths ()
  (mapcar (lambda (w) (let ((i (agx-decode-index w))) (agx-insn-length i w))) *fill-code*))

(defun host-fill (n mul add)
  (agx-dev-reset)
  (setq *agx-bos* nil *agx-bo-next* 0 *dev-maps* nil)
  (let ((d (make-agx-drm)))
    (format t "open ~D, setup ~D~%" (agx-host-open d) (agx-host-setup d))
    (let* ((code (agx-host-alloc d #x10000)) (data (agx-host-alloc d (* 16384 (ceiling (* 4 n) 16384))))
           (cva (agx-host-gpu d code)) (dva (agx-host-gpu d data)) (at 0))
      (format t "buffers ~D ~D at #x~X #x~X~%" code data cva dva)
      (flet ((put (v bytes)
               ;; little-endian bytes at AT of the code buffer, through its map (read, merged, written by words)
               (dotimes (i bytes)
                 (let* ((o (+ at i)) (w (agx-host-read32 d code (logand o (lognot 3)))) (sh (* 8 (logand o 3))))
                   (agx-host-write32 d code (logand o (lognot 3))
                                     (logior (logand w (logand #xFFFFFFFF (lognot (ash #xFF sh))))
                                             (ash (ldb (byte 8 (* 8 i)) v) sh)))))
               (incf at bytes)))
        ;; the code at 0
        (loop for w in *fill-code* for len in (fill-lengths) do (put w len))
        ;; the uniforms at #x100: du0 the data, then mul and add
        (setq at #x100) (put dva 8) (put mul 4) (put add 4)
        ;; the USC words at #x200 (a pipeline is 64-aligned): the uniforms, the shader, no preshader
        (setq at #x200)
        (put (agx-cmd-pack "USC Uniform" ("Start (halfs)" 0) ("Size (halfs)" 8) ("Buffer" (+ cva #x100))) 8)
        (put (agx-cmd-pack "USC Shader" ("Code" (- cva +agx-host-usc+))) 6)
        (put (agx-cmd-pack "USC No Preshader") 2)
        ;; the control stream at #x400
        (setq at #x400)
        (put (agx-cmd-pack "CDM Launch Word 0" ("Mode" 0) ("Uniform register count" 64)) 4)
        (put (agx-cmd-pack "CDM Launch Word 1" ("Pipeline" (- (+ cva #x200) +agx-host-usc+))) 4)
        (put (agx-cmd-pack "CDM Global size" ("X" n) ("Y" 1) ("Z" 1)) 12)
        (put (agx-cmd-pack "CDM Local size" ("X" 32) ("Y" 1) ("Z" 1)) 12)
        (put (agx-cmd-pack "CDM Stream Terminate") 8))
      (dotimes (i n) (agx-host-write32 d data (* 4 i) (+ 1000 i)))
      (format t "dispatch ~D~%" (agx-host-dispatch d (+ cva #x400)))
      (let ((ok 0) (h 2166136261))
        (dotimes (i n)
          (let ((got (agx-host-read32 d data (* 4 i))) (want (ldb (byte 32 0) (+ (* (+ 1000 i) mul) add i))))
            (dotimes (k 4) (setq h (ldb (byte 32 0) (* (logxor h (ldb (byte 8 (* 8 k)) got)) 16777619))))
            (if (= got want) (incf ok) (when (< (- i ok) 4) (format t "  word ~D: ~D, want ~D~%" i got want)))))
        (format t "host fill N=~D mul=~D add=~D: refusal ~D, stream refusal ~D (#x~X), ~D groups, ~D faults (#x~X); ~D of ~D words agree, hash ~8,'0x~%"
                n mul add *agx-refusal* *agx-cdm-refusal* *agx-cdm-refusal-arg* *agx-groups-run* *agx-faults* *agx-fault-va* ok n h))
      (agx-host-close d))))

(format t "the program: ~{~A~^ ~} (~D bytes)~%"
        (mapcar (lambda (w) (agx-index-name (agx-decode-index w))) *fill-code*) (reduce #'+ (fill-lengths)))
(host-fill 64 3 7)
(host-fill 1024 5 11)
