;;;; hostisa.lisp - host APIs as command ISAs: their calls as priced commands, a frame's program, the build-time solver.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; docs/hostisa.md. A back end (a window host, a GPU's present, an audio host) declares its API as the
;;;; instructions of a "CPU": DEFHOSTISA (its host row, resources, event sources), DEFHOSTCMD (a call: its
;;;; kind, what it reads and writes, the event it gives or takes, its costs in ns, its finer parts). The
;;;; tables are src/hostisa/<option>/<host>.lisp, one a back end, loaded in the builds of that back end.
;;;;
;;;; A frame's program (DEFHOSTFRAME) is the kit's work and the commands of the build's back ends. The
;;;; solver (HOSTISA-SOLVE) enumerates every choice:
;;;;   - the anchor: where a frame starts. :vblank (its lead before the vblank it aims at), :completion
;;;;     (when the last frame's completion comes: a FIFO's blocking way), :pace (a clock of its own: run-loop's
;;;;     pace-wait today);
;;;;   - the movable work (a mixer's period): in the frame, before the present's issue, or after it, in the
;;;;     slack;
;;;;   - each wait's way: :block, :helper (a thread), :fiber, :poll (between the steps), :mux (the event's fd
;;;;     in the one deadline wait a frame already has);
;;;; prices each by a timeline of the steady frame, and keeps the least by (vblanks that repeat a frame,
;;;; latency, wasted wait, CPU, code size), in that order. The enumeration is whole: the choice is the best
;;;; of the model's, not a sample's. HOSTISA-EMIT-C writes the winner as the run time's table.
;;;;
;;;; Fibers: HOSTISA-SWITCH-PRICE prices a switch between two fibers from their footprints (what of a
;;;; thread's context each touches) on a host CPU (DEFHOSTCPU: its callee-saved registers and its
;;;; multi-register save forms), the stores and loads at the build's cost model's prices; HOSTISA-PADS
;;;; chooses among a pad a footprint pair, one shared pad, and the switch inlined at each site.
;;;;
;;;; Times are integer nanoseconds; CPU prices from the cost model are its units (1000 a cycle,
;;;; src/core/cost.lisp's COST-UNITS) turned into ns at the host's clock.

(in-package :isel)

;;; ---- the declarations

(defvar *hostisas* nil "((name . plist) ...)")
(defvar *hostcmds* nil "(((isa . name) . plist) ...)")
(defvar *hostcpus* nil "((name . plist) ...)")
(defvar *hostframes* nil "((name . plist) ...)")

(defmacro defhostisa (name &rest props)
  "a back end's command ISA: :row (VAR HOST), :resources, :sources ((name :kind ... :latch ns ...) ...)"
  `(progn (setq *hostisas* (cons (cons ',name ',props) (remove ',name *hostisas* :key #'car))) ',name))

(defmacro defhostcmd (isa name &rest props)
  "a command of ISA: :kind (:issue :wait :poll :sync :work), :reads, :writes, :gives, :takes, :on, :holds,
   :fd, :cost (:cpu NS :p99 NS :per ((COUNT NS-A-THOUSAND) ...)), :after NS (an event's delay after its
   source's moment), :late NS (a deadline wait's lateness), :splits"
  `(progn (setq *hostcmds* (cons (cons (cons ',isa ',name) ',props)
                                 (remove-if (lambda (c) (and (eq (caar c) ',isa) (eq (cdar c) ',name))) *hostcmds*)))
          ',name))

(defmacro defhostcpu (name &rest props)
  "a host CPU for fiber switches: :model (a cost model), :mhz, :gpr (callee-saved), :vec (callee-saved vector
   registers), :save-regs (registers a save instruction takes), :insn-bytes, :call-bytes"
  `(progn (setq *hostcpus* (cons (cons ',name ',props) (remove ',name *hostcpus* :key #'car))) ',name))

(defmacro defhostframe (name &rest props)
  "a frame's program: :isa, :steps ((name :work NS :jitter NS :movable t ...) (name :cmd (isa cmd) :counts ...)),
   :refresh NS (the display's nominal period, until the run's measures), :threads (isa of the thread model);
   the step that shows the frame says :scanout t"
  `(progn (setq *hostframes* (cons (cons ',name ',props) (remove ',name *hostframes* :key #'car))) ',name))

(defun hostisa-prop (isa key) (getf (cdr (assoc isa *hostisas*)) key))
(defun hostcmd-props (isa name)
  (let ((c (find-if (lambda (c) (and (eq (caar c) isa) (eq (cdar c) name))) *hostcmds*)))
    (unless c (error "no host command ~A of ~A (defhostcmd)" name isa))
    (cdr c)))
(defun hostcmd-prop (isa name key) (getf (hostcmd-props isa name) key))
(defun hostsource-prop (isa source key) (getf (cdr (assoc source (hostisa-prop isa :sources))) key))

(defun hostcmd-cpu (isa name &optional counts (which :cpu))
  "the CPU ns of command NAME of ISA with COUNTS (a plist): its :cost's WHICH (:cpu or :p99) plus each :per term"
  (let* ((cost (hostcmd-prop isa name :cost)) (ns (or (getf cost which) (getf cost :cpu) 0)))
    (dolist (term (getf cost :per) ns)
      (setq ns (+ ns (floor (* (second term) (or (getf counts (first term)) 0)) 1000))))))

;;; ---- the solver: a frame's timeline under each choice

(defstruct (hsched (:conc-name hs-))
  anchor mix way          ; the choice
  repeats latency waste cpu size lead crit)

(defun hostisa-frame (name) (or (cdr (assoc name *hostframes*)) (error "no host frame ~A" name)))

(defun hostisa-step-ns (isa step &optional (which :cpu))
  "the time of STEP on its thread: a work's ns, or a command's CPU"
  (let ((props (cdr step)))
    (cond ((getf props :work) (getf props :work))
          ((getf props :cmd) (hostcmd-cpu (first (getf props :cmd)) (second (getf props :cmd)) (getf props :counts) which))
          (t (error "host frame step ~A: neither :work nor :cmd (~A)" (car step) isa)))))

(defun hostisa-price (frame anchor mix way)
  "the steady frame of FRAME under one choice -> an HSCHED"
  (let* ((isa (getf frame :isa)) (thr (getf frame :threads)) (steps (getf frame :steps))
         (refresh (getf frame :refresh))
         (latch (hostsource-prop isa 'vblank :latch))
         (after (hostcmd-prop isa 'wait-complete :after))
         (after99 (hostcmd-prop isa 'wait-complete :p99))
         (late (hostcmd-prop thr 'mux-wait :late)) (late99 (hostcmd-prop thr 'mux-wait :p99))
         (poll (hostcmd-cpu isa 'poll-events))
         (handoff (+ (hostcmd-cpu thr 'helper-handoff) (hostcmd-cpu thr 'kernel-wait)))
         (fiber (hostisa-frame-fiber-ns frame))
         (movable 0) (fixed 0) (jitter 0) (var 0) (nsteps (length steps)))
    ;; the critical path: every step but the movable work when it is after the issue; its variance the
    ;; work's jitter and the commands' p99 beyond their median
    (dolist (s steps)
      (let ((ns (hostisa-step-ns isa s)))
        (if (getf (cdr s) :movable) (setq movable (+ movable ns)) (setq fixed (+ fixed ns)))
        (setq jitter (+ jitter (or (getf (cdr s) :jitter) 0)))
        (when (getf (cdr s) :cmd) (setq var (+ var (- (hostisa-step-ns isa s :p99) ns))))))
    (let* ((crit (+ fixed (if (eq mix :in-frame) movable 0)))
           (margin (+ jitter var late99))
           (busy (+ fixed movable))
           (cpu (case way (:block (+ poll (hostcmd-cpu thr 'kernel-wait))) (:helper (* 2 handoff)) (:fiber (+ (* 2 fiber) poll))
                  (:poll (* nsteps poll)) (:mux poll)))
           (repeats 0) (latency 0) (waste 0) (lead 0))
      (ecase anchor
        (:vblank
         ;; the frame starts LEAD before the vblank it aims at: its issue reaches the server by the latch
         (setq lead (+ crit latch margin) latency lead)
         (when (> (+ busy cpu) refresh) (setq repeats 1))
         ;; a blocked wait for the completion runs past the next frame's start when the event comes after it
         (when (eq way :block)
           (let ((next-start (- refresh lead)) (mix-after (if (eq mix :after-present) movable 0)))
             (setq waste (max 0 (- after99 (max mix-after next-start))))
             (when (< next-start 0) (setq waste (+ waste after))))))
        (:completion
         ;; the frame starts when the last one's completion wakes the thread: a FIFO's way
         (let* ((start (+ after (if (eq way :helper) handoff 0)))
                (k (ceiling (+ start crit latch) refresh)))
           (setq lead (+ crit latch) repeats (- k 1) latency (- (* k refresh) start)
                 waste (max 0 (- (* k refresh) (+ crit (if (eq mix :after-present) movable 0)) start)))))
        (:pace
         ;; a clock of its own: the vblank's phase is uniform, half a period on average
         (setq lead (+ crit latch) latency (+ crit latch (floor refresh 2))
               repeats 0 waste 0)
         (when (eq way :block) (setq waste (max 0 (- (+ after (floor refresh 2)) (if (eq mix :after-present) movable 0)))))))
      (make-hsched :anchor anchor :mix mix :way way :repeats repeats :latency latency :waste waste
                   :cpu cpu :size 0 :lead lead :crit crit))))

(defun hostisa-better-p (a b)
  "A before B: fewer repeated vblanks, then lower latency, wasted wait, CPU, code size"
  (loop for f in (list #'hs-repeats #'hs-latency #'hs-waste #'hs-cpu #'hs-size)
        do (let ((x (funcall f a)) (y (funcall f b)))
             (cond ((< x y) (return t)) ((> x y) (return nil))))
        finally (return nil)))

(defun hostisa-solve (name)
  "every choice of host frame NAME, priced, the best first"
  (let* ((frame (hostisa-frame name)) (out nil))
    (dolist (anchor '(:vblank :completion :pace))
      (dolist (mix (if (some (lambda (s) (getf (cdr s) :movable)) (getf frame :steps)) '(:in-frame :after-present) '(:in-frame)))
        (dolist (way '(:block :helper :fiber :poll :mux))
          (push (hostisa-price frame anchor mix way) out))))
    (sort out #'hostisa-better-p)))

(defun hostisa-us (ns)
  "NS as microseconds, one decimal"
  (format nil "~D.~D" (floor ns 1000) (floor (mod ns 1000) 100)))

(defun hostisa-print (choices &optional (n 1000))
  (loop for c in choices for i from 0 below n
        do (host-write-string
            (format nil "~A ~A ~A: repeats ~D, latency ~A us, waste ~A us, cpu ~A us, lead ~A us"
                    (string-downcase (symbol-name (hs-anchor c))) (string-downcase (symbol-name (hs-mix c)))
                    (string-downcase (symbol-name (hs-way c))) (hs-repeats c) (hostisa-us (hs-latency c))
                    (hostisa-us (hs-waste c)) (hostisa-us (hs-cpu c)) (hostisa-us (hs-lead c))))
           (host-newline)))

(defun hostisa-emit-c (name c)
  "the run time's table of host frame NAME under choice C, as C"
  (let* ((frame (hostisa-frame name)) (isa (getf frame :isa)) (steps (getf frame :steps))
         (order nil))
    ;; the steps in order: the start, the fixed steps as declared (the movable work where the choice put
    ;; it), the completion's wait last
    (dolist (s steps)
      (unless (and (getf (cdr s) :movable) (eq (hs-mix c) :after-present))
        (push (or (getf (cdr s) :op) (car s)) order))
      (when (and (getf (cdr s) :scanout) (eq (hs-mix c) :after-present))
        (dolist (m steps) (when (getf (cdr m) :movable) (push (or (getf (cdr m) :op) (car m)) order)))))
    (setq order (append '(start) (reverse order) '(wait)))
    (flet ((line (s) (host-write-string s) (host-newline)))
      (line (format nil "/* hostisa: frame ~A on ~A, made by src/isel/hostisa.lisp: do not edit */"
                    (string-downcase (symbol-name name)) (string-downcase (symbol-name isa))))
      (line "enum { HS_START, HS_GUEST, HS_MIX, HS_RASTER, HS_PRESENT, HS_WAIT };")
      (line "enum { HW_BLOCK, HW_HELPER, HW_FIBER, HW_POLL, HW_MUX };")
      (line "struct hostisa_step { unsigned char op, way; };")
      (line (format nil "#define HOSTISA_ANCHORED ~D" (if (eq (hs-anchor c) :vblank) 1 0)))
      (line (format nil "#define HOSTISA_LEAD_NS ~Dull" (hs-lead c)))
      (line (format nil "#define HOSTISA_LATCH_NS ~Dull" (hostsource-prop isa 'vblank :latch)))
      (line (format nil "#define HOSTISA_MARGIN_NS ~Dull" (- (hs-lead c) (hs-crit c) (hostsource-prop isa 'vblank :latch))))
      (line (format nil "#define HOSTISA_NSTEPS ~D" (length order)))
      (line "static const struct hostisa_step hostisa_frame[] = {")
      (dolist (o order)
        (line (format nil "	{ HS_~A, HW_~A }," (string-upcase (symbol-name o)) (string-upcase (symbol-name (hs-way c))))))
      (line "};"))))

;;; ---- fibers: a switch priced from the two sides' footprints

;; A footprint: (:gpr N :vec N :mxcsr t :x87cw t :errno t :tls-own (var ...) :sigmask t :canary t :thread K).
;; :gpr the callee-saved registers live at the switch point, :vec the callee-saved vector registers live
;; there, :tls-own the TLS variables whose value is the fiber's own (a fiber pinned to its thread shares the
;; rest with the thread, and never switches the TLS pointer).

(defun hostisa-union (a b)
  "the footprint a switch between A and B keeps"
  (list :gpr (max (or (getf a :gpr) 0) (or (getf b :gpr) 0))
        :vec (max (or (getf a :vec) 0) (or (getf b :vec) 0))
        :mxcsr (or (getf a :mxcsr) (getf b :mxcsr)) :x87cw (or (getf a :x87cw) (getf b :x87cw))
        :errno (or (getf a :errno) (getf b :errno))
        :tls-own (remove-duplicates (append (getf a :tls-own) (getf b :tls-own)))
        :sigmask (or (getf a :sigmask) (getf b :sigmask)) :canary (or (getf a :canary) (getf b :canary))))

(defun hostisa-cpu-prop (cpu key) (getf (cdr (or (assoc cpu *hostcpus*) (error "no host cpu ~A" cpu))) key))

(defun hostisa-units (cpu class)
  "the cost model's units (1000 a cycle) of CLASS on CPU's model"
  (cost-units (cost-class-entry (hostisa-cpu-prop cpu :model) class)))

(defun hostisa-switch (cpu fp)
  "a switch keeping footprint FP on CPU -> (units bytes): the saves and the loads, in the CPU's save forms"
  (let* ((regs (+ (min (getf fp :gpr) (hostisa-cpu-prop cpu :gpr)) 1))   ; the stack pointer with them
         (per (hostisa-cpu-prop cpu :save-regs)) (ib (hostisa-cpu-prop cpu :insn-bytes))
         (vec (min (getf fp :vec) (hostisa-cpu-prop cpu :vec))) (vper (or (hostisa-cpu-prop cpu :vsave-regs) 1))
         (insns (* 2 (+ (ceiling regs per) (ceiling vec vper))))
         (st (hostisa-units cpu :store)) (ld (hostisa-units cpu :load))
         ;; the stores and loads are throughput-bound whatever their form; a form's instructions cost
         ;; their decode (a quarter cycle each) and their bytes
         (units (+ (* (+ regs vec) (+ st ld)) (* insns 250)))
         ;; a register the ABI has the caller save is not the switch's (a switch is a call): only the
         ;; callee-saved ones of the CPU count
         (bytes (* insns ib)))
    (dolist (k '(:mxcsr :x87cw :errno :canary))
      (when (getf fp k) (setq units (+ units st ld) bytes (+ bytes (* 2 ib)))))
    (dolist (v (getf fp :tls-own))
      (declare (ignore v))
      (setq units (+ units (* 2 (+ st ld))) bytes (+ bytes (* 4 ib))))
    (when (getf fp :sigmask)                          ; sigprocmask: a syscall each way
      (setq units (+ units (* 2 (hostisa-cpu-prop cpu :syscall-units))) bytes (+ bytes (* 4 ib))))
    (list units bytes)))

(defun hostisa-pads (cpu fibers switches)
  "the switch code's form for SWITCHES ((from to count-a-frame) ...) between FIBERS ((name . footprint) ...)
   on CPU -> ((form units-a-frame bytes) ...), the best first: :pads (one a footprint pair), :shared (one pad
   of every fiber's union), :inline (at each site). The code runs a few times a frame, so it is cold: each
   64-byte line of it costs a miss a frame"
  (let* ((call (+ (* 2 (hostisa-units cpu :branch)) (hostisa-units cpu :store) (hostisa-units cpu :load)))
         (cb (hostisa-cpu-prop cpu :call-bytes)) (miss (* 1000 (hostisa-cpu-prop cpu :line-miss)))
         (all (reduce #'hostisa-union (mapcar #'cdr fibers)))
         (pairs nil) (out nil))
    (flet ((fp (n) (cdr (assoc n fibers)))
           (cold (bytes) (* miss (ceiling bytes 64))))
      ;; a pad a footprint pair (a pair and its reverse share a pad: the footprint is their union)
      (let ((units 0) (bytes 0))
        (dolist (s switches)
          (let* ((u (hostisa-union (fp (first s)) (fp (second s)))) (p (hostisa-switch cpu u)))
            (setq units (+ units (* (third s) (+ call (first p)))) bytes (+ bytes cb))
            (unless (member u pairs :test #'equal)
              (push u pairs)
              (setq bytes (+ bytes (second p) (hostisa-cpu-prop cpu :insn-bytes))))))
        (push (list :pads (+ units (cold bytes)) bytes) out))
      ;; one shared pad
      (let* ((p (hostisa-switch cpu all)) (units 0) (bytes (+ (second p) (hostisa-cpu-prop cpu :insn-bytes))))
        (dolist (s switches)
          (setq units (+ units (* (third s) (+ call (first p)))) bytes (+ bytes cb)))
        (push (list :shared (+ units (cold bytes)) bytes) out))
      ;; inlined at each site
      (let ((units 0) (bytes 0))
        (dolist (s switches)
          (let ((p (hostisa-switch cpu (hostisa-union (fp (first s)) (fp (second s))))))
            (setq units (+ units (* (third s) (first p))) bytes (+ bytes (second p)))))
        (push (list :inline (+ units (cold bytes)) bytes) out)))
    (sort out (lambda (a b) (or (< (second a) (second b)) (and (= (second a) (second b)) (< (third a) (third b))))))))

(defun hostisa-switch-ns (cpu units)
  "UNITS of CPU's model as ns at its clock"
  (floor units (hostisa-cpu-prop cpu :mhz)))

(defun hostisa-frame-fiber-ns (frame)
  "a switch between FRAME's machine fiber and its wait's fiber (:fibers, the first two) on its :cpu, ns"
  (let* ((cpu (getf frame :cpu)) (fibers (getf frame :fibers)))
    (hostisa-switch-ns cpu (first (hostisa-switch cpu (hostisa-union (cdr (first fibers)) (cdr (second fibers))))))))
