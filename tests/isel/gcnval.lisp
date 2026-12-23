;;;; gcnval.lisp - whole GCN stages as AIR libraries for Metal's tools and device (isel_gcnair_val)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The programs are the ones ps4_cs runs (tests/sys/ps4/csprog.lisp): walked, translated (amdgrv.lisp) and compiled
;;;; (grvair.lisp) as a draw's or a dispatch's stages. ps4_cs_mtl compares what they compute; here each library is
;;;; checked offline and loaded (tests/isa/air/val.cmake), and its size and interface are the golden listing.

(in-package :isel)

(defun gcv-slots (kinds)
  "bit i: slot i is used"
  (loop for k across kinds for i from 0 unless (= k (gfx-code shade-slot none)) sum (ash 1 i)))

(defun gcv-module (name stage address user &key (nuser 16) (ena 0) (rsrc2 0) (size '(1 1 1)) (lds 0) (rect 0) (format 0))
  "the GCN program at ADDRESS as STAGE's library NAME, its user SGPRs USER"
  (let ((w (make-gcn-walk :stage stage)) (x (make-gcn-xl)))
    (dotimes (i 16)
      (let ((v (or (and (< i nuser) (nth i user)) 0))) (setf (aref (gw-table w) i) v (aref (gw-sgpr w) i) v)))
    (setf (gw-isa w) +amd-gfx7+ (gx-rect x) rect (gx-cs-rsrc2 x) rsrc2 (gx-lds-dwords x) lds
          (gx-cs-x x) (first size) (gx-cs-y x) (second size) (gx-cs-z x) (third size)
          (aref (gx-sto-format x) 0) format)
    (when (= (gcn-walk-program w address) 0) (error "~A: not walked, why ~D" name (gw-why w)))
    (when (= (amdgrv-translate x w ena) 0) (error "~A: not translated, ~X" name (gx-failed x)))
    (let ((n (grvair-compile-iface *amdgrv-iface* :lds-dwords lds)))
      (when (= n 0) (error "~A: refused, why ~D, kind ~D" name *grvair-why* *grvair-why-kind*))
      (format t "~A: ~D instructions, ~D bytes, in ~X out ~X, ~D buffers ~D images ~D stored images~%" name (gw-n w) n
              (gcv-slots (sif-in-kind *amdgrv-iface*)) (gcv-slots (sif-out-kind *amdgrv-iface*)) (gw-nbuf w) (gw-nimg w) (gw-nsto w))
      (gpu-air-write-module name *ga-sh*)
      (format nil "~A=~A~%" name (nth stage '("vs_main=vertex" "fs_main=fragment" "cs_main=kernel"))))))

(sys.ps4::cs-store) (sys.ps4::cs-lds) (sys.ps4::vs-triangle-uv) (sys.ps4::ps-texture)
(let ((image (loop for i below 8 collect (sys.ps4::image-tsharp-word i)))
      (sampler (list (logior 2 (ash 2 3) (ash 2 6)) 0 0 0))
      (buffer (list sys.ps4::+buf+ (ash 4 16) 128 (logior (ash 4 15) (ash 4 12)))))
  (file-out-text
   "modules"
   (concatenate 'string
                (gcv-module "cs-store" 2 sys.ps4::+cs1+ image :nuser 8 :size '(8 8 1) :format 2
                                                              :rsrc2 (logior (ash 8 1) (ash 1 7) (ash 1 8) (ash 1 11)))
                (gcv-module "cs-lds" 2 sys.ps4::+cs2+ (append buffer image) :nuser 12 :size '(64 1 1) :lds 128 :format 2
                                                                            :rsrc2 (logior (ash 12 1) (ash 1 15)))
                (gcv-module "vs" 0 sys.ps4::+vs+ nil)
                (gcv-module "vs-rect" 0 sys.ps4::+vs+ nil :rect 1)
                (gcv-module "ps" 1 sys.ps4::+ps+ (append image sampler) :ena 2))))
