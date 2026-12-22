;;;; mtlgfx.lisp - a guest's draws on Metal 4: programs, textures, uniform data and vertices, for any guest's core:gfx.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The PRESENT-REPLAY-* interface that vkgfx.lisp gives on Vulkan, over mtlframe.lisp. It names no guest: the
;;;; machine lifts its programs into core:grv, and src/isel/grvair.lisp makes AIR of the graph.
;;;;
;;;;   programs   core's cache (core/gfx/progs.lisp); a module is an MTLFunction of the library made from the AIR
;;;;   textures   an image for each (address, key), its guest bytes hashed once a frame; a tiled or swizzled
;;;;              layout is undone on the GPU by a compute shader (detilebody.lisp -> sxgrv.lisp -> grvair.lisp)
;;;;   binding    texture and sampler unit U at slot U of the fragment stage; units 16 to 19 are the vertex
;;;;              stage's, at its slots 0 to 3; the uniform block at buffer +AIR-DATA-BUFFER-SLOT+
;;;;   colour     a program that reads its pixel's colour has [[color(0)]] (tile memory): no view, no barrier
;;;;   viewport   the abstract state's y goes down with NDC y; Metal's NDC y goes up, so the viewport is turned
;;;;
;;;; Loaded after src/isel/grvair.lisp (src/isel/files.cmake).

(in-package :present)

(defmacro +mgx-textures+ () 512)
(defmacro +mgx-views+ () 1024)
(defmacro +mgx-samplers+ () 128)
(defmacro +mgx-probes+ () 8)

