;;;; amframe.lisp - the presenter where an AMD GPU is the GPU host (XSPE_GPU=amdgpu): the GPU fills guest memory; pictures shown, shot.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The GPU is reached through Linux's amdgpu driver (src/isa/rdna/kmd.lisp, the amdgpu resolute's system
;;;; calls), with no Mesa, libdrm or ROCm: the render node of the build's model only (AMDGPU-OPEN: on a
;;;; desktop, the integrated GPU, not the discrete one the compositor draws with), no mode setting, no scanout
;;;; buffer. Our context has the priority LOW. Four buffers in GTT, coherent and mapped: the indirect buffer
;;;; (buffer 0), the fill kernel (1), its arguments (2) and the fill target (3, 16 MiB). Each is ours alone:
;;;; the GPU writes no memory but these.
;;;;
;;;; A fill is one dispatch on the compute ring (pm4.lisp's RDNA-IB-DISPATCH-W32: wave32, 64 lanes a group)
;;;; of the fill kernel below, which writes a value over the target's first pixels, one pixel a lane; then
;;;; the job is waited for (one second at most) and the pixels are written back to guest memory row by row
;;;; (one copy, counted: the target is not guest memory). A fill of more than *AM-JOB-PIXELS* (the target's
;;;; 4194304 pixels) is several dispatches of whole rows, each waited for; a row longer than that is refused. A submit or a wait that fails turns the GPU off for the run (said
;;;; once, counted): no job is submitted again.
;;;;
;;;; The fill kernel is written at build time by ISA.RDNA's encoder (encode.lisp), in the ABI of
;;;; RDNA-IB-DISPATCH-W32: s[0:1] the arguments' address (the target's address, then the value), s2 the
;;;; group's number, v0 the lane's number in the group.
;;;;
;;;;   s_load_dwordx4 s[4:7], s[0:1], 0      the target's address s[4:5], the value s6
;;;;   s_lshl_b32 s10, s2, 6                  the group's first pixel
;;;;   v_add_nc_u32 v1, s10, v0               the lane's pixel
;;;;   v_lshlrev_b32 v2, 2, v1                its byte offset
;;;;   s_waitcnt 0
;;;;   v_mov_b32 v3, s6
;;;;   global_store_dword v2, v3, s[4:5]
;;;;   s_waitcnt 0
;;;;   s_endpgm
;;;;
;;;; Every group writes its 64 pixels: a dispatch of N pixels writes up to 63 past them, inside the target
;;;; (its size is a multiple of 64 pixels), and only the N are written back.
;;;;
;;;; A picture a machine makes itself (a flip's display buffer) goes to the platform's screen as on the i915
;;;; (i9frame.lisp; vdhosts.lisp: a window, or offscreen with --headless), at most 1920 x 1080.
;;;;
;;;;   (present-open w h mode)          -> 0, or negative (the screen's); the GPU opened, or said why not
;;;;   (present-am-fill-guest ea pitch w h value)  W x H pixels (4 bytes) of value VALUE (the bytes of
;;;;                                    guest memory, little-endian) at EA, rows PITCH apart -> 1, or 0
;;;;   (present-picture w h) (present-picture-put i rgba) (present-show) (present-shot path)

(in-package :present)

(defconstant +am-pic-max+ 2073600 "1920 x 1080")
(defconstant +am-target-bytes+ #x1000000 "the fill target: 16 MiB")
(defconstant +am-target-pixels+ #x400000 "its pixels, 4 bytes each: a multiple of a group's 64")
(declaim (type u32 *am-job-pixels*))
(defparameter *am-job-pixels* +am-target-pixels+ "a job's pixels at most: the target's (a test makes it smaller)")
(defconstant +am-small-bytes+ 4096 "the indirect buffer, the kernel, its arguments")
(defconstant +am-group+ 64 "a group's lanes: two waves of 32")
(defconstant +am-vgprs+ 4 "the fill kernel's VGPRs: v0 to v3")

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun am-enc (name &rest fields)
    (multiple-value-bind (w n) (apply #'rdna-encode name fields)
      (loop for i below n collect (ldb (byte 32 (* 32 i)) w))))
  (defun am-fill-kernel ()
    "the fill kernel's dwords (the header above)"
    (append
     (am-enc 's_load_dwordx4 :sdata 4 :sbase 0 :offset 0 :soffset +src-null+)
     (am-enc 's_lshl_b32 :sdst 10 :ssrc0 2 :ssrc1 (rdna-inline-operand 6))
     (am-enc 'v_add_nc_u32 :vdst 1 :src0 10 :vsrc1 0)
     (am-enc 'v_lshlrev_b32 :vdst 2 :src0 (rdna-inline-operand 2) :vsrc1 1)
     (am-enc 's_waitcnt :simm16 0)
     (am-enc 'v_mov_b32 :vdst 3 :src0 6)
     (am-enc 'global_store_dword :addr 2 :data 3 :saddr 4 :offset 0)
     (am-enc 's_waitcnt :simm16 0)
     (am-enc 's_endpgm))))

(defmacro am-kernel-len () (length (am-fill-kernel)))
(defmacro am-kernel-array ()
  (let ((w (am-fill-kernel)))
    `(make-array ,(length w) :element-type 'u32 :initial-contents ',w)))
(defmacro am-kernel-declaim ()
  `(declaim (type (simple-array u32 (,(length (am-fill-kernel)))) *am-kernel*)))
(defparameter *am-kernel* (am-kernel-array))
(am-kernel-declaim)

(declaim (type u8 *am-open* *am-screen* *am-gpu*) (type u32 *am-pic-w* *am-pic-h* *am-shown-w* *am-shown-h*)
         (type u64 *am-frames* *am-fills* *am-jobs* *am-pixels* *am-copied* *am-failed*))
(defparameter *am-open* 0)
(defparameter *am-screen* 0)
(defparameter *am-gpu* 0 "1 while the device takes jobs")
(defparameter *am-pic-w* 0)
(defparameter *am-pic-h* 0)
(defparameter *am-shown-w* 640)
(defparameter *am-shown-h* 480)
(defparameter *am-frames* 0)
(defparameter *am-fills* 0)
(defparameter *am-jobs* 0)
(defparameter *am-pixels* 0)
(defparameter *am-copied* 0 "bytes copied from the target to guest memory")
(defparameter *am-failed* 0)

(declaim (type (simple-array u32 (2073600)) *am-pic*))
(defvar *am-pic* (make-array 2073600 :element-type 'u32 :initial-element 0))
(defvar *am* (make-amdgpu))
(defvar *am-ib* (make-rdna-ib))
(declaim (type amdgpu *am*) (type rdna-ib *am-ib*))

(defun am-bo (size)
  "a buffer in GTT, coherent and mapped, bound in the GPU's VM -> its number, or -1"
  (declare (type u64 size))
  (amdgpu-bo-alloc *am* size (amdgpu-const "AMDGPU_GEM_DOMAIN_GTT")
                   (logior (amdgpu-const "AMDGPU_GEM_CREATE_CPU_ACCESS_REQUIRED")
                           (amdgpu-const "AMDGPU_GEM_CREATE_COHERENT"))
                   (logior (amdgpu-const "AMDGPU_VM_PAGE_READABLE") (amdgpu-const "AMDGPU_VM_PAGE_WRITEABLE")
                           (amdgpu-const "AMDGPU_VM_PAGE_EXECUTABLE"))))

(defun am-gpu-open ()
  "the device, a context, a syncobj, the four buffers and the kernel in buffer 1 -> 1, or 0 (said why)"
  (let ((g *am*))
    (if (and (= (amdgpu-open g) 1) (= (amdgpu-query-info g) 1) (= (amdgpu-ctx-create g) 1)
             (= (amdgpu-syncobj-create g) 1)
             (= (am-bo +am-small-bytes+) 0) (= (am-bo +am-small-bytes+) 1) (= (am-bo +am-small-bytes+) 2)
             (= (am-bo +am-target-bytes+) 3))
        (progn
          (dotimes (i (am-kernel-len))
            (host-amdgpu-map-write32 (aref (amdgpu-bo-map g) 1) (* i 4) (aref *am-kernel* i)))
          (host-write-string "present: on the amdgpu (its render node): device ")
          (host-write-hex (amdgpu-device-id g) 4)
          (host-write-string ", family ")
          (host-write-udec (amdgpu-family g))
          (host-write-string ", ")
          (host-write-udec (amdgpu-cu-count g))
          (host-write-string " CUs; the RSX's clears filled by the GPU, its draws not yet")
          (host-newline)
          1)
        (progn
          (host-write-string "present: no amdgpu device of the model: clears are not drawn")
          (host-newline)
          (amdgpu-close g)
          0))))

(defun present-open (width height mode)
  "the platform's screen: MODE 0 a window if there is a display, 1 a window, 2 offscreen -> 0, or negative"
  (declare (type u32 width height mode))
  (when (= *am-open* 1)
    (return-from present-open 0))
  (let ((r (host-scr-open width height (logand mode 3))))
    (declare (type s32 r))
    (unless (= r 0)
      (return-from present-open r)))
  (setq *am-open* 1 *am-screen* 1 *am-frames* 0)
  (setf (pr-open *present*) 1 (pr-frames *present*) 0)
  (setq *am-gpu* (am-gpu-open))
  0)

(defun present-am-gpu () "1 while the GPU takes jobs" *am-gpu*)

(defun am-gpu-failed ()
  "the GPU turned off for the run"
  (setq *am-gpu* 0 *am-failed* (+ *am-failed* 1))
  (host-write-string "present: the amdgpu job failed: the GPU is off for the rest of the run")
  (host-newline)
  0)

(defun am-fill-job (n value)
  "the fill kernel over the target's first N pixels (N > 0), submitted and waited for -> 1, or 0"
  (declare (type u32 n value))
  (let ((g *am*) (ib *am-ib*))
    (host-amdgpu-map-write64 (aref (amdgpu-bo-map g) 2) 0 (aref (amdgpu-bo-va g) 3))
    (host-amdgpu-map-write32 (aref (amdgpu-bo-map g) 2) 8 value)
    (rdna-ib-reset ib (aref (amdgpu-bo-map g) 0))
    (rdna-ib-dispatch-w32 ib (aref (amdgpu-bo-va g) 1) (aref (amdgpu-bo-va g) 2) +am-vgprs+
                          (floor (+ n (- +am-group+ 1)) +am-group+) +am-group+)
    (rdna-ib-pad ib (amdgpu-ib-size-align g))
    (setq *am-jobs* (+ *am-jobs* 1))
    (if (and (= (amdgpu-submit g (amdgpu-const "AMDGPU_HW_IP_COMPUTE") 0 0 (rdna-ib-pos ib)
                               (amdgpu-const "AMDGPU_IB_FLAG_EMIT_MEM_SYNC"))
                1)
             (= (amdgpu-wait-cs g (amdgpu-const "AMDGPU_HW_IP_COMPUTE") 0 1000) 1))
        1
        0)))

(defun present-am-fill-guest (ea pitch width height value)
  "WIDTH x HEIGHT pixels of 4 bytes, VALUE each (little-endian: its low byte first in memory), at guest EA,
   rows PITCH bytes apart, filled by the GPU and written back -> 1, or 0 (no GPU, or a failure)"
  (declare (type u32 ea pitch width height value))
  (when (or (= *am-gpu* 0) (= width 0) (= height 0) (> width *am-job-pixels*))
    (return-from present-am-fill-guest 0))
  (let ((rows (floor *am-job-pixels* width)) (y 0) (m (aref (amdgpu-bo-map *am*) 3)))
    (declare (type u32 rows y m))
    (loop while (< y height)
          do (let* ((r (min rows (- height y))) (n (* r width)))
               (declare (type u32 r n))
               (when (= (am-fill-job n value) 0)
                 (return-from present-am-fill-guest (am-gpu-failed)))
               (dotimes (k r)
                 (host-amdgpu-map-to-guest m (* k width 4) (wrap 32 (+ ea (* (+ y k) pitch))) (* width 4)))
               (setq y (+ y r) *am-copied* (+ *am-copied* (* n 4))))))
  (setq *am-fills* (+ *am-fills* 1) *am-pixels* (+ *am-pixels* (* width height)))
  1)

(defun present-am-status ()
  "the GPU's counts, a line"
  (host-write-string "present: amdgpu: ")
  (host-write-string (if (= *am-gpu* 1) "on" "off"))
  (host-write-string ", fills ") (host-write-udec *am-fills*)
  (host-write-string ", jobs ") (host-write-udec *am-jobs*)
  (host-write-string ", pixels ") (host-write-udec *am-pixels*)
  (host-write-string ", bytes copied to guest memory ") (host-write-udec *am-copied*)
  (host-write-string ", failed ") (host-write-udec *am-failed*)
  (host-write-string ", frames shown ") (host-write-udec *am-frames*)
  (host-newline)
  nil)

(defun present-video-mode (width height aspect-w aspect-h)
  "the console's output mode: the screen takes each picture's size"
  (declare (type u32 width height aspect-w aspect-h) (ignore width height aspect-w aspect-h))
  nil)

(defun present-poll ()
  "1 once the window was asked to close"
  (if (= *am-screen* 1) (if (= (host-scr-poll) 1) 1 0) 0))

(defun present-picture (width height)
  "begin a WIDTH x HEIGHT picture -> 1, or 0 when the presenter is closed or the picture is empty or
   larger than 1920 x 1080 pixels"
  (declare (type u32 width height))
  (if (or (= *am-open* 0) (= width 0) (= height 0) (> width 1920) (> (* width height) +am-pic-max+))
      0
      (progn (setq *am-pic-w* width *am-pic-h* height) 1)))

(defmacro present-picture-put (i rgba)
  "pixel I of the picture (rows packed): R in the low byte, alpha in the top"
  `(setf (aref *am-pic* ,i) (wrap 32 ,rgba)))

(defun present-picture-guest (ea)
  "the picture's pixels from guest memory at EA, R G B A bytes, rows packed"
  (declare (type u32 ea))
  (dotimes (i (* *am-pic-w* *am-pic-h*))
    (setf (aref *am-pic* i) (mem-read 32 (wrap 32 (+ ea (* 4 i))) :le)))
  nil)

(defun am-screen-show (w h)
  (declare (type u32 w h))
  (setq *am-shown-w* w *am-shown-h* h *am-frames* (+ *am-frames* 1))
  (setf (pr-frames *present*) *am-frames*)
  (when (= *am-screen* 1)
    (host-scr-show w h))
  nil)

(defun present-show ()
  "the picture to the screen"
  (when (= *am-open* 1)
    (host-scr-begin *am-pic-w* *am-pic-h*)
    (dotimes (i (* *am-pic-w* *am-pic-h*))
      (host-scr-put i (aref *am-pic* i)))
    (am-screen-show *am-pic-w* *am-pic-h*))
  nil)

(defun present-show-black ()
  "a black picture of the size shown last (a display turned off)"
  (when (= *am-open* 1)
    (host-scr-begin *am-shown-w* *am-shown-h*)
    (dotimes (i (* *am-shown-w* *am-shown-h*))
      (host-scr-put i #xFF000000))
    (am-screen-show *am-shown-w* *am-shown-h*))
  nil)

(defun present-shot (path)
  "the picture shown last as a PPM file at PATH -> 0, or negative"
  (declare (type string path))
  (cond ((= *am-open* 0) -1)
        ((= *am-screen* 0) -2)
        ((= (host-scr-dump path) 0) 0)
        (t -2)))

(defun present-close ()
  "the summary; the GPU's buffers, context and node closed; the screen closed"
  (when (= *am-open* 1)
    (present-am-status)
    (present-pair-summary)
    (amdgpu-close *am*)
    (when (= *am-screen* 1) (host-scr-close))
    (setq *am-open* 0 *am-screen* 0 *am-gpu* 0)
    (setf (pr-open *present*) 0))
  nil)
