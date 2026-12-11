;;;; cputopo.lisp - the CPU's clusters of like cores, and the placement of the run's threads on them.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A CPU is not one pool of equal cores: big.LITTLE and DynamIQ clusters (Cortex-X, A7xx, A5xx), Intel's P and E
;;;; cores, AMD's CCDs (on a 9950X3D one CCD has 96 MiB of L3, the other 32 MiB). A cluster is a set of like cores
;;;; that share their last-level cache: one kind of core, one top clock, one L3. cmake/cputopo.cmake reads them on a
;;;; native build (sysfs) and writes <build>/gen/cputopo.lisp, one DEFCPUCLUSTER a cluster; docs/multigpu.md,
;;;; "The processor's clusters".
;;;;
;;;; Each cluster is a slot of the build's work (an sw slot, src/core/gpuslot.lisp), priced at its own clock and
;;;; cores, by its own cost model when its kind has one. TOPO-PLACE is the solver's placement of the run's threads:
;;;; each thread gets an affinity (a cluster and one physical core of it) or, when the cores run out, becomes a
;;;; fiber on a thread of its cluster. It runs at build time: the plan is a table of the kit.

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *cpu-clusters* nil
    "the build's clusters, in order: ((index :kind K :cpus (logical CPUs) :cores N :smt N :clock-mhz N :l3-kib N
     :capacity N :cost MODEL) ...)")

  (defvar *cpu-affinity* t
    "t when the build's host pins a thread to CPUs (host-sched-affinity: Linux's sched_setaffinity, FreeBSD's
     cpuset_setaffinity, Windows' SetThreadAffinityMask), nil where it has none (an i486 under DOS, macOS):
     <build>/gen/cputopo.lisp sets it, a constant of the build")

  (defun register-cpu-cluster (index props)
    (when (assoc index *cpu-clusters*)
      (error "defcpucluster: cluster ~D given twice" index))
    (dolist (k '(:cpus :cores :smt))
      (unless (getf props k)
        (error "defcpucluster ~D: no ~(~S~)" index k)))
    (setq *cpu-clusters* (sort (cons (cons index props) (copy-list *cpu-clusters*)) #'< :key #'car))
    index)

  (defun cpu-cluster (index)
    (or (cdr (assoc index *cpu-clusters*)) (error "no CPU cluster ~D (the build has ~D)" index (length *cpu-clusters*))))

  (defun cluster-speed (c)
    "a cluster's speed of one core, for the order of the placement: its capacity (the kernel's relative speed of
     a core, 1024 the fastest; Arm's cpu_capacity) times its clock"
    (* (or (getf c :capacity) 1024) (or (getf c :clock-mhz) 1)))

  (defun topo-place (threads &key (affinity *cpu-affinity*))
    "the placement of THREADS, ((name :need N :want W) ...) in the order of their importance: NEED the cores it
     takes (1 for a guest's CPU or the audio, a work slot's cores), WANT :fast (the fastest cores, the largest L3 to
     break a tie: a guest's CPU), :work (the cores left on every cluster: an sw slot's workers, one a physical core,
     its SMT siblings not taken: they share its vector units) or :slow (the slowest cluster: a thread that only
     waits). -> ((name cluster (cpu ...)) or (name :fiber other) ...): a thread with no core left is a fiber on
     OTHER, the last thread placed on the cluster it wanted. With no AFFINITY on the host, a thread that would
     have cores is (name :os n): N threads the system places"
    (let* ((clusters (sort (copy-list *cpu-clusters*)
                           (lambda (a b)
                             (let ((sa (cluster-speed (cdr a))) (sb (cluster-speed (cdr b))))
                               (or (> sa sb)
                                   (and (= sa sb) (> (or (getf (cdr a) :l3-kib) 0) (or (getf (cdr b) :l3-kib) 0))))))))
           ;; each cluster's physical cores, as the first logical CPU of each (the SMT siblings follow it)
           (free (mapcar (lambda (c)
                           (let* ((p (cdr c)) (smt (getf p :smt)) (cpus (getf p :cpus))
                                  (n (getf p :cores)))
                             (cons (car c) (subseq (sort (copy-list cpus) #'<) 0 (min n (floor (length cpus) smt))))))
                         clusters))
           (last-on (make-hash-table))
           (out nil))
      (flet ((take (cl n)
               (let* ((cell (assoc cl free)) (got (subseq (cdr cell) 0 (min n (length (cdr cell))))))
                 (setf (cdr cell) (nthcdr (length got) (cdr cell)))
                 got)))
        (dolist (th threads (if affinity
                                (nreverse out)
                                (mapcar (lambda (p) (if (eq (second p) :fiber) p (list (first p) :os (length (third p)))))
                                        (nreverse out))))
          (destructuring-bind (name &key (need 1) (want :fast)) th
            (case want
              (:work
               ;; the cores left on every cluster, each cluster its own share: (name cluster cpus) a cluster
               (let ((any nil))
                 (dolist (c clusters)
                   (let ((got (take (car c) (length (cdr (assoc (car c) free))))))
                     (when got
                       (setq any t)
                       (push (list name (car c) got) out)
                       (setf (gethash (car c) last-on) name))))
                 (unless any
                   (push (list name :fiber (gethash (car (first clusters)) last-on)) out))))
              (t
               ;; NEED cores from the clusters in their order (fastest first, or slowest for :slow), across
               ;; clusters when the first has fewer; none left: a fiber on the last thread of the first cluster
               (let ((order (if (eq want :slow) (reverse clusters) clusters))
                     (left need))
                 (dolist (c order)
                   (when (> left 0)
                     (let ((got (take (car c) left)))
                       (when got
                         (push (list name (car c) got) out)
                         (setf (gethash (car c) last-on) name)
                         (setq left (- left (length got)))))))
                 (when (= left need)
                   (push (list name :fiber (or (gethash (car (first order)) last-on)
                                               (some (lambda (c) (gethash (car c) last-on)) order)))
                         out)))))))))))

(defmacro defcpucluster (index &rest props)
  "CPU cluster INDEX of the build: :kind (core, atom, an Arm part), :cpus (its logical CPUs), :cores (its physical
   cores), :smt (logical CPUs a core), :clock-mhz, :l3-kib, :capacity (0 to 1024), :cost (its cost model, or nil
   for the build's CPU model). <build>/gen/cputopo.lisp has one a cluster"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (register-cpu-cluster ,index ',props)))
