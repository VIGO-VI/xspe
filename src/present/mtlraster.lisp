;;;; mtlraster.lisp - Metal 4 compute rasterizer backend: R16/R32 memory, AIR pipeline, dispatches,
;;;; argument tables, readback and picture hashes.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The Metal counterpart of raster.lisp (Vulkan).  It provides the same
;;;; PRESENT-RASTER-* primitives over the Metal presenter's host calls
;;;; (host-mtlp-*), so sxspr.lisp's PS1 rasteriser runs unchanged.  The shader
;;;; is the AIR backend (sxair.lisp): SX-BEGIN ... SX-END builds one compute
;;;; kernel, which is packed as an MTLB and loaded with newLibraryWithData:.
;;;;
;;;; Metal 4 binds through an MTL4ArgumentTable ([MTLSDK]): the texture slots
;;;; are resource IDs and the parameter block is a GPU address, and the encoder
;;;; only carries the pipeline and the grid.  A barrier follows each dispatch,
;;;; as on Vulkan, so a dispatch sees all that the ones before it wrote.

(in-package :present)

(defconstant +raster-param-bytes+ 512)

(declaim (type u32 *mtr-memory* *mtr-bits* *mtr-out-image* *mtr-dispatches* *mtr-said*)
         (type u64 *mtr-table* *mtr-pipeline*))
(defparameter *mtr-memory* 0)        ; the image number of the memory texture (0: none)
(defparameter *mtr-bits* 16)
(defparameter *mtr-out-image* 0)     ; the output picture's image number
(defparameter *mtr-table* 0)         ; the MTL4ArgumentTable
(defparameter *mtr-pipeline* 0)      ; the compute pipeline state
(defparameter *mtr-dispatches* 0)
(defparameter *mtr-said* 0)

;;; ---- pipelines and memory ------------------------------------------------------------------------

(defun present-raster-module-pipeline ()
  "the compute pipeline of the shader just built in *SX-AIR* (SX-BEGIN ... SX-END) -> its handle, 0
   when the AIR module failed or the device refuses it"
  (let* ((sh *sx-air*)
         (len (isa.air::air-mtlb-length (isa.air::ash-mtlb sh)))
         (src (isa.air::air-mtlb-bytes (isa.air::ash-mtlb sh)))
         (a *present-arena*))
    (when (or (/= (isa.air::ash-failed sh) 0) (= len 0))
      (host-write-string "present: mtl raster pipeline: the AIR module failed ")
      (host-write-udec (isa.air::ash-failed sh))
      (host-write-string ", ") (host-write-udec len) (host-write-string " bytes") (host-newline)
      (return-from present-raster-module-pipeline 0))
    (let ((addr (isa.mtl::mtla-alloc a len 16)))
      (declare (type u64 addr))
      (when (or (= addr 0) (= (isa.mtl::mtla-overflow a) 1))
        (return-from present-raster-module-pipeline 0))
      (let ((off (isa.mtl::mtla-off a addr))
            (dst (isa.mtl::mtla-bytes a)))
        (declare (type u32 off))
        (dotimes (i len)
          (setf (aref dst (+ off i)) (aref src i))))
      (let* ((lib (mtl-emit-library a (pr-device *present*) addr len))
             (fn (if (= lib 0) 0 (host-mtlp-library-function lib "cs_main")))
             (pipe (if (= fn 0) 0 (host-mtlp-compute-pipeline fn))))
        (when (= pipe 0)
          (host-write-string "present: mtl raster pipeline: lib ") (host-write-udec (wrap 32 lib))
          (host-write-string " fn ") (host-write-udec (wrap 32 fn)) (host-newline)
          (return-from present-raster-module-pipeline 0))
        (setq *mtr-pipeline* pipe
              *mtr-table* (host-mtlp-argument-table 2 3))
        pipe))))

(defun present-raster-memory (width height bits)
  "the rasterizer's memory, WIDTH x HEIGHT texels of BITS (16 or 32) bits, powers of two -> 0, or -1
   without a presenter, -2 when the device layer does not make it"
  (declare (type u32 width height bits))
  (cond ((= (pr-open *present*) 0) -1)
        (t
         (let ((fmt (if (= bits 32)
                        (mtl-value MTLPixelFormatR32Uint)
                        (mtl-value MTLPixelFormatR16Uint))))
           (declare (type u32 fmt))
           (setq *mtr-memory* (host-mtlp-texture width height 1 1 1 fmt 2))
           (if (= *mtr-memory* 0)
               (progn
                 (host-write-string "present: mtl raster memory: the device refused the ")
                 (host-write-udec width) (host-write-string " x ") (host-write-udec height)
                 (host-write-string " texture") (host-newline)
                 -2)
               (progn
                 (setq *sx-mem-w* width *sx-mem-h* height *sx-mem-bits* bits
                       *mtr-bits* bits)
                 0))))))

