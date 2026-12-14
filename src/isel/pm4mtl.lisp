;;;; pm4mtl.lisp - the pair PM4 -> Metal: the PS4 GPU's draws through the presenter, from AIR.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The command side of #184 for the PS4, as pm4vk.lisp is for Vulkan. The
;;;; guest's words are read once, by the guest side (guest-pm4.lisp,
;;;; PS4-PROGRAM); each stage becomes an AIR module through GCN-AIR-PROGRAM,
;;;; which runs at run time and refuses by an integer what it does not cover;
;;;; the presenter makes the module and the pipeline; and the draw is the
;;;; presenter's own, as the RSX's pair issues it.
;;;;
;;;; This first slice translates a straight-line program whose values are
;;;; inline constants and whose exports are POS0 and MRT0..7: no constant
;;;; buffer (the bank is 0, so a buffer load is refused), no user SGPRs (an
;;;; SMRD is refused), no textures, no depth or blend state, and no indexed
;;;; draw (its indices are data this slice does not upload). A draw of any of
;;;; those is counted and skipped with a reason, never drawn wrongly.

(defpackage :pm4mtl
  (:use :cl :core :isa.pm4 :present)
  ;; the half of the pair that no host owns (pm4pair.lisp): the counts and the skip
  (:import-from :pm4pair
    #:ps4-skip #:*ps4-draws* #:*ps4-skips* #:*ps4-why* #:*ps4-made*)
  (:export #:pm4mtl-draw #:*pm4mtl-stage* #:*pm4mtl-reason* #:*pm4mtl-refused*
           #:*pm4mtl-refused-at* #:*pm4mtl-read-n*))

(in-package :pm4mtl)

(defparameter *pm4mtl-words* (make-array 1024 :element-type 'u32 :initial-element 0))
(defparameter *pm4mtl-vsh* (isa.air:make-air-shader) "the vertex stage's module under construction")
(defparameter *pm4mtl-fsh* (isa.air:make-air-shader) "the fragment stage's module under construction")
;; why the last stage failed, for the run's log: the write-back of pm4vk's *PS4-FAILED-OP*
(defvar *pm4mtl-stage* 0 "the last failed stage: 1 vertex, 2 fragment, 0 none")
(defvar *pm4mtl-reason* 0 "1 the program did not end, 2 an instruction was refused, 3 the module did not build")
(defvar *pm4mtl-refused* 0 "the translator's reason for the last refusal")
(defvar *pm4mtl-read-n* 0 "the words of the last program read")
(defvar *pm4mtl-refused-at* 0 "the word of the last refused instruction")

(defun pm4mtl-program (p at vertex)
  "the module of the stage whose program is at AT -> its handle, or 0 when the program does not
   end or any instruction of it is not covered"
  (declare (type present p) (type u32 at vertex))
  (let ((n (isel:ps4-program at *pm4mtl-words*)))
    (declare (type u32 n))
    (setq *pm4mtl-stage* (if (= vertex 1) 1 2) *pm4mtl-read-n* n)
    (when (= n 0)
      (setq *pm4mtl-reason* 1)
      (return-from pm4mtl-program 0))
    (let* ((sh (if (= vertex 1) *pm4mtl-vsh* *pm4mtl-fsh*))
           (iface (isa.air::ash-iface sh))
           (stage (if (= vertex 1) (gfx-code shade-stage vertex) (gfx-code shade-stage fragment)))
           (slot (if (= vertex 1) (gfx-code shade-slot position) (gfx-code shade-slot color)))
           (fn 0) (len 0))
      (declare (type isa.air:air-shader sh) (type shade-iface iface)
               (type u32 stage slot len) (type u64 fn))
      (shade-iface-reset iface stage)
      (shade-iface-output iface 0 slot 0)
      (setf (sif-out-used iface) 1)
      (if (= vertex 1)
          (isa.air::ais-begin-vertex sh iface)
          (isa.air::ais-begin-fragment sh iface))
      ;; stage 1 is the vertex program (its POS0 is export target 12), stage 0 the fragment one;
      ;; the bank is 0, so a buffer load is refused instead of read
      (let ((r (isel:gcn-air-program sh *pm4mtl-words* n (if (= vertex 1) 1 0) 0 0 0)))
        (declare (type u32 r))
        (when (/= r 0)
          (setq *pm4mtl-reason* 2 *pm4mtl-refused* r
                *pm4mtl-refused-at* isel:*gcnair-refused-at*)
          (return-from pm4mtl-program 0)))
      (setq len (isa.air::ais-finish sh))
      (when (= len 0)
        (setq *pm4mtl-reason* 3)
        (return-from pm4mtl-program 0))
      (setq fn (present-mtl-program *present-arena* (pr-device p) stage sh))
      (unless (= fn 0) (setq *ps4-made* (+ *ps4-made* 1)))
      fn)))

(defun pm4mtl-user (lvp base)
  "the 16 user SGPRs a stage reads (SPI_SHADER_USER_DATA_*), from the draw's registers into the
   translator's file: the V#'s words a program's buffer loads and stores address"
  (declare (type lvp lvp) (type u32 base))
  (dotimes (i 16) (setf (aref isel:*gcnair-user* i) (pm4-reg lvp (+ base i))))
  nil)

(defun pm4mtl-present (p g count indexed vs fs)
  "the presenter's part of a draw: COUNT vertices of G, the modules VS and FS -> 1, or 0 when it is
   counted and skipped"
  (declare (type present p) (type gfx g) (type u32 count indexed) (type u64 vs fs))
  (let ((pg *present-gfx*))
    (declare (type gfx pg))
    (when (or (= count 0) (= (gfx-ref g primitive topology) #xFF))
      (return-from pm4mtl-present (ps4-skip p 5)))
    ;; the indices and the rewrites are data no slice of this pair uploads yet
    (when (or (= indexed 1)
              (= (gfx-rewrite-indexed (gfx-ref g primitive topology)) 1))
      (return-from pm4mtl-present (ps4-skip p 3)))
    (when (or (= vs 0) (= fs 0))
      (return-from pm4mtl-present (ps4-skip p 2)))
    (present-copy-gfx pg g)
    (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) vs
          (gfx-ref pg program (gfx-code shade-stage fragment) identity) fs
          (gfx-ref pg primitive topology) (gfx-rewrite-topology (gfx-ref g primitive topology)))
    (when (= (present-draw p pg count 1 0 0 0 0 0 0 (gfx-code index-type uint32) 0) 0)
      (return-from pm4mtl-present (ps4-skip p 5)))
    (setq *ps4-draws* (+ *ps4-draws* 1))
    1))

(defun pm4mtl-draw (p g count indexed vs-at ps-at)
  "one draw of COUNT vertices of the derived state G, INDEXED 1 for a draw the guest indexed,
   from the programs at VS-AT and PS-AT through the presenter's Metal path -> 1, or 0 when it is
   counted and skipped. The user SGPRs are the translator's file when this is called"
  (declare (type present p) (type gfx g) (type u32 count indexed vs-at ps-at))
  (pm4mtl-present p g count indexed (pm4mtl-program p vs-at 1) (pm4mtl-program p ps-at 0)))

(defun pm4pair:present-ps4-draw (lvp)
  "the draw LVP's registers and derived state say, through the presenter's Metal path"
  (declare (type lvp lvp))
  (let ((p *present*))
    (when (= (pr-open p) 0) (return-from pm4pair:present-ps4-draw nil))
    (present-frame p)
    (let* ((vs (progn (pm4mtl-user lvp isa.pm4::+spi-shader-user-data-vs-0+)
                      (pm4mtl-program p (isel:ps4-program-address
                                         lvp isa.pm4::+spi-shader-pgm-lo-vs+) 1)))
           (fs (progn (pm4mtl-user lvp isa.pm4::+spi-shader-user-data-ps-0+)
                      (pm4mtl-program p (isel:ps4-program-address
                                         lvp isa.pm4::+spi-shader-pgm-lo-ps+) 0))))
      (declare (type u64 vs fs))
      (pm4mtl-present p (lvp-gfx lvp) (lvp-draw-count lvp) (lvp-draw-index lvp) vs fs)))
  nil)

