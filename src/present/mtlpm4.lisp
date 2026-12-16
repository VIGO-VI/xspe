;;;; mtlpm4.lisp - the pair PM4 -> Metal: the PS4 GPU's draws through the presenter, from AIR.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The command side of #184 for the PS4, as pm4vk.lisp is for Vulkan. The
;;;; guest's words are read once, by the guest side (guest-pm4.lisp,
;;;; PS4-PROGRAM); each stage becomes an AIR module through GCN-AIR-PROGRAM,
;;;; which runs at run time and refuses by an integer what it does not cover;
;;;; the presenter makes the module and the pipeline; and the draw is the
;;;; presenter's own, as the RSX's pair issues it.
;;;;
;;;; A draw translates straight-line programs whose exports are POS0 and
;;;; MRT0..7. A vertex program's buffer load reads the V# its user SGPRs hold:
;;;; the V# range is bound as argument-table buffer 0 and VertexIndex is v0,
;;;; so an indexed draw fetches its vertices through the indices uploaded as
;;;; u32. Depth and blend state go to the presenter with the gfx: the draw
;;;; test covers a GREATER depth test and a source-alpha blend. No constant
;;;; buffer (the bank is 0, so an SMRD is refused) and no textures yet. A
;;;; draw of any of those is counted and skipped with a reason, never drawn
;;;; wrongly.