;;; ---- parameter blocks, bulk data, output, and dispatch -------------------------------------------

(defun present-raster-block ()
  "the next parameter block in the upload buffer -> its offset; the frame is flushed first when full"
  (let ((p *present*))
    (present-frame p)
    (when (> (+ (pr-upload p) (* 2 +raster-param-bytes+)) (pr-upload-size p))
      (present-flush p)
      (present-frame p))
    (let ((at (logand (+ (pr-upload p) (- +raster-param-bytes+ 1)) (lognot (- +raster-param-bytes+ 1)))))
      (setf (pr-upload p) (+ at +raster-param-bytes+))
      at)))

(defun present-raster-block-data (bytes)
  "a parameter block followed by BYTES of data in the same chunk of the upload buffer -> the block's
   offset (data at 1024 bytes past it: PRESENT-RASTER-DATA-WORD), or #xFFFFFFFF when it does not fit"
  (declare (type u32 bytes))
  (let* ((p *present*) (need (+ 1024 bytes +raster-param-bytes+))
         (range (pr-upload-chunk p)))
    (when (> need range)
      (when (= *mtr-said* 0)
        (setq *mtr-said* 1)
        (host-write-string "present: raster data of ") (host-write-udec bytes)
        (host-write-string " bytes with its block needs ") (host-write-udec need)
        (host-write-string " bytes of one upload chunk, of which a shader reaches ") (host-write-udec range)
        (host-write-string ": not drawn") (host-newline))
      (return-from present-raster-block-data #xFFFFFFFF))
    (present-frame p)
    (present-upload-room p need)
    (let ((at (logand (+ (pr-upload p) (- +raster-param-bytes+ 1)) (lognot (- +raster-param-bytes+ 1)))))
      (when (or (> (+ at need) (pr-upload-size p)) (> (+ (present-upload-local p at) need) range))
        (if (< (pr-upload-size p) (pr-upload-total p))
            (present-upload-chunk-at p (pr-upload-size p))
            (progn (present-flush p) (present-frame p)))
        (setq at (logand (+ (pr-upload p) (- +raster-param-bytes+ 1)) (lognot (- +raster-param-bytes+ 1)))))
      (setf (pr-upload p) (if (= bytes 0) (+ at +raster-param-bytes+) (+ at 1024 bytes)))
      at)))

(defun present-raster-data-word (at)
  "the index, among the words of its chunk (a shader's (UP K)), of the first data word of the block at AT"
  (declare (type u32 at))
  (floor (present-upload-local *present* (+ at 1024)) 4))

(defun present-raster-output (w h)
  "the output picture, W x H RGBA8, that a shader writes with SX-OUT-WRITE -> its image number, 0 on failure"
  (declare (type u32 w h))
  (setq *mtr-out-image* (host-mtlp-texture w h 1 1 1 (mtl-value MTLPixelFormatRGBA8Unorm) 2))
  *mtr-out-image*)

(defun present-raster-dispatch (pipeline at w h)
  "PIPELINE over W x H invocations (8 x 8 a workgroup; parameters :W and :H set) with the block at AT"
  (declare (type u64 pipeline) (type u32 at w h))
  (host-mtlp-put32 (+ at 12) (wrap 32 w))
  (host-mtlp-put32 (+ at 16) (wrap 32 h))
  (let ((tbl *mtr-table*)
        (addr (+ (present-upload-buffer-of *present* at)
                 (present-upload-local *present* at)))
        (mem (host-mtlp-image-handle *mtr-memory*))
        (out (host-mtlp-image-handle *mtr-out-image*)))
    (host-mtlp-compute-begin pipeline tbl)
    (host-mtlp-compute-address tbl 1 addr)
    (host-mtlp-compute-texture tbl 0 mem)
    (host-mtlp-compute-texture tbl 2 out)
    (host-mtlp-compute-dispatch (floor (+ w 7) 8) (floor (+ h 7) 8) 1)
    (host-mtlp-compute-end)
    (host-mtlp-pass-barrier))
  (setq *mtr-dispatches* (+ *mtr-dispatches* 1))
  nil)

;;; ---- upload, readback, and hashing ---------------------------------------------------------------

(defun present-raster-upload-begin (w h)
  "room for W x H texels in the upload buffer -> the offset to PUT16 (PUT32 in a 32-bit memory) them at"
  (declare (type u32 w h))
  (let* ((p *present*) (bytes (* (if (= *mtr-bits* 32) 4 2) w h)))
    (present-frame p)
    (when (> (+ (pr-upload p) bytes 16) (pr-upload-size p))
      (present-flush p)
      (present-frame p))
    (let ((at (logand (+ (pr-upload p) 15) (lognot 15))))
      (setf (pr-upload p) (+ at bytes))
      at)))

(defun present-raster-upload (x y w h at)
  "the texels put at AT into the memory's rectangle (X, Y, W, H)"
  (declare (type u32 x y w h at))
  (when (= *mtr-memory* 0)
    (return-from present-raster-upload nil))
  (host-mtlp-upload-texture *mtr-memory* x y w h (present-upload-local *present* at)
                            (if (= *mtr-bits* 32) 4 2))
  nil)

(defmacro present-raster-int64-p () `1)
(defun present-raster-module-failed (name)
  "say why shader NAME's AIR module failed to build"
  (declare (type string name))
  (host-write-string "present: the ") (host-write-string name)
  (host-write-string " shader was not built: its AIR module failed") (host-newline)
  nil)
(defmacro present-raster-put16 (at v) `(host-mtlp-put16 (present-upload-local *present* ,at) ,v))
(defmacro present-raster-put32 (at v) `(host-mtlp-put32 ,at ,v))
(defmacro present-raster-put-words (at words from count) `(host-mtlp-put-words ,at ,words ,from ,count))
(defmacro present-raster-put-span (at words from count) `(host-mtlp-put-span ,at ,words ,from ,count))
(defmacro present-raster-put-span64 (at words from count) `(host-mtlp-put-span64 ,at ,words ,from ,count))
(defmacro present-raster-get (at bytes) `(host-mtlp-get ,at ,bytes))

(defun mtr-hash-rgb (w h)
  "the 64-bit FNV-1a RGB hash of the last picture read back, W x H"
  (declare (type u32 w h))
  (let ((hash #xCBF29CE484222325))
    (declare (type u64 hash))
    (dotimes (y h)
      (dotimes (x w)
        (let ((px (host-mtlp-pixel x y)))
          (declare (type u32 px))
          (setq hash (logxor hash (logand (ash px -8) #xFF)))
          (setq hash (wrap 64 (* hash #x100000001B3)))
          (setq hash (logxor hash (logand (ash px -16) #xFF)))
          (setq hash (wrap 64 (* hash #x100000001B3)))
          (setq hash (logxor hash (logand (ash px -24) #xFF)))
          (setq hash (wrap 64 (* hash #x100000001B3))))))
    hash))

(defun present-raster-hash-rgb (image w h)
  "the 64-bit FNV-1a RGB hash of picture IMAGE (W x H), read back and waited for"
  (declare (type u32 image w h))
  (present-frame *present*)
  (if (/= (host-mtlp-read-image image w h 0 4) 0)
      0
      (progn
        (present-flush *present*)
        (host-mtlp-wait)
        (mtr-hash-rgb w h))))
(defun present-raster-hash-later (image w h)
  (declare (type u32 image w h) (ignore image w h))
  0)
(defun present-raster-hashes () 0)
(defun present-raster-hash-take () 0)
(defun present-raster-hashes-settle ()
  (present-flush *present*)
  (host-mtlp-wait)
  nil)

(defun present-raster-read (x y w h)
  "the memory's rectangle into the write-back buffer, rows packed, and wait for it -> 0, or -1"
  (declare (type u32 x y w h))
  (present-frame *present*)
  (if (= *mtr-memory* 0)
      -1
      (let ((p *present*))
        (if (/= (host-mtlp-read-texture *mtr-memory* x y w h 0 (if (= *mtr-bits* 32) 4 2)) 0)
            -1
            (progn
              (present-flush p)
              (host-mtlp-wait)
              0)))))

(defun present-raster-status ()
  "the rasteriser's counters: dispatches (and the memory, 0 when closed)"
  (declare (ignore))
  *mtr-dispatches*)