(defstruct (mtlgfx (:conc-name mgx-))
  (draws 0 :type u32)
  (skips 0 :type u32)
  (why-count (make-array 9 :element-type 'u32 :initial-element 0) :type (simple-array u32 (9)))
  (made 0 :type u32)
  (failed 0 :type u32)
  (tex-address (make-array 512 :element-type 'u32 :initial-element 0) :type (simple-array u32 (512)))
  (tex-key (make-array 512 :element-type 'u64 :initial-element 0) :type (simple-array u64 (512)))
  (tex-hash (make-array 512 :element-type 'u64 :initial-element 0) :type (simple-array u64 (512)))
  (tex-frame (make-array 512 :element-type 'u32 :initial-element 0) :type (simple-array u32 (512)))
  (tex-image (make-array 512 :element-type 'u32 :initial-element 0) :type (simple-array u32 (512)))
  (tex-format (make-array 512 :element-type 'u32 :initial-element 0) :type (simple-array u32 (512)))
  (tex-stat (make-array 7 :element-type 'u32 :initial-element 0) :type (simple-array u32 (7)))
  (view-texture (make-array 1024 :element-type 'u64 :initial-element 0) :type (simple-array u64 (1024)))
  (view-key (make-array 1024 :element-type 'u64 :initial-element 0) :type (simple-array u64 (1024)))
  (view-handle (make-array 1024 :element-type 'u64 :initial-element 0) :type (simple-array u64 (1024)))
  (view-next 0 :type u32)
  (sampler-key (make-array 128 :element-type 'u64 :initial-element 0) :type (simple-array u64 (128)))
  (sampler-handle (make-array 128 :element-type 'u64 :initial-element 0) :type (simple-array u64 (128)))
  (sampler-next 0 :type u32)
  (dummy 0 :type u32)
  (detile-pipe 0 :type u64)
  (detile-table 0 :type u64)
  (gfx (make-gfx) :type gfx)
  (iface (make-shade-iface) :type shade-iface))

(declaim (type mtlgfx *mtlgfx*))
(defparameter *mtlgfx* (make-mtlgfx))

;; what TEX-STAT counts
(defmacro +mgx-tex-count+ () 0)
(defmacro +mgx-tex-uploads+ () 1)
(defmacro +mgx-tex-dispatches+ () 2)
(defmacro +mgx-tex-hits+ () 3)
(defmacro +mgx-tex-rtt+ () 4)
(defmacro +mgx-tex-full+ () 5)
(defmacro +mgx-tex-failed+ () 6)

(defmacro mgx-count (which)
  `(setf (aref (mgx-tex-stat *mtlgfx*) (,which)) (+ (aref (mgx-tex-stat *mtlgfx*) (,which)) 1)))

(defun mgx-forget (c)
  "every cached handle and count of C forgotten (nothing released)"
  (declare (type mtlgfx c))
  (setf (mgx-draws c) 0 (mgx-skips c) 0 (mgx-made c) 0 (mgx-failed c) 0 (mgx-dummy c) 0
        (mgx-detile-pipe c) 0 (mgx-detile-table c) 0
        (mgx-view-next c) 0 (mgx-sampler-next c) 0)
  (dotimes (i 9) (setf (aref (mgx-why-count c) i) 0))
  (dotimes (i 7) (setf (aref (mgx-tex-stat c) i) 0))
  (dotimes (i (+mgx-textures+))
    (setf (aref (mgx-tex-address c) i) 0 (aref (mgx-tex-key c) i) 0 (aref (mgx-tex-image c) i) 0
          (aref (mgx-tex-frame c) i) 0))
  (dotimes (i (+mgx-views+))
    (setf (aref (mgx-view-texture c) i) 0 (aref (mgx-view-key c) i) 0 (aref (mgx-view-handle c) i) 0))
  (dotimes (i (+mgx-samplers+))
    (setf (aref (mgx-sampler-key c) i) 0 (aref (mgx-sampler-handle c) i) 0))
  nil)

(defun present-gpu-open (p)
  "the draw layer's caches, empty, as the presenter opens"
  (declare (type present p) (ignorable p))
  (mgx-forget *mtlgfx*)
  (progs-reset)
  (rtcache-reset)
  nil)

(defun present-gpu-close (p)
  "the draw layer's objects released, as the presenter closes (the GPU is done)"
  (declare (type present p) (ignorable p))
  (let ((c *mtlgfx*))
    (dotimes (i (+mgx-views+))
      (unless (= (aref (mgx-view-handle c) i) 0) (host-mtlp-release (aref (mgx-view-handle c) i))))
    (dotimes (i (+mgx-samplers+))
      (unless (= (aref (mgx-sampler-handle c) i) 0) (host-mtlp-release (aref (mgx-sampler-handle c) i))))
    (dotimes (i (+mgx-textures+))
      (unless (= (aref (mgx-tex-image c) i) 0) (host-mtlp-image-free (aref (mgx-tex-image c) i))))
    (unless (= (mgx-dummy c) 0) (host-mtlp-image-free (mgx-dummy c)))
    (unless (= (mgx-detile-pipe c) 0) (host-mtlp-release (mgx-detile-pipe c)))
    (unless (= (mgx-detile-table c) 0) (host-mtlp-release (mgx-detile-table c)))
    (dotimes (i (+progs-entries+))
      (unless (= (progs-handle i) 0) (host-mtlp-release (progs-handle i))))
    (progs-reset)
    (rtcache-reset)
    (mgx-forget c))
  nil)

(defun mgx-retire (p handle)
  "HANDLE released once the frames that may use it are done"
  (declare (type present p) (type u64 handle))
  (when (and (/= handle 0) (= (present-retire-object p handle) 0))
    (host-write-string "present: the retirement ring is full; a Metal object is kept until the end")
    (host-newline))
  nil)

;;; ---- the hooks of core/gfx/drawdata.lisp ------------------------------------------------------------------

(defmacro present-put32 (at v) `(host-mtlp-put32 ,at ,v))
(defmacro present-put-guest (at ea bytes swap) `(host-mtlp-put-guest ,at ,ea ,bytes ,swap))
(defmacro present-get-guest (ea at bytes swap) `(host-mtlp-get-guest-rect ,ea ,at ,bytes 1 ,bytes ,swap))
(defmacro present-surface-transform (code) `(mtl-format-transform ,code :color))

(defmacro present-mtl-uput (bytes base off val)
  "BYTES (1, 2, 4 or 8) of VAL to the upload buffer at BASE + OFF"
  (ecase bytes
    (1 `(host-mtlp-put8 (+ ,base ,off) ,val))
    (2 `(host-mtlp-put16 (+ ,base ,off) ,val))
    (4 `(host-mtlp-put32 (+ ,base ,off) ,val))
    (8 `(let ((v64 ,val))
          (host-mtlp-put32 (+ ,base ,off) (ldb (byte 32 0) v64))
          (host-mtlp-put32 (+ ,base ,off 4) (ldb (byte 32 32) v64))))))

(defmacro present-mtl-convert-le (use code src dst n gbytes hbytes)
  `(present-convert-le (mtl-format-transform mtl-repack host-mtlp-put-guest present-mtl-uput)
                       ,use ,code ,src ,dst ,n ,gbytes ,hbytes))

(defun present-upload-address (p at)
  "the GPU address of offset AT of the upload space"
  (declare (type present p) (type u32 at))
  (the u64 (+ (present-upload-buffer-of p at) (present-upload-local p at))))

(defun present-data-begin (p)
  (declare (type present p))
  (present-upload-room p 512)
  (let ((at (logand (+ (pr-upload p) 255) (lognot 255))))
    (declare (type u32 at))
    (if (> (+ at 256) (pr-upload-size p)) #xFFFFFFFF at)))

(defun present-data-bind (p at)
  (declare (type present p) (type u32 at))
  (setf (pr-data-buffer p) (present-upload-address p at))
  nil)

(defun present-stream-format (code)
  "the MTLPixelFormat whose channels a vertex of guest format CODE has, 0 when Metal has no such vertex format"
  (declare (type u32 code))
  (let ((f (mtl-format-of code :vertex)))
    (declare (type u32 f))
    (if (or (= f 0) (= (mtl-vertex-format-of f) 0)) 0 f)))

(defun present-stream-begin (pg)
  (declare (type gfx pg))
  (dotimes (i 16)
    (setf (gfx-ref pg vertex-attribute i enable) 0 (gfx-ref pg vertex-buffer i buffer) 0
          (gfx-ref pg vertex-binding i stride) 0))
  nil)

(defmacro present-stream-bytes (code)
  "the bytes from one staged element of format CODE to the next: Metal takes multiples of 4"
  `(logand (+ (mtl-format-host-bytes ,code :vertex) 3) #xFFFFFFFC))

(defun present-stream-stage (p code base n stride gbytes)
  "N elements of format CODE, STRIDE apart from BASE, into the upload space -> offset, or #xFFFFFFFF"
  (declare (type present p) (type u32 code base n stride gbytes))
  (let ((at (present-align p)) (hs (present-stream-bytes code)))
    (declare (type u32 at hs))
    (when (> (+ at (the u64 (* n hs))) (pr-upload-size p))
      (return-from present-stream-stage #xFFFFFFFF))
    (dotimes (v n)
      (present-mtl-convert-le :vertex code (wrap 32 (+ base (* v stride))) (+ at (* v hs)) 1 gbytes hs))
    (setf (pr-upload p) (+ at (* n hs)))
    at))

(defun present-stream-bind (pg loc at code stride instanced)
  (declare (type gfx pg) (type u8 loc instanced) (type u32 at code stride) (ignore stride))
  (setf (gfx-ref pg vertex-attribute loc enable) 1 (gfx-ref pg vertex-attribute loc binding) loc
        (gfx-ref pg vertex-attribute loc format) (present-stream-format code)
        (gfx-ref pg vertex-attribute loc offset) 0
        (gfx-ref pg vertex-binding loc stride) (present-stream-bytes code)
        (gfx-ref pg vertex-binding loc input-rate)
        (if (= instanced 1) (gfx-code input-rate instance) (gfx-code input-rate vertex))
        (gfx-ref pg vertex-binding loc divisor) 1
        (gfx-ref pg vertex-buffer loc buffer) (present-upload-address *present* at))
  nil)

(defun present-stream-end (pg)
  (declare (type gfx pg))
  (setf (gfx-ref pg vertex-binding count) 16)
  nil)

;;; ---- programs ------------------------------------------------------------------------------------------------

(defmacro present-replay-iface () "the SHADE-IFACE a program's translation fills in" `(mgx-iface *mtlgfx*))
(defun present-replay-local-read-p () "a fragment program reads its pixel's colour in tile memory" 1)
(defun present-replay-depth-form (prefix verbose)
  "0: the depth transform is in the vertex program (Metal's viewport has only 0 to 1)"
  (declare (type string prefix) (type u32 verbose) (ignore prefix verbose))
  0)

(defun mgx-compile (p f)
  "the active core:grv graph, whose stage is SHADE-IFACE F's -> an MTLFunction, or 0"
  (declare (type present p) (type shade-iface f))
  (if (= (isel:grvair-compile-iface f) 0)
      0
      (present-mtl-program *present-arena* (pr-device p) (sif-stage f) isel:*ga-sh*)))

(defmacro present-replay-progs-module
    ((p addr size stage key &key (nunits 0) translate on-fail unit-var unit-words-form))
  "the program at ADDR for STAGE (0 vertex, 1 fragment) under KEY, from the cache or made by TRANSLATE (1 when the
   graph is built) -> its slot + 1, or 0"
  (let ((pv (gensym "P")) (av (gensym "ADDR")) (sv (gensym "SZ")) (stv (gensym "ST")) (kv (gensym "KEY"))
        (bytes (gensym "BYTES")) (hash (gensym "HASH")) (found (gensym "FOUND")) (h (gensym "H"))
        (f (gensym "F")) (slot (gensym "SLOT")) (c (gensym "C")))
    `(block replay-pmod
       (let* ((,c *mtlgfx*) (,pv ,p) (,av ,addr) (,sv ,size) (,stv ,stage) (,kv ,key)
              (,bytes (min 65536 (max 16 ,sv))) (,hash (present-mix (host-mem-hash ,av ,bytes) ,sv))
              (,found (progs-find ,av 0 ,stv ,kv)))
         (declare (type mtlgfx ,c) (type present ,pv) (type u32 ,av ,sv ,bytes ,found) (type u8 ,stv)
                  (type u64 ,kv ,hash))
         (when (and (< ,found (+progs-entries+)) (= (progs-check ,found ,hash ,bytes) 1))
           (return-from replay-pmod (if (= (progs-handle ,found) 0) 0 (+ ,found 1))))
         (let* ((,f (present-replay-iface)) (,h (if (= ,translate 1) (mgx-compile ,pv ,f) 0)))
           (declare (type shade-iface ,f) (type u64 ,h))
           (if (= ,h 0)
               (progn (setf (mgx-failed ,c) (+ (mgx-failed ,c) 1)) ,@(when on-fail `(,on-fail)))
               (setf (mgx-made ,c) (+ (mgx-made ,c) 1)))
           (let ((,slot (progs-store ,av 0 ,stv ,kv ,hash ,av (max 16 ,sv) ,h (sif-in-used ,f)
                                     (logior (sif-sampler-used ,f) (ash (sif-reads-color ,f) 32)))))
             (declare (type u32 ,slot))
             (mgx-retire ,pv *progs-evicted*)
             ,@(when unit-var
                 `((dotimes (,unit-var ,nunits) (progs-set-unit ,slot ,unit-var ,unit-words-form))))
             (if (= ,h 0) 0 (+ ,slot 1))))))))

;;; ---- textures ------------------------------------------------------------------------------------------------

(define-present-tex-swizzle present-tex-swizzle mtl-texture-channel)

(defun mgx-view-drop (p texture)
  "the views of TEXTURE retired"
  (declare (type present p) (type u64 texture))
  (let ((c *mtlgfx*))
    (dotimes (i (+mgx-views+))
      (when (= (aref (mgx-view-texture c) i) texture)
        (mgx-retire p (aref (mgx-view-handle c) i))
        (setf (aref (mgx-view-texture c) i) 0 (aref (mgx-view-handle c) i) 0))))
  nil)

(defun mgx-view (p image format type swizzle levels layers)
  "a view of IMAGE -> handle or 0. A view keeps its texture alive, so a texture's handle names it for as long as
   the view is here"
  (declare (type present p) (type u32 image format type swizzle levels layers))
  (let* ((c *mtlgfx*) (texture (host-mtlp-image-handle image))
         (key (present-mix (present-mix (logior format (ash swizzle 32)) type) (logior levels (ash layers 16)))))
    (declare (type mtlgfx c) (type u64 texture key))
    (when (= texture 0) (return-from mgx-view 0))
    (dotimes (i (+mgx-views+))
      (when (and (= (aref (mgx-view-texture c) i) texture) (= (aref (mgx-view-key c) i) key))
        (return-from mgx-view (aref (mgx-view-handle c) i))))
    (let ((h (mtl-emit-texture-view *present-arena* (pr-device p) texture format type swizzle levels layers))
          (i (mgx-view-next c)))
      (declare (type u64 h) (type u32 i))
      (mtla-reset *present-arena*)
      (unless (= h 0)
        (mgx-retire p (aref (mgx-view-handle c) i))
        (setf (aref (mgx-view-texture c) i) texture (aref (mgx-view-key c) i) key (aref (mgx-view-handle c) i) h
              (mgx-view-next c) (mod (+ i 1) (+mgx-views+))))
      h)))

(defun mgx-sampler (p g u)
  "the MTLSamplerState of G's sampler U -> handle or 0"
  (declare (type present p) (type gfx g) (type u8 u))
  (let ((c *mtlgfx*) (key (present-sampler-key g u)))
    (declare (type mtlgfx c) (type u64 key))
    (dotimes (i (+mgx-samplers+))
      (when (and (= (aref (mgx-sampler-key c) i) key) (/= (aref (mgx-sampler-handle c) i) 0))
        (return-from mgx-sampler (aref (mgx-sampler-handle c) i))))
    (let ((h (mtl-emit-sampler *present-arena* (pr-device p) g u)) (i (mgx-sampler-next c)))
      (declare (type u64 h) (type u32 i))
      (mtla-reset *present-arena*)
      (unless (= h 0)
        (mgx-retire p (aref (mgx-sampler-handle c) i))
        (setf (aref (mgx-sampler-key c) i) key (aref (mgx-sampler-handle c) i) h
              (mgx-sampler-next c) (mod (+ i 1) (+mgx-samplers+))))
      h)))

(defun mgx-dummy-view (p)
  "a view of one black texel, for a unit with no texture"
  (declare (type present p))
  (let ((c *mtlgfx*) (rgba (mtl-value MTLPixelFormatRGBA8Unorm)))
    (declare (type mtlgfx c) (type u32 rgba))
    (when (= (mgx-dummy c) 0)
      (present-end-pass p)
      (let ((at (present-upload-block p 4)) (image (host-mtlp-texture 1 1 1 1 1 rgba 0)))
        (declare (type u32 at image))
        (unless (or (= at #xFFFFFFFF) (= image 0))
          (host-mtlp-put32 at 0)
          (host-mtlp-texture-copy image 0 0 1 1 1 4 at)
          (setf (mgx-dummy c) image))))
    (mgx-view p (mgx-dummy c) rgba (mtl-value MTLTextureType2D)
              (logior (gfx-code component-swizzle r) (ash (gfx-code component-swizzle g) 8)
                      (ash (gfx-code component-swizzle b) 16) (ash (gfx-code component-swizzle a) 24))
              1 1)))

(defun mgx-tex-find (address key)
  "the slot of (ADDRESS, KEY), else the slot it takes: a free one, or the one used the longest time ago"
  (declare (type u32 address) (type u64 key))
  (let* ((c *mtlgfx*) (h (wrap 32 (logxor key (ash key -32) (ash address -8)))) (pick #xFFFFFFFF))
    (declare (type mtlgfx c) (type u32 h pick))
    (dotimes (k (+mgx-probes+))
      (let ((i (logand (+ h k) (- (+mgx-textures+) 1))))
        (declare (type u32 i))
        (when (and (/= (aref (mgx-tex-image c) i) 0) (= (aref (mgx-tex-address c) i) address)
                   (= (aref (mgx-tex-key c) i) key))
          (return-from mgx-tex-find i))
        (when (or (= pick #xFFFFFFFF)
                  (and (/= (aref (mgx-tex-image c) pick) 0)
                       (or (= (aref (mgx-tex-image c) i) 0)
                           (< (aref (mgx-tex-frame c) i) (aref (mgx-tex-frame c) pick)))))
          (setq pick i))))
    pick))

(defun mgx-tex-drop (p i)
  "slot I's image and its views retired"
  (declare (type present p) (type u32 i))
  (let* ((c *mtlgfx*) (image (aref (mgx-tex-image c) i)))
    (declare (type mtlgfx c) (type u32 image))
    (unless (= image 0)
      (mgx-view-drop p (host-mtlp-image-handle image))
      (when (= (present-retire-image p image) 0)
        (present-flush p)                  ; the list is full: the frame's work done, the image is no one's
        (host-mtlp-image-free image)
        (present-frame p))
      (setf (aref (mgx-tex-image c) i) 0 (aref (mgx-tex-address c) i) 0 (aref (mgx-tex-key c) i) 0)))
  nil)

(defmacro present-replay-ensure-cube-tex
    ((p g u addr key hash-bytes image-var &key (clut-addr 0) (clut-bytes 0)) upload-form)
  "the image of G's 2D or cube texture U, uploaded by UPLOAD-FORM (0 ok, 1 no room, 2 refused) when its guest bytes
   changed -> slot + 1, or 0"
  (let ((pv (gensym "P")) (gv (gensym "G")) (uv (gensym "U")) (c (gensym "C")) (av (gensym "ADDR")) (kv (gensym "KEY"))
        (hb (gensym "HB")) (ca (gensym "CA")) (f (gensym "F")) (i (gensym "I")) (h (gensym "H")) (r (gensym "R"))
        (now (gensym "NOW")) (code (gensym "CODE")) (cube (gensym "CUBE")) (fresh (gensym "FRESH")))
    `(block replay-tex
       (let* ((,pv ,p) (,gv ,g) (,uv ,u) (,c *mtlgfx*) (,av ,addr) (,kv ,key) (,hb ,hash-bytes) (,ca ,clut-addr)
              (,code (gfx-ref ,gv texture ,uv format)) (,f (mtl-format-of ,code :texture))
              (,now (+ (pr-frames ,pv) 1)) (,cube (= (gfx-ref ,gv texture ,uv kind) (gfx-code texture-kind cube)))
              (,i 0) (,fresh 0))
         (declare (type present ,pv) (type gfx ,gv) (type u8 ,uv) (type mtlgfx ,c)
                  (type u32 ,av ,hb ,ca ,code ,f ,now ,i ,fresh) (type u64 ,kv))
         (when (= ,f 0)
           (present-texture-no-format (pr-refusal ,pv) ,code 0)
           (return-from replay-tex 0))
         (setq ,i (mgx-tex-find ,av ,kv))
         (when (and (/= (aref (mgx-tex-image ,c) ,i) 0) (= (aref (mgx-tex-address ,c) ,i) ,av)
                    (= (aref (mgx-tex-key ,c) ,i) ,kv) (= (aref (mgx-tex-frame ,c) ,i) ,now))
           (mgx-count +mgx-tex-hits+)
           (return-from replay-tex (+ ,i 1)))
         (let ((,h (present-texture-hash ,av ,hb)))
           (declare (type u64 ,h))
           (unless (= ,ca 0) (setq ,h (present-mix ,h (host-mem-hash ,ca ,clut-bytes))))
           (unless (and (/= (aref (mgx-tex-image ,c) ,i) 0) (= (aref (mgx-tex-address ,c) ,i) ,av)
                        (= (aref (mgx-tex-key ,c) ,i) ,kv))
             (mgx-tex-drop ,pv ,i)
             (let ((,image-var (host-mtlp-texture (gfx-ref ,gv texture ,uv width) (gfx-ref ,gv texture ,uv height) 1
                                                  (if ,cube 6 1) (gfx-ref ,gv texture ,uv levels) ,f 0)))
               (declare (type u32 ,image-var))
               (when (= ,image-var 0) (return-from replay-tex 0))
               (setf (aref (mgx-tex-image ,c) ,i) ,image-var (aref (mgx-tex-address ,c) ,i) ,av
                     (aref (mgx-tex-key ,c) ,i) ,kv (aref (mgx-tex-format ,c) ,i) ,f)
               (setq ,fresh 1)
               (mgx-count +mgx-tex-count+)))
           (setf (aref (mgx-tex-frame ,c) ,i) ,now)
           (when (and (= ,fresh 0) (= (aref (mgx-tex-hash ,c) ,i) ,h))
             (mgx-count +mgx-tex-hits+)
             (return-from replay-tex (+ ,i 1)))
           (setf (aref (mgx-tex-hash ,c) ,i) ,h)
           (present-end-pass ,pv)
           (let* ((,image-var (aref (mgx-tex-image ,c) ,i)) (,r ,upload-form))
             (declare (type u32 ,image-var ,r))
             (cond ((= ,r 0) (mgx-count +mgx-tex-uploads+))
                   ((= ,r 1)
                    ;; no room this frame: what is there is drawn, the next frame uploads it
                    (setf (aref (mgx-tex-hash ,c) ,i) (logxor ,h 1)) (mgx-count +mgx-tex-full+))
                   (t (mgx-tex-drop ,pv ,i) (return-from replay-tex 0))))
           (+ ,i 1))))))

(defun present-replay-tex-finish-upload (image) (declare (type u32 image) (ignore image)) nil)

(defun mgx-prepare-unit (p g u slot)
  "unit U's view and sampler: a render target's image, texture SLOT - 1, or the black texel"
  (declare (type present p) (type gfx g) (type u8 u) (type u32 slot))
  (let* ((c *mtlgfx*) (on (= (gfx-ref g texture u enable) 1)) (view 0)
         (target (if on (present-color-target-at p (gfx-ref g texture u address)) 0)))
    (declare (type mtlgfx c) (type u32 target) (type u64 view))
    (cond ((/= target 0)
           (let ((image (aref (pr-target-image p) (- target 1))))
             (declare (type u32 image))
             ;; its pass ends before it is sampled
             (dotimes (i 4)
               (when (= (aref (pr-pass-color p) i) image) (present-end-pass p)))
             (mgx-count +mgx-tex-rtt+)
             (setq view (mgx-view p image (present-surface-mtl-format (aref (pr-target-format p) (- target 1)))
                                  (mtl-value MTLTextureType2D) (present-tex-swizzle 0 g u 1) 1 1))))
          ((/= slot 0)
           (let* ((f (aref (mgx-tex-format c) (- slot 1))) (cube (= (gfx-ref g texture u kind) (gfx-code texture-kind cube)))
                  (srgb (if (= (gfx-ref g texture u srgb) 7) (mtl-srgb-format f) 0)))
             (declare (type u32 f srgb))
             (setq view (mgx-view p (aref (mgx-tex-image c) (- slot 1)) (if (/= srgb 0) srgb f)
                                  (if cube (mtl-value MTLTextureTypeCube) (mtl-value MTLTextureType2D))
                                  (present-tex-swizzle (gfx-ref g texture u format) g u 0)
                                  (gfx-ref g texture u levels) (if cube 6 1)))))
          (t (mgx-count +mgx-tex-failed+)))
    (when (= view 0) (setq view (mgx-dummy-view p)))
    (setf (aref (pr-tex-views p) u) view (aref (pr-tex-samplers p) u) (mgx-sampler p g u)))
  nil)

(defmacro present-replay-prepare-masked-textures ((p g mask nunits u-var) derive-form tex-image-form)
  "every unit U in MASK (< NUNITS) made ready for the draw -> MASK"
  (let ((pv (gensym "P")) (gv (gensym "G")) (mv (gensym "MASK")))
    `(let ((,pv ,p) (,gv ,g) (,mv ,mask))
       (declare (type present ,pv) (type gfx ,gv) (type u32 ,mv))
       (dotimes (,u-var ,nunits)
         (when (logbitp ,u-var ,mv)
           ,derive-form
           (mgx-prepare-unit ,pv ,gv ,u-var
                             (if (and (= (gfx-ref ,gv texture ,u-var enable) 1)
                                      (= (present-color-target-at ,pv (gfx-ref ,gv texture ,u-var address)) 0))
                                 ,tex-image-form
                                 0))))
       ,mv)))

(defun mgx-tex-block (p bytes)
  "BYTES of the upload space for a texture's rows -> offset, or #xFFFFFFFF"
  (declare (type present p) (type u64 bytes))
  (if (> bytes #x10000000) #xFFFFFFFF (present-upload-block p (wrap 32 bytes))))

(defun present-replay-upload-tex-linear (p code base pitch cols rows gbytes image level layer w h)
  "a linear level of COLS x ROWS blocks, PITCH bytes a row, into IMAGE -> 0 ok, 1 no room"
  (declare (type present p) (type u32 code base pitch cols rows gbytes image level layer w h))
  (let* ((hbytes (mtl-format-host-bytes code :texture)) (at (mgx-tex-block p (* (the u64 cols) rows hbytes))))
    (declare (type u32 hbytes at))
    (when (= at #xFFFFFFFF) (return-from present-replay-upload-tex-linear 1))
    (dotimes (y rows)
      (present-mtl-convert-le :texture code (wrap 32 (+ base (* y pitch))) (+ at (* y cols hbytes)) cols gbytes hbytes))
    (host-mtlp-texture-copy image level layer w h 1 (* cols hbytes) at)
    0))

(defun mgx-detile-dispatch (p at count src dst dw dh mode w8 w9 w10 w11 w12 w13 end image level layer w h row-bytes)
  "Write detile block header words, run the AIR detile compute shader on Metal, and copy packed rows into IMAGE -> 0, or 2 on failure."
  (declare (type present p)
           (type u32 at count src dst dw dh mode w8 w9 w10 w11 w12 w13 end image level layer w h row-bytes))
  (let* ((pipe (mgx-detile-pipe *mtlgfx*))
         (table (mgx-detile-table *mtlgfx*))
         (out-words (max 1 count))
         (groups (floor (+ out-words 63) 64))
         (gx (min groups 32768))
         (gy (floor (+ groups gx -1) gx))
         (pat (logand (+ at (* 4 end) 255) (lognot 255))))
    (declare (type u64 pipe table) (type u32 out-words groups gx gy pat))
    (when (or (= pipe 0) (= table 0)) (return-from mgx-detile-dispatch 2))
    (host-mtlp-put32 at count) (host-mtlp-put32 (+ at 4) src) (host-mtlp-put32 (+ at 8) dst)
    (host-mtlp-put32 (+ at 12) dw) (host-mtlp-put32 (+ at 16) dh) (host-mtlp-put32 (+ at 20) (- end 1))
    (host-mtlp-put32 (+ at 24) (* 64 gx)) (host-mtlp-put32 (+ at 28) mode)
    (host-mtlp-put32 (+ at 32) w8) (host-mtlp-put32 (+ at 36) w9) (host-mtlp-put32 (+ at 40) w10)
    (host-mtlp-put32 (+ at 44) w11) (host-mtlp-put32 (+ at 48) w12) (host-mtlp-put32 (+ at 52) w13)
    ;; sxgrv.lisp reads param 0..6 from slot 16 words 1..7, and param 7.. from binding 1 at slot 16 word 0
    (host-mtlp-put32 pat 0)
    (host-mtlp-put32 (+ pat 4) count) (host-mtlp-put32 (+ pat 8) src) (host-mtlp-put32 (+ pat 12) dst)
    (host-mtlp-put32 (+ pat 16) dw) (host-mtlp-put32 (+ pat 20) dh) (host-mtlp-put32 (+ pat 24) (- end 1))
    (host-mtlp-put32 (+ pat 28) (* 64 gx))
    (present-end-pass p)
    (host-mtlp-compute-begin pipe table)
    (host-mtlp-compute-address table 1 (present-upload-address p at))
    (host-mtlp-compute-address table 16 (present-upload-address p pat))
    (host-mtlp-compute-dispatch-1d gx gy 1 64)
    (host-mtlp-compute-end)
    (host-mtlp-texture-copy image level layer w h 1 row-bytes (+ at (* 4 dst)))
    (mgx-count +mgx-tex-dispatches+)
    0))

(defmacro present-replay-define-detile ((x y mode pitch log2 tiles) form &key layouts)
  "the machine's texture layouts: FORM, the index of element (X, Y) among a level's elements as the guest stores
   them, from the layout's MODE, its row of PITCH elements, LOG2 of its smaller side, and its TILES across.
   Compiled once through detilebody.lisp -> sxgrv.lisp -> grvair.lisp as a Metal 4 compute shader."
  `(progn
     (define-present-detile-elem-body (,x ,y ,mode ,pitch ,log2 ,tiles) ,form :layouts ,layouts)
     (defun present-detile-pipe (p)
       (declare (type present p))
       (when (= (mgx-detile-pipe *mtlgfx*) 0)
         (setq isel::*grv-group-log2* 6 *sxg-group-y-log2* 0 *sx-image-io* 0)
         (sxg-begin) (present-detile-body) (sxg-end)
         (when (> (isel:grvair-compile) 0)
           (let ((lib (mtl-load-air-library *present-arena* (pr-device p) isel:*ga-sh*)))
             (declare (type u64 lib))
             (mtla-reset *present-arena*)
             (unless (= lib 0)
               (setf (mgx-detile-pipe *mtlgfx*) (host-mtlp-compute-pipeline lib "cs_main")
                     (mgx-detile-table *mtlgfx*) (host-mtlp-argument-table 18 0 0))
               (host-mtlp-release lib)))))
       (mgx-detile-pipe *mtlgfx*))
     (defun present-replay-upload-tex-detile (p code base gbytes pcols prows cols rows mode w h image level layer min-log2)
       "convert and detile a tiled or swizzled level on the GPU into IMAGE -> 0 ok, 1 no room, 2 refused"
       (declare (type present p) (type u32 code base gbytes pcols prows cols rows mode w h image level layer min-log2))
       (let* ((hbytes (mtl-format-host-bytes code :texture)) (eshift 0) (out-bytes (* cols rows hbytes)))
         (declare (type u32 hbytes eshift out-bytes))
         (loop while (> (ash 1 eshift) 0) do
           (when (= (ash 1 eshift) hbytes) (return))
           (setq eshift (+ eshift 1))
           (when (>= eshift 8) (return-from present-replay-upload-tex-detile 2)))
         (let* ((src 16) (src-words (floor (+ (* pcols prows hbytes) 15) 16))
                (dst (+ src (* 4 src-words)))
                (out-words (floor (+ out-bytes 3) 4))
                (end (+ dst (* 4 (floor (+ out-words 3) 4))))
                (need (+ (* 4 end) 256 64)))
           (declare (type u32 src src-words dst out-words end need))
           (present-upload-room p need)
           (let ((at (logand (+ (pr-upload p) 255) (lognot 255))))
             (declare (type u32 at))
             (when (> (+ at need) (pr-upload-size p)) (return-from present-replay-upload-tex-detile 1))
             (setf (pr-upload p) (+ at need))
             (present-mtl-convert-le :texture code base (+ at (* 4 src)) (* pcols prows) gbytes hbytes)
             (present-detile-pipe p)
             (mgx-detile-dispatch p at out-words src dst cols rows mode eshift 0 0 cols min-log2
                                  (floor (+ cols 31) 32) end image level layer w h (* cols hbytes))))))
     (defun present-replay-upload-tex-paletted (p base pal-addr entries pcols prows mode pitch w h image level layer min-log2)
       "upload and detile a 4 or 8 bit paletted level on the GPU into IMAGE -> 0 ok, 1 no room, 2 refused"
       (declare (type present p) (type u32 base pal-addr entries pcols prows mode pitch w h image level layer min-log2))
       (let* ((p4 (= entries 16))
              (src-bytes (if (= mode 2) (* pitch h) (if p4 (floor (+ (* pcols prows) 1) 2) (* pcols prows))))
              (src 16) (pal (+ src (* 4 (floor (+ src-bytes 15) 16))))
              (dst (+ pal entries)) (end (+ dst (* w h)))
              (need (+ (* 4 end) 256 64)))
         (declare (type u32 src-bytes src pal dst end need))
         (present-upload-room p need)
         (let ((at (logand (+ (pr-upload p) 255) (lognot 255))))
           (declare (type u32 at))
           (when (> (+ at need) (pr-upload-size p)) (return-from present-replay-upload-tex-paletted 1))
           (setf (pr-upload p) (+ at need))
           (host-mtlp-put-guest (+ at (* 4 src)) base src-bytes 0)
           (host-mtlp-put-guest (+ at (* 4 pal)) pal-addr (* 4 entries) 0)
           (present-detile-pipe p)
           (mgx-detile-dispatch p at (* w h) src dst w h mode 0 pal (if p4 2 1)
                                (if (= mode 2) (if p4 (* 2 pitch) pitch) w) min-log2
                                (floor (+ w 31) 32) end image level layer w h (* 4 w)))))))

;;; ---- colour surfaces -------------------------------------------------------------------------------------------

(defun present-replay-surface-format (code) (declare (type u32 code)) (present-surface-mtl-format code))

(defun present-replay-color-format-ok-p (code)
  "true when a colour surface of CODE has the guest's bytes on the host"
  (declare (type u32 code))
  (and (/= (mtl-format-of code :color) 0) (/= (mtl-format-transform code :color) 1)))

(defmacro present-replay-with-image-upload ((p at image w h bytes) &body body)
  "BODY writes BYTES at AT, then they are IMAGE's level 0 -> T, or NIL when there is no room"
  (let ((pv (gensym "P")) (iv (gensym "IMG")) (wv (gensym "W")) (hv (gensym "H")) (bv (gensym "BYTES")))
    `(let* ((,pv ,p) (,iv ,image) (,wv ,w) (,hv ,h) (,bv ,bytes))
       (declare (type present ,pv) (type u32 ,iv ,wv ,hv ,bv))
       (present-end-pass ,pv)
       (let ((,at (present-upload-block ,pv ,bv)))
         (declare (type u32 ,at))
         (unless (= ,at #xFFFFFFFF)
           ,@body
           (host-mtlp-texture-copy ,iv 0 0 ,wv ,hv 1 (floor ,bv (max 1 ,hv)) ,at)
           t)))))

(defun present-replay-read-back (p image w h texel)
  "IMAGE's W x H texels of TEXEL bytes read back, the GPU's work done -> their offset, or #xFFFFFFFF"
  (declare (type present p) (type u32 image w h texel))
  (present-end-pass p)
  (present-frame p)
  (let ((at (present-upload-block p (* w h texel))))
    (declare (type u32 at))
    (when (= at #xFFFFFFFF)
      ;; the frame's space is used up: its work goes first, the next slot's space is empty
      (present-flush p)
      (present-frame p)
      (setq at (present-upload-block p (* w h texel))))
    (when (or (= at #xFFFFFFFF) (/= (host-mtlp-read-image image w h at texel) 0))
      (return-from present-replay-read-back #xFFFFFFFF))
    (present-submitted p)
    (host-mtlp-wait)
    at))

;;; ---- the draw ----------------------------------------------------------------------------------------------------

(defun mgx-skip (p why)
  "a draw not made, for reason WHY -> nil"
  (declare (type present p) (type u32 why))
  (let ((c *mtlgfx*))
    (setf (mgx-skips c) (+ (mgx-skips c) 1))
    (when (< why 9) (setf (aref (mgx-why-count c) why) (+ (aref (mgx-why-count c) why) 1))))
  (setf (pr-tex-mask p) 0)
  (present-skip p 0)
  nil)

(defun mgx-viewport-ok-p (g most)
  (declare (type gfx g) (type single-float most))
  (let ((w (abs (gfx-ref g viewport 0 width))) (h (abs (gfx-ref g viewport 0 height))))
    (declare (type single-float w h))
    (and (> w 0.5) (> h 0.5) (< w most) (< h most)
         (> (gfx-ref g scissor 0 width) 0) (> (gfx-ref g scissor 0 height) 0))))

(defun mgx-draw-state (g pg vs fs)
  "PG: guest state G with the programs VS and FS, one sample, and no test of a depth or stencil that is not there"
  (declare (type gfx g pg) (type u64 vs fs))
  (present-copy-gfx pg g)
  (setf (gfx-ref pg program (gfx-code shade-stage vertex) identity) vs
        (gfx-ref pg program (gfx-code shade-stage fragment) identity) fs
        (gfx-ref pg viewport count) 1 (gfx-ref pg scissor count) 1 (gfx-ref pg multisample samples) 1
        (gfx-ref pg primitive restart) 0)
  (when (or (= (gfx-ref g depth-attachment address) 0) (= (gfx-ref g depth-target format) 0))
    (setf (gfx-ref pg depth test) 0 (gfx-ref pg depth write) 0 (gfx-ref pg depth-target stencil-format) 0))
  (when (= (gfx-ref pg depth-target stencil-format) 0)
    (setf (gfx-ref pg stencil test) 0))
  (when (= (gfx-ref pg logic-op op) (gfx-code logic-op copy))
    (setf (gfx-ref pg logic-op enable) 0))
  nil)

(defun mgx-fan-indices (p at count wide)
  "a triangle fan's COUNT indices at AT (32 bits each when WIDE is 1, else 16) as a list's 32 bit indices, since
   Metal has no fan -> their offset, or #xFFFFFFFF"
  (declare (type present p) (type u32 at count) (type u8 wide))
  (let ((out (present-upload-block p (* 12 (max 1 (- (max count 2) 2))))) (bytes (if (= wide 1) 4 2)))
    (declare (type u32 out bytes))
    (unless (= out #xFFFFFFFF)
      (loop for i of-type u32 from 0 below (- (max count 2) 2)
            do (host-mtlp-put32 (+ out (* 12 i)) (host-mtlp-get at bytes))
               (host-mtlp-put32 (+ out (* 12 i) 4) (host-mtlp-get (+ at (* bytes (+ i 1))) bytes))
               (host-mtlp-put32 (+ out (* 12 i) 8) (host-mtlp-get (+ at (* bytes (+ i 2))) bytes))))
    out))

(defmacro present-replay-draw-vb
    ((g p-var pg-var
      &key (vp-limit 32768.0) vs-handle fs-handle prepare-textures stage-data index-bytes-form index-addr-form index-u32-p
           (want-read-form 0) vertex-input-form patch-pipeline vp-x vp-y vp-w vp-h vp-min-d vp-max-d
           sc-x sc-y sc-w sc-h count-form (instances-form 1) on-drawn))
  "one indexed draw of core:gfx state G -> nil. The reasons of a draw not made: 1 programs, 2 data, 3 vertices, 4 the
   pass or the pipeline, 6 viewport, 7 indices"
  (let ((gv (gensym "G")) (c (gensym "C")) (vs (gensym "VS")) (fs (gensym "FS")) (tex (gensym "TEX")) (rd (gensym "RD"))
        (ib (gensym "IB")) (iat (gensym "IAT")) (n (gensym "N")) (wide (gensym "WIDE")) (drawn (gensym "DRAWN"))
        (vy (gensym "VY")) (vh (gensym "VH")))
    (flet ((skip (why) `(return-from replay-dvb (mgx-skip ,p-var ,why))))
      `(block replay-dvb
         (let ((,p-var *present*) (,c *mtlgfx*))
           (declare (type present ,p-var) (type mtlgfx ,c))
           (when (= (pr-open ,p-var) 0) (return-from replay-dvb nil))
           (present-frame ,p-var)
           (let ((,gv ,g) (,pg-var (mgx-gfx ,c)))
             (declare (type gfx ,gv ,pg-var))
             (unless (mgx-viewport-ok-p ,gv ,vp-limit) ,(skip 6))
             (let ((,vs ,vs-handle) (,fs ,fs-handle))
               (declare (type u64 ,vs ,fs))
               (when (or (= ,vs 0) (= ,fs 0)) ,(skip 1))
               (let* ((,tex ,prepare-textures) (,rd ,want-read-form) (,n ,count-form)
                      (,wide (if ,index-u32-p 1 0)) (,ib 0) (,iat 0) (,drawn 0))
                 (declare (type u32 ,tex ,rd ,n ,ib ,iat ,drawn) (type u8 ,wide))
                 (when (= ,stage-data 0) ,(skip 2))
                 (setq ,ib ,index-bytes-form ,iat (present-upload-block ,p-var ,ib))
                 (when (= ,iat #xFFFFFFFF) ,(skip 7))
                 (host-mtlp-put-guest ,iat ,index-addr-form ,ib 0)
                 (mgx-draw-state ,gv ,pg-var ,vs ,fs)
                 (when (= ,vertex-input-form 1) ,(skip 3))
                 ,patch-pipeline
                 (when (= (gfx-ref ,pg-var primitive topology) (gfx-code topology triangle-fan))
                   (setq ,iat (mgx-fan-indices ,p-var ,iat ,n ,wide))
                   (when (= ,iat #xFFFFFFFF) ,(skip 7))
                   (setq ,n (* 3 (- (max ,n 2) 2)) ,wide 1 ,ib (* 4 ,n))
                   (setf (gfx-ref ,pg-var primitive topology) (gfx-code topology triangle-list)))
                 (when (= ,n 0) (return-from replay-dvb nil))
                 (let ((,vy ,vp-y) (,vh ,vp-h))
                   (declare (type single-float ,vy ,vh))
                   (setf (gfx-ref ,pg-var viewport 0 x) ,vp-x (gfx-ref ,pg-var viewport 0 width) ,vp-w
                         (gfx-ref ,pg-var viewport 0 y) (+ ,vy ,vh) (gfx-ref ,pg-var viewport 0 height) (- ,vh)
                         (gfx-ref ,pg-var viewport 0 min-depth) ,vp-min-d
                         (gfx-ref ,pg-var viewport 0 max-depth) ,vp-max-d))
                 (setf (pr-want-read ,p-var) ,rd)
                 (when (= (present-pass ,p-var ,pg-var) 0)
                   (setf (pr-want-read ,p-var) 0)
                   ,(skip 4))
                 ;; the pass's size is known now
                 (setf (gfx-ref ,pg-var scissor 0 x) ,sc-x (gfx-ref ,pg-var scissor 0 y) ,sc-y
                       (gfx-ref ,pg-var scissor 0 width) ,sc-w (gfx-ref ,pg-var scissor 0 height) ,sc-h
                       (pr-tex-mask ,p-var) ,tex)
                 (setq ,drawn (if (or (= (gfx-ref ,pg-var scissor 0 width) 0) (= (gfx-ref ,pg-var scissor 0 height) 0))
                                  2
                                  (present-draw ,p-var ,pg-var 0 ,instances-form 0 0 1 ,n
                                                (present-upload-address ,p-var ,iat) ,ib
                                                (if (= ,wide 1) (gfx-code index-type uint32) (gfx-code index-type uint16))
                                                0)))
                 (setf (pr-want-read ,p-var) 0)
                 (cond ((= ,drawn 0) ,(skip 5))
                       ((= ,drawn 2) ,(skip 6)))
                 (setf (mgx-draws ,c) (+ (mgx-draws ,c) 1))
                 ,on-drawn)))
           nil)))))

;;; ---- the counts of the machine's status line ---------------------------------------------------------------------

(defun present-replay-draws () (mgx-draws *mtlgfx*))
(defun present-replay-skips () (mgx-skips *mtlgfx*))
(defun present-replay-why-count (why) (declare (type u32 why)) (aref (mgx-why-count *mtlgfx*) why))
(defun present-replay-made () (mgx-made *mtlgfx*))
(defun present-replay-failed () (mgx-failed *mtlgfx*))
(defun present-replay-tex-stat (which)
  "textures: 0 held, 1 uploads, 2 of them by a compute shader, 3 hits, 4 render targets sampled, 5 with no room,
   6 not made"
  (declare (type u32 which))
  (aref (mgx-tex-stat *mtlgfx*) which))