(defpackage :pm4mtl
  (:use :cl :core :isa.pm4 :present :isa.mtl)
  ;; the half of the pair that no host owns (pm4pair.lisp): the counts and the skip
  (:import-from :pm4pair
    #:ps4-skip #:*ps4-draws* #:*ps4-skips* #:*ps4-why* #:*ps4-made* #:*ps4-dispatches*)
  (:export #:pm4mtl-draw #:pm4mtl-compute #:*pm4mtl-cs-reason* #:*pm4mtl-cs-size* #:*pm4mtl-stage* #:*pm4mtl-reason* #:*pm4mtl-refused*
           #:*pm4mtl-refused-at* #:*pm4mtl-read-n* #:*pm4mtl-vb-imported*
           #:*pm4mtl-cs-samp-made* #:*pm4mtl-cs-samp-hits*
           #:*pm4mtl-cs-samp-retired* #:*pm4mtl-cs-samp-freed* #:*pm4mtl-cs-tex-made* #:*pm4mtl-cs-tex-hits*
           #:*pm4mtl-cs-tex-retired* #:*pm4mtl-cs-tex-freed* #:*pm4mtl-cs-imported* #:*pm4mtl-cs-cbank-imported*
           #:*pm4mtl-cs-imports* #:*pm4mtl-cs-copies*))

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
(defparameter *pm4mtl-vb-max* (* 16 1024 1024)
  "the largest V# range a draw binds: a vertex buffer beyond it is not this pair's to copy")
(defvar *pm4mtl-vb-used* 0 "1 when the last vertex program read a V# buffer")
(defvar *pm4mtl-vb-base* 0 "the last vertex program's V# base")
(defvar *pm4mtl-vb-bytes* 0 "the last vertex program's V# byte range")
(defvar *pm4mtl-vb-imported* 0 "1 when the last draw bound its V# in place, 0 when it copied it")

(defun pm4mtl-range (user limit)
  "the byte range of the V# in USER: word 2's NUM_RECORDS times word 1's STRIDE -> its bytes, or 0
   when the range is empty, the stride is 0, or it is larger than LIMIT"
  (declare (type (simple-array u32 (16)) user) (type u32 limit))
  (let* ((stride (logand (ash (aref user 1) -16) #x3FFF))
         (records (aref user 2))
         (bytes 0))
    (declare (type u32 stride records bytes))
    (when (and (> stride 0) (> records 0) (<= records (floor limit stride)))
      (setq bytes (* records stride)))
    bytes))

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
           (used 0) (vid 0) (bank 0) (ety 0) (pty 0) (fn 0) (len 0))
      (declare (type isa.air:air-shader sh) (type shade-iface iface)
               (type u32 stage slot used vid bank ety pty len) (type u64 fn))
      (shade-iface-reset iface stage)
      (shade-iface-output iface 0 slot 0)
      (setf (sif-out-used iface) 1)
      (if (= vertex 1)
          (isa.air::ais-begin-vertex sh iface)
          (isa.air::ais-begin-fragment sh iface))
      ;; a vertex program's V# is a buffer parameter at argument-table 0 and the part v0 plays is
      ;; the VertexIndex builtin; a fragment program's buffer load still has no bank
      (when (= vertex 1)
        (setq *pm4mtl-vb-used* 0 *pm4mtl-vb-base* 0 *pm4mtl-vb-bytes* 0)
        (let ((k 0))
          (declare (type u32 k))
          (dotimes (pass n)
            (when (and (< k n) (= used 0))
              (let ((size (isa.gcn::gcn-insn-size (aref *pm4mtl-words* k))))
                (declare (type u32 size))
                (when (= (isa.gcn::gcn-format-of (aref *pm4mtl-words* k)) isel:+gcnfmt-mubuf+)
                  (setq used 1))
                (setq k (+ k size))))))
        (when (= used 1)
          (setq vid (isa.air::ais-add-param sh isa.air::+ap-vid+ isa.air::+aty-i32+ 0 0)
                bank (isa.air::ais-add-param sh isa.air::+ap-buf-dev-rw+
                                             isa.air::+aty-ptr-i32-dev+ 0 0)
                ety isa.air::+aty-i32+ pty isa.air::+aty-ptr-i32-dev+
                *pm4mtl-vb-used* 1
                *pm4mtl-vb-base* (aref isel:*gcnair-user* 0)
                *pm4mtl-vb-bytes* (pm4mtl-range isel:*gcnair-user* *pm4mtl-vb-max*))))
      ;; stage 1 is the vertex program (its POS0 is export target 12), stage 0 the fragment one
      (let ((r (isel:gcn-air-program sh *pm4mtl-words* n (if (= vertex 1) 1 0) bank ety pty 1
                                     0 4 0 2 0 0 1 vid)))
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

(defun pm4mtl-present (p g count indexed vs fs index-base index-type index-first)
  "the presenter's part of a draw: COUNT vertices of G, the modules VS and FS, and the index array
   at INDEX-BASE whose elements are INDEX-TYPE (0: 16-bit, 1: 32-bit) from INDEX-FIRST -> 1, or 0
   when it is counted and skipped"
  (declare (type present p) (type gfx g) (type u32 count indexed index-base index-type index-first)
           (type u64 vs fs))
  (let ((pg *present-gfx*) (topo 0) (n 0) (ibuf 0) (ilen 0) (vb 0))
    (declare (type gfx pg) (type u8 topo) (type u32 n index-first index-base index-type)
             (type u64 ibuf vb) (type u32 ilen))
    (setq *pm4mtl-vb-imported* 0)
    (when (or (= count 0) (= (gfx-ref g primitive topology) #xFF))
      (return-from pm4mtl-present (ps4-skip p 5)))
    (when (or (= vs 0) (= fs 0))
      (return-from pm4mtl-present (ps4-skip p 2)))
    (setq topo (gfx-ref g primitive topology))
    ;; the draw's index list, or the vertex numbers a topology rewrite makes, as u32 in the upload
    ;; buffer; Metal draws indexed even when the guest's draw was a rewrite of a plain one
    (when (or (= indexed 1) (= (gfx-rewrite-indexed topo) 1))
      (setq n (gfx-rewrite-count topo count))
      (when (= n 0)
        (return-from pm4mtl-present (ps4-skip p 3)))
      (present-upload-room p (+ 16 (* 4 n)))
      (let ((at (present-align p)))
        (declare (type u32 at))
        (when (> (+ at (* 4 n)) (pr-upload-size p))
          (return-from pm4mtl-present (ps4-skip p 3)))
        (dotimes (h n)
          (let ((k (gfx-rewrite-source topo h count)))
            (declare (type u32 k))
            (host-mtlp-put32 (+ at (* 4 h))
                             (if (= indexed 1)
                                 (isel:ps4-index-at index-base index-type index-first k)
                                 k))))
        (setf (pr-upload p) (+ at (* 4 n)))
        (setq ibuf (wrap 64 (+ (pr-upload-buffer p) at)) ilen (* 4 n))))
    ;; the vertex program's V# range, bound at argument-table buffer 0: imported in place where the
    ;; buffer plan allows, else copied into the upload buffer. PM4's derived state fills no
    ;; fixed-function vertex binding, so buffer 0 is the V#; a draw that had one would collide
    (when (= *pm4mtl-vb-used* 1)
      (when (or (= *pm4mtl-vb-bytes* 0) (> (gfx-ref g vertex-binding count) 0))
        (return-from pm4mtl-present (ps4-skip p 3)))
      (setq vb (present-guest-import-address *pm4mtl-vb-base* *pm4mtl-vb-bytes*))
      (setq *pm4mtl-vb-imported* (if (/= vb 0) 1 0))
      (when (= vb 0)
        (present-upload-room p *pm4mtl-vb-bytes*)
        (let ((at (present-align p)))
          (declare (type u32 at))
          (when (> (+ at *pm4mtl-vb-bytes*) (pr-upload-size p))
            (return-from pm4mtl-present (ps4-skip p 3)))
          (host-mtlp-put-guest (present-upload-local p at) *pm4mtl-vb-base*
                               *pm4mtl-vb-bytes* 0)
          (setf (pr-upload p) (+ at *pm4mtl-vb-bytes*))
          (setq vb (+ (present-upload-buffer-of p at) (present-upload-local p at)))))
      (mtl-emit-vertex-buffer *present-arena* (pr-arg-table-vs p) 0 vb 4))
    (present-copy-gfx pg g)
    (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) vs
          (gfx-ref pg program (gfx-code shade-stage fragment) identity) fs
          (gfx-ref pg primitive topology) (gfx-rewrite-topology topo))
    (when (= (present-draw p pg count 1 0 0
                           (if (= n 0) 0 1) n ibuf ilen (gfx-code index-type uint32) 0)
             0)
      (return-from pm4mtl-present (ps4-skip p 5)))
    (setq *ps4-draws* (+ *ps4-draws* 1))
    1))

(defun pm4mtl-draw (p g count indexed vs-at ps-at
                    &optional (index-base 0) (index-type 0) (index-first 0))
  "one draw of COUNT vertices of the derived state G, INDEXED 1 for a draw the guest indexed (the
   index array at INDEX-BASE, INDEX-TYPE 0 for 16-bit and 1 for 32-bit, from INDEX-FIRST), from
   the programs at VS-AT and PS-AT through the presenter's Metal path -> 1, or 0 when it is
   counted and skipped. The user SGPRs are the translator's file when this is called"
  (declare (type present p) (type gfx g)
           (type u32 count indexed vs-at ps-at index-base index-type index-first))
  (pm4mtl-present p g count indexed (pm4mtl-program p vs-at 1) (pm4mtl-program p ps-at 0)
                 index-base index-type index-first))


;;; ---- compute -----------------------------------------------------------------------------------
;;; A kernel is the same path with no export: its program is translated from the CS registers, its
;;; pipeline is cs_main, its V#'s buffer is bound for the range the descriptor declares,
;;; NUM_RECORDS times STRIDE, and, when USER words 8 and 9 give a 32-bit base, the 4 KiB constant
;;; bank is bound beside it. The Metal buffer plan (:mtl guest-up) imports a flat guest range in
;;; place through a no-copy MTLBuffer where the contiguous/pinned fact holds, and falls back to an
;;; upload-ring copy otherwise or when the host refuses the range. A range beyond PM4MTL-CS-MAX is
;;; refused by name: the upload ring is not the place for a whole game buffer. The constant bank's
;;; SGPR pair is fixed at s[8:9] in this slice, so an SMRD that names another base is refused by the
;;; translator.

(defparameter *pm4mtl-csh* (isa.air:make-air-shader) "the compute stage's module under construction")
(defparameter *pm4mtl-cs-user* (make-array 16 :element-type 'u32 :initial-element 0))
(defparameter *pm4mtl-cs-table* 0 "the compute argument table: the V#'s buffer and the constant bank")
(defvar *pm4mtl-cs-dev* 0 "the device the table belongs to: a reopened presenter makes another")
(defparameter *pm4mtl-cs-max* (* 16 1024 1024)
  "the largest V# range one dispatch uploads: PS4-CS-DATA's ceiling for the same copy, in pm4vkwg")
(defparameter *pm4mtl-cs-cbank-bytes* 4096 "the constant bank slice a dispatch uploads from USER 8")
(defparameter *pm4mtl-cs-texgfx* (make-gfx) "the gfx state a compute T# is derived into")
(defparameter *pm4mtl-cs-teximg* (make-array 192 :element-type 'u32 :initial-element 0)
  "the T# at USER 8..15, and an empty S# after it, for GCN-DERIVE-IMAGE")
(defparameter *pm4mtl-cs-texkey* (make-array 8 :element-type 'u32 :initial-element 0)
  "the T# the cached texture was made from")
(defvar *pm4mtl-cs-tex* 0 "the cached compute texture's image id, 0 for none")
(defvar *pm4mtl-cs-texh* 0 "the cached compute texture's handle")
(defvar *pm4mtl-cs-texdev* 0 "the device the cached texture belongs to")
(defvar *pm4mtl-cs-texhash* 0 "the content hash of the guest bytes the cached texture holds")
(defvar *pm4mtl-cs-texvalid* 0 "1 when *PM4MTL-CS-TEX* is a texture of this T#")
(defvar *pm4mtl-cs-tex-made* 0 "compute textures created")
(defvar *pm4mtl-cs-tex-hits* 0 "dispatches that reused the cached compute texture")
(defvar *pm4mtl-cs-tex-retired* 0 "compute textures retired for release after the frames in flight")
(defvar *pm4mtl-cs-tex-freed* 0 "compute textures released when the presenter closed or its list was full")
;; the compute sampler cache: the S# words a sampler was made from, reused across dispatches and
;; retired when the S# or the device changes
(defparameter *pm4mtl-cs-sampkey* (make-array 4 :element-type 'u32 :initial-element 0)
  "the S# words the cached compute sampler was made from")
(defvar *pm4mtl-cs-samp* 0 "the cached compute sampler's MTLSamplerState handle, 0 for none")
(defvar *pm4mtl-cs-sampdev* 0 "the device the cached sampler belongs to")
(defvar *pm4mtl-cs-sampvalid* 0 "1 when *PM4MTL-CS-SAMP* is a sampler of this S#")
(defvar *pm4mtl-cs-samp-made* 0 "compute samplers created")
(defvar *pm4mtl-cs-samp-hits* 0 "dispatches that reused the cached compute sampler")
(defvar *pm4mtl-cs-samp-retired* 0 "compute samplers retired for release after the frames in flight")
(defvar *pm4mtl-cs-samp-freed* 0 "compute samplers released when the presenter closed")
(defvar *pm4mtl-cs-size* 0 "the last kernel's uploaded byte range")
(defvar *pm4mtl-cs-imported* 0 "1 when the last dispatch bound the V#'s guest buffer in place")
(defvar *pm4mtl-cs-cbank-imported* 0 "1 when the last dispatch bound its constant bank in place")
(defvar *pm4mtl-cs-imports* 0 "guest ranges imported in place")
(defvar *pm4mtl-cs-copies* 0 "V# ranges copied into the upload ring")
(defvar *pm4mtl-cs-reason* 0
  "why the last kernel did not run: 1 no program, 2 an instruction was refused, 3 the module did
   not finish, 4 the library or the pipeline did not build, 5 no argument table, 6 the V#'s byte
   range is empty, malformed or beyond PM4MTL-CS-MAX, 7 the upload ring has no room, 8 the constant
   bank's upload has no room, 9 the T# does not describe a texture, 10 the texture's format has no
   Metal format or the texture did not create, 11 the texture upload has no room, 12 a program uses
   both a storage and a sampled T#, 13 the sampler did not create; 0 when it ran")

(defun pm4mtl-cs-sampler (p user)
  "the Metal sampler of USER's S# (words 4..7), from the cache or made -> its handle, or 0 when it
   did not create. A sampler of another S# or device is retired for release after the frames in
   flight"
  (declare (type present p) (type (simple-array u32 (16)) user))
  (let ((same 1) (samp 0))
    (declare (type u32 same) (type u64 samp))
    (unless (and (= *pm4mtl-cs-sampvalid* 1) (= *pm4mtl-cs-sampdev* (pr-device p)))
      (setq same 0))
    (when (= same 1)
      (dotimes (i 4)
        (when (/= (aref *pm4mtl-cs-sampkey* i) (aref user (+ 4 i))) (setq same 0))))
    (when (= same 1)
      (setq *pm4mtl-cs-samp-hits* (+ *pm4mtl-cs-samp-hits* 1))
      (return-from pm4mtl-cs-sampler *pm4mtl-cs-samp*))
    (setq samp (mtl-emit-sampler *present-arena* (pr-device p) *pm4mtl-cs-texgfx* 0))
    (when (= samp 0)
      (return-from pm4mtl-cs-sampler 0))
    ;; the sampler the S# replaced may be read by a frame still in flight: the presenter releases
    ;; it after the frames in flight, not here
    (when (and (= *pm4mtl-cs-sampvalid* 1) (/= *pm4mtl-cs-samp* 0)
               (= *pm4mtl-cs-sampdev* (pr-device p)))
      (when (= (present-retire-object p *pm4mtl-cs-samp*) 1)
        (setq *pm4mtl-cs-samp-retired* (+ *pm4mtl-cs-samp-retired* 1))))
    (dotimes (i 4) (setf (aref *pm4mtl-cs-sampkey* i) (aref user (+ 4 i))))
    (setq *pm4mtl-cs-samp* samp *pm4mtl-cs-sampdev* (pr-device p) *pm4mtl-cs-sampvalid* 1
          *pm4mtl-cs-samp-made* (+ *pm4mtl-cs-samp-made* 1))
    samp))

(defun present-gpu-open (p)
  "the compute caches start empty: the device is new"
  (declare (type present p) (ignore p))
  (setq *pm4mtl-cs-samp* 0 *pm4mtl-cs-sampdev* 0 *pm4mtl-cs-sampvalid* 0
        *pm4mtl-cs-tex* 0 *pm4mtl-cs-texh* 0 *pm4mtl-cs-texdev* 0 *pm4mtl-cs-texhash* 0
        *pm4mtl-cs-texvalid* 0
        *pm4mtl-cs-samp-made* 0 *pm4mtl-cs-samp-hits* 0 *pm4mtl-cs-samp-retired* 0
        *pm4mtl-cs-samp-freed* 0 *pm4mtl-cs-tex-made* 0 *pm4mtl-cs-tex-hits* 0
        *pm4mtl-cs-tex-retired* 0 *pm4mtl-cs-tex-freed* 0
        *pm4mtl-cs-imported* 0 *pm4mtl-cs-cbank-imported* 0
        *pm4mtl-cs-imports* 0 *pm4mtl-cs-copies* 0)
  nil)

(defun present-gpu-close (p)
  "release the cached compute sampler and texture and forget the compute caches: the device is
   closing"
  (declare (type present p))
  (when (and (= *pm4mtl-cs-sampvalid* 1) (/= *pm4mtl-cs-samp* 0)
             (= *pm4mtl-cs-sampdev* (pr-device p)))
    (host-mtlp-release *pm4mtl-cs-samp*)
    (setq *pm4mtl-cs-samp-freed* (+ *pm4mtl-cs-samp-freed* 1)))
  (when (and (= *pm4mtl-cs-texvalid* 1) (/= *pm4mtl-cs-tex* 0)
             (= *pm4mtl-cs-texdev* (pr-device p)))
    (host-mtlp-image-free *pm4mtl-cs-tex*)
    (setq *pm4mtl-cs-tex-freed* (+ *pm4mtl-cs-tex-freed* 1)))
  (setq *pm4mtl-cs-samp* 0 *pm4mtl-cs-sampdev* 0 *pm4mtl-cs-sampvalid* 0
        *pm4mtl-cs-tex* 0 *pm4mtl-cs-texh* 0 *pm4mtl-cs-texdev* 0 *pm4mtl-cs-texhash* 0
        *pm4mtl-cs-texvalid* 0
        *pm4mtl-cs-imported* 0 *pm4mtl-cs-cbank-imported* 0)
  nil)

(defun pm4mtl-cs-range (user)
  "the byte range of the V# in USER: word 2's NUM_RECORDS times word 1's STRIDE -> its bytes, or 0
   when the range is empty, the stride is 0, or it is larger than PM4MTL-CS-MAX"
  (declare (type (simple-array u32 (16)) user))
  (pm4mtl-range user *pm4mtl-cs-max*))

(defun pm4mtl-compute (p at user gx gy gz)
  "the kernel at AT, its sixteen user SGPR words USER, over GX x GY x GZ groups of 8 x 8: the V#'s
   buffer (word 0 its base, word 1 its stride, word 2 its NUM_RECORDS) and, when USER word 8
   gives a 32-bit base, the 4 KiB constant bank uploaded and bound -> the upload offset of the V#'s
   range, which
   PRESENT-UPLOAD-LOCAL reads back, or #xFFFFFFFF when it did not run (the reason is in
   *PM4MTL-CS-REASON*, the last range in *PM4MTL-CS-SIZE*)"
  (declare (type present p) (type u32 at gx gy gz) (type (simple-array u32 (16)) user))
  (let ((n (isel:ps4-program at *pm4mtl-words*)) (sh *pm4mtl-csh*) (bank 0) (cbank 0) (len 0)
        (pipe 0) (base 0) (cbase 0) (blk 0) (cblk 0) (bytes 0)
        (has-tex 0) (tex-kind 0) (tbank 0) (tsample 0) (sbank 0) (samp 0) (tex 0) (texh 0)
        (tcode 0) (tmtl 0) (tw 0) (th 0) (tb 0) (taddr 0) (tblk 0) (texkey-same 1) (thash 0)
        (vaddr 0) (caddr 0))
    (declare (type u32 n len bank cbank cbase blk cblk bytes has-tex tex-kind tbank tsample sbank
                   tex tcode tmtl tw th tb taddr tblk texkey-same)
             (type u64 pipe base texh samp thash vaddr caddr) (type isa.air:air-shader sh))
    (setq *pm4mtl-cs-reason* 0 *pm4mtl-cs-size* 0 *pm4mtl-cs-imported* 0 *pm4mtl-cs-cbank-imported* 0)
    (when (= n 0)
      (setq *pm4mtl-cs-reason* 1)
      (return-from pm4mtl-compute #xFFFFFFFF))
    (setq bytes (pm4mtl-cs-range user))
    (when (= bytes 0)
      (setq *pm4mtl-cs-reason* 6)
      (return-from pm4mtl-compute #xFFFFFFFF))
    ;; USER words 8 and 9 are the constant bank's base: a low word alone is a bank this slice
    ;; uploads, a zero or 64-bit base is no bank, and an SMRD that needs one is refused
    (setq cbase (aref user 8))
    ;; a MIMG in the program means the module takes a texture parameter, and IMAGE_SAMPLE also
    ;; takes a sampler; the format check is the translator's own
    (dotimes (k n)
      (when (= (isa.gcn::gcn-format-of (aref *pm4mtl-words* k)) isel:+gcnfmt-mimg+)
        (setq has-tex 1)
        (let ((op (isa.gcn::gcn-decode (aref *pm4mtl-words* k) 0)))
          (declare (type s32 op))
          (cond ((or (= op isel:+gcnair-imgload+) (= op isel:+gcnair-imgstore+))
                 (setq tex-kind (logior tex-kind 1)))
                ((= (isel:gcnair-sample-op-p op) 1)
                 (setq tex-kind (logior tex-kind 2)))))))
    (when (= tex-kind 3)
      (setq *pm4mtl-cs-reason* 12)
      (return-from pm4mtl-compute #xFFFFFFFF))
    (dotimes (i 16) (setf (aref isel:*gcnair-user* i) (aref user i)))
    (isa.air::ais-begin-compute sh)
    (setq bank (isa.air::ais-add-param sh isa.air::+ap-buf-dev-rw+ isa.air::+aty-ptr-i32-dev+ 0 0))
    (when (and (/= cbase 0) (= (aref user 9) 0))
      (setq cbank (isa.air::ais-add-param sh isa.air::+ap-buf-dev-rw+ isa.air::+aty-ptr-i32-dev+ 1 0)))
    (when (= (logand tex-kind 1) 1)
      (setq tbank (isa.air::ais-add-param sh isa.air::+ap-tex2d-rw+ isa.air::+aty-ptr-i32-dev+ 0 0)))
    (when (= (logand tex-kind 2) 2)
      (setq tsample (isa.air::ais-add-param sh isa.air::+ap-tex2d-sample+
                                              isa.air::+aty-ptr-i32-dev+ 0 0)
            sbank (isa.air::ais-add-param sh isa.air::+ap-sampler+ isa.air::+aty-ptr-i8-const+ 0 0)))
    ;; stage 2 is compute: no export, and the translator takes the store this kernel makes
    (let ((r (isel:gcn-air-program sh *pm4mtl-words* n 2 bank
                                   isa.air::+aty-i32+ isa.air::+aty-ptr-i32-dev+ 1 cbank 4 tbank 2
                                   tsample sbank 1)))
      (declare (type u32 r))
      (when (/= r 0)
        (setq *pm4mtl-cs-reason* 2 *pm4mtl-refused* isel:*gcnair-refused*)
        (return-from pm4mtl-compute #xFFFFFFFF)))
    (setq len (isa.air::ais-finish sh))
    (when (= len 0)
      (setq *pm4mtl-cs-reason* 3)
      (return-from pm4mtl-compute #xFFFFFFFF))
    (setq pipe (present-mtl-compute-program *present-arena* (pr-device p) sh))
    (when (= pipe 0)
      (setq *pm4mtl-cs-reason* 4)
      (return-from pm4mtl-compute #xFFFFFFFF))
    (unless (and (/= *pm4mtl-cs-table* 0) (= *pm4mtl-cs-dev* (pr-device p)))
      (setq *pm4mtl-cs-table* (host-mtlp-argument-table 2 1 1)
            *pm4mtl-cs-dev* (pr-device p)))
    (when (= *pm4mtl-cs-table* 0)
      (setq *pm4mtl-cs-reason* 5)
      (return-from pm4mtl-compute #xFFFFFFFF))
    (present-frame p)
    (setq base (aref user 0))   ; the V#'s base is its first word; word 1 holds the stride
    (setq vaddr (present-guest-import-address base bytes))
    (when (/= vaddr 0)
      (setq *pm4mtl-cs-size* bytes *pm4mtl-cs-imported* 1
            *pm4mtl-cs-imports* (+ *pm4mtl-cs-imports* 1)))
    (when (= vaddr 0)
      (present-upload-room p bytes)
      (setq blk (present-align p))
      (when (> (+ blk bytes) (pr-upload-size p))
        (setq *pm4mtl-cs-reason* 7)
        (return-from pm4mtl-compute #xFFFFFFFF))
      (host-mtlp-put-guest (present-upload-local p blk) base bytes 0)
      (setf (pr-upload p) (+ blk bytes)
            *pm4mtl-cs-size* bytes
            *pm4mtl-cs-copies* (+ *pm4mtl-cs-copies* 1))
      (setq vaddr (+ (present-upload-buffer-of p blk) (present-upload-local p blk))))
    ;; the constant bank, from the 32-bit base in USER word 8, at argument-table slot 1. Without
    ;; one the slot takes the V#'s address: the module has no second parameter to read it
    (unless (= cbank 0)
      (setq caddr (present-guest-import-address cbase *pm4mtl-cs-cbank-bytes*))
      (when (/= caddr 0)
        (setq *pm4mtl-cs-cbank-imported* 1
              *pm4mtl-cs-imports* (+ *pm4mtl-cs-imports* 1)))
      (when (= caddr 0)
        (present-upload-room p *pm4mtl-cs-cbank-bytes*)
        (setq cblk (present-align p))
        (when (> (+ cblk *pm4mtl-cs-cbank-bytes*) (pr-upload-size p))
          (setq *pm4mtl-cs-reason* 8)
          (return-from pm4mtl-compute #xFFFFFFFF))
        (host-mtlp-put-guest (present-upload-local p cblk) cbase *pm4mtl-cs-cbank-bytes* 0)
        (setf (pr-upload p) (+ cblk *pm4mtl-cs-cbank-bytes*))
        (setq caddr (+ (present-upload-buffer-of p cblk) (present-upload-local p cblk)))))
    (host-mtlp-compute-address
     *pm4mtl-cs-table* 1
     (if (= cbank 0) vaddr caddr))
    ;; the T# at USER 8..15 and the S# at USER 4..7: their gfx units, a Metal texture of the T#'s
    ;; format, and a sampler. The texture is cached by the T#'s eight words and the hash of its
    ;; guest bytes: a later dispatch of the same T# reads what an earlier one wrote, and a changed
    ;; guest texture makes a new image and retires the old one
    (when (= isel:*gcnair-used-tex* 1)
      (dotimes (i 8) (setf (aref *pm4mtl-cs-teximg* i) (aref user (+ 8 i))))
      (dotimes (i 4) (setf (aref *pm4mtl-cs-teximg* (+ 8 i)) (aref user (+ 4 i))))
      (when (= (gcn-derive-image *pm4mtl-cs-texgfx* 0 *pm4mtl-cs-teximg* 0 0) 0)
        (setq *pm4mtl-cs-reason* 9)
        (return-from pm4mtl-compute #xFFFFFFFF))
      (when (= (logand tex-kind 2) 2)
        (setq samp (pm4mtl-cs-sampler p user))
        (when (= samp 0)
          (setq *pm4mtl-cs-reason* 13)
          (return-from pm4mtl-compute #xFFFFFFFF))
        (host-mtlp-compute-sampler *pm4mtl-cs-table* 0 samp))
      (setq tcode (gfx-ref *pm4mtl-cs-texgfx* texture 0 format)
            tw (gfx-ref *pm4mtl-cs-texgfx* texture 0 width)
            th (gfx-ref *pm4mtl-cs-texgfx* texture 0 height)
            taddr (gfx-ref *pm4mtl-cs-texgfx* texture 0 address)
            tmtl (mtl-format-of tcode :texture))
      (when (or (= tmtl 0) (= tw 0) (= th 0))
        (setq *pm4mtl-cs-reason* 10)
        (return-from pm4mtl-compute #xFFFFFFFF))
      (setq tb (* (gcn-format-bytes tcode) tw th)
            thash (present-texture-hash (wrap 32 taddr) tb))
      (unless (and (= *pm4mtl-cs-texvalid* 1) (= *pm4mtl-cs-texdev* (pr-device p)))
        (setq texkey-same 0))
      (dotimes (i 8)
        (when (/= (aref *pm4mtl-cs-texkey* i) (aref user (+ 8 i)))
          (setq texkey-same 0)))
      (when (/= thash *pm4mtl-cs-texhash*)
        (setq texkey-same 0))
      (if (= texkey-same 1)
          (setq tex *pm4mtl-cs-tex* texh *pm4mtl-cs-texh*
                *pm4mtl-cs-tex-hits* (+ *pm4mtl-cs-tex-hits* 1))
          (progn
            ;; room for the guest bytes is tested before the image exists: a refused upload
            ;; leaves no texture behind
            (present-upload-room p tb)
            (setq tblk (present-align p))
            (when (> (+ tblk tb) (pr-upload-size p))
              (setq *pm4mtl-cs-reason* 11)
              (return-from pm4mtl-compute #xFFFFFFFF))
            (setq tex (host-mtlp-texture tw th 1 1 1 tmtl (if (= (logand tex-kind 2) 2) 0 2)))
            (when (= tex 0)
              (setq *pm4mtl-cs-reason* 10)
              (return-from pm4mtl-compute #xFFFFFFFF))
            (setq texh (host-mtlp-image-handle tex))
            (host-mtlp-put-guest (present-upload-local p tblk) taddr tb 0)
            (setf (pr-upload p) (+ tblk tb))
            (host-mtlp-texture-copy tex 0 0 tw th 1 (* tw (gcn-format-bytes tcode))
                                    (present-upload-local p tblk))
            ;; the image the T# replaced may still be read by a frame in flight: the presenter
            ;; frees it after those frames, or at once when its list is full
            (when (and (= *pm4mtl-cs-texvalid* 1) (/= *pm4mtl-cs-tex* 0)
                       (= *pm4mtl-cs-texdev* (pr-device p)))
              (if (= (present-retire-image p *pm4mtl-cs-tex*) 1)
                  (setq *pm4mtl-cs-tex-retired* (+ *pm4mtl-cs-tex-retired* 1))
                  (progn
                    (host-mtlp-image-free *pm4mtl-cs-tex*)
                    (setq *pm4mtl-cs-tex-freed* (+ *pm4mtl-cs-tex-freed* 1)))))
            (dotimes (i 8) (setf (aref *pm4mtl-cs-texkey* i) (aref user (+ 8 i))))
            (setq *pm4mtl-cs-tex* tex *pm4mtl-cs-texh* texh
                  *pm4mtl-cs-texdev* (pr-device p) *pm4mtl-cs-texvalid* 1
                  *pm4mtl-cs-texhash* thash
                  *pm4mtl-cs-tex-made* (+ *pm4mtl-cs-tex-made* 1)))))
    (present-dispatch-address p pipe *pm4mtl-cs-table* vaddr texh 0 0 gx gy gz)
    (when (or (= *pm4mtl-cs-imported* 1) (= *pm4mtl-cs-cbank-imported* 1))
      ;; an import has no snapshot: the CPU waits for this submission before writing guest memory
      ;; again (the buffer plan's :wait-before-cpu-write)
      (present-flush p))
    blk))

(defun pm4pair:present-ps4-dispatch (lvp)
  "the dispatch LVP's registers say, through the presenter's Metal path"
  (declare (type lvp lvp))
  (let ((p *present*))
    (when (= (pr-open p) 0) (return-from pm4pair:present-ps4-dispatch nil))
    (dotimes (i 16)
      (setf (aref *pm4mtl-cs-user* i)
            (pm4-reg lvp (+ isa.pm4::+compute-user-data-0+ i))))
    (unless (= (pm4mtl-compute p (isel:ps4-program-address lvp isa.pm4::+compute-pgm-lo+)
                               *pm4mtl-cs-user* (lvp-dispatch-x lvp) (lvp-dispatch-y lvp)
                               (lvp-dispatch-z lvp))
               #xFFFFFFFF)
      (setq *ps4-dispatches* (+ *ps4-dispatches* 1))))
  nil)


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
      (pm4mtl-present p (lvp-gfx lvp) (lvp-draw-count lvp) (lvp-draw-index lvp) vs fs
                      (lvp-index-base lvp) (lvp-index-type lvp) (lvp-draw-first lvp))))
  nil)

