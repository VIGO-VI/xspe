;;;; hostisa-kit.lisp - the kit's frame on this build's hosts, solved, its table written as C (cmake/hostisa.cmake).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. Loaded after src/isel/hostisa.lisp, the build's hosts' tables (src/hostisa/<option>/<host>.lisp)
;;;; and <gen>/hostisa_build.lisp (*KIT-HOST-ROWS*: the (VAR HOST) rows with a table, *KIT-HOST-CPU*, *KIT-GUEST-NS*).
;;;;
;;;; Who shows the frame: a GPU host whose table says :presents (Vulkan: its swapchain), else the window's
;;;; (:shows-picture: a picture in memory, the software rasterizer's, through the window back end), else the
;;;; platform's own display (DOS's VBE). The frame: the guest's (its host time the build's estimate, the run's
;;;; measure replacing it), the GPU host's :work commands (the software rasterizer's raster), the present's issue.
;;;; A back end shows by its :kit-scanout where the resolute does not yet do its :scanout (x11_xcb: CopyArea until
;;;; winx11.c has Present).

(in-package :isel)

(defun kit-isa (var)
  "the ISA of the build's host of option VAR (\"XSPE_GPU\" ...), or nil"
  (let ((row (find var *kit-host-rows* :key #'first :test #'string=)))
    (when row
      (car (find-if (lambda (i) (let ((r (getf (cdr i) :row))) (and r (string= (first r) var) (string= (second r) (second row)))))
                    *hostisas*)))))

(let* ((gpu (kit-isa "XSPE_GPU")) (win (kit-isa "XSPE_WINDOW_HOST")) (plat (kit-isa "XSPE_PLATFORM"))
       (wait (kit-isa "XSPE_WAIT_HOST"))
       (present (cond ((and gpu (hostisa-prop gpu :presents)) gpu)
                      ((and win (hostisa-prop win :shows-picture)) win)
                      ((and plat (hostisa-prop plat :shows-picture)) plat)))
       (threads (or plat (error "hostisa-kit: no platform table (src/hostisa/platform/<XSPE_PLATFORM>.lisp)")))
       (scanout (and present (or (hostisa-prop present :kit-scanout) (hostisa-prop present :scanout))))
       (issue (and scanout (getf scanout :issue)))
       (work (and gpu (not (eq gpu present))
                  (remove-if-not (lambda (c) (eq (getf (cdr c) :kind) :work)) (hostisa-calls gpu)))))
  (if (not issue)
      ;; nothing shows a frame on a schedule (no table for this GPU host and window): the table says so, and the run
      ;; loop keeps pace-wait
      (progn (host-write-string "/* hostisa: no present path with a command table in this build: the run loop paces */")
             (host-newline)
             (host-write-string "#define HOSTISA_KIT 0") (host-newline)
             (host-write-string "#define HOSTISA_VBLANK 0") (host-newline)
             (host-write-string "#define HOSTISA_REFRESH_NS 16666667ull") (host-newline)
             (host-write-string "#define HOSTISA_REAL_LATCH_VERIFIED 0") (host-newline)
             (host-write-string "enum { HA_VBLANK, HA_COMPLETION, HA_PACE };") (host-newline)
             (host-write-string "enum { HW_BLOCK, HW_HELPER, HW_FIBER, HW_POLL, HW_MUX };") (host-newline)
             (host-write-string "struct hostisa_row { unsigned char anchor, way, mix_after; unsigned long long guest_ns, rest_ns, latch_ns, margin_ns; };") (host-newline)
             (host-write-string "static const struct hostisa_row hostisa_rows[2] = { { HA_PACE, HW_HELPER, 0, 0, 0, 0, 0 }, { HA_PACE, HW_HELPER, 0, 0, 0, 0, 0 } };") (host-newline))
      (progn
        (eval `(defhostframe kit :isa ,present :threads ,threads :wait ,wait :cpu ,*kit-host-cpu* :refresh 16666667
                 :scanout ,scanout
                 :steps ((guest :work ,*kit-guest-ns* :jitter 500000)
                                                  ,@(mapcar (lambda (c) `(,(intern (string-upcase (car c)) :isel) :cmd (,gpu ,(car c)) :counts (:pixels 307200))) work)
                         ;; the scanout's calls in order (a list: the API's, src/isa's), the last shows
                         ,@(let ((calls (if (listp issue) issue (list issue))))
                             (loop for c in calls for i from 1
                                   collect (if (= i (length calls))
                                               `(present :cmd (,present ,c) :scanout t)
                                               `(,(intern (format nil "CALL~D" i) :isel) :cmd (,present ,c))))))
                 :fibers ((machine :gpr 6 :mxcsr t :errno t :canary t :thread 0)
                          (present-tail :gpr 2 :errno t :thread 0))))
        (hostisa-emit-kit 'kit))))

;; The input host's sample point (src/hostisa/input/<host>.lisp): the guest reads its input at its frame's end
;; (the NES; a machine that says otherwise a property of its own later), the platform's threads priced as above.
(let ((in (kit-isa "XSPE_INPUT_HOST")) (plat (kit-isa "XSPE_PLATFORM")))
  (when (and in plat)
    (let* ((fiber (if (assoc 'kit *hostframes*) (hostisa-frame-fiber-ns (hostisa-frame 'kit)) 200))
           (c (first (hostisa-input-solve in plat *kit-guest-ns* 0 16666667 *kit-guest-ns* fiber)))
           (nm (lambda (k) (case k (:after-wait "AFTER_WAIT") (:before-wait "BEFORE_WAIT") (:guest-poll "GUEST_POLL")
                                   (t (string-upcase (symbol-name k)))))))
      (host-write-string (format nil "/* input ~A: sample ~A x~D, ~A; input age ~A us, cpu ~A us a frame */"
                                 (string-downcase (symbol-name in)) (string-downcase (symbol-name (hi-place c))) (hi-k c)
                                 (string-downcase (symbol-name (hi-way c))) (hostisa-us (hi-age c)) (hostisa-us (hi-cpu c))))
      (host-newline)
      (host-write-string "enum { HI_AFTER_WAIT, HI_BEFORE_WAIT, HI_GUEST_POLL };") (host-newline)
      (host-write-string "enum { HIW_INLINE, HIW_FIBER, HIW_HELPER, HIW_POLL };") (host-newline)
      (host-write-string (format nil "#define HOSTISA_INPUT_PLACE HI_~A" (funcall nm (hi-place c)))) (host-newline)
      (host-write-string (format nil "#define HOSTISA_INPUT_K ~D" (hi-k c))) (host-newline)
      (host-write-string (format nil "#define HOSTISA_INPUT_WAY HIW_~A" (funcall nm (hi-way c)))) (host-newline))))

;; Each table's choices (src/isel/hostisa.lisp, HOSTISA-CHOOSE): the ways a back end has of one thing, chosen from
;; its family's facts (*KIT-FACTS*: (VAR . facts), the facts a list of keywords, a probe's, or :dynamic for the run to
;; choose; a family with no entry has the floor's facts, none)
(dolist (row *kit-host-rows*)
  (let ((isa (kit-isa (first row))))
    (when (and isa (hostisa-prop isa :choices))
      (hostisa-emit-choices isa (cdr (assoc (first row) *kit-facts* :test #'string=))))))
