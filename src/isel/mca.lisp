;;;; mca.lisp - microarchitectural block and DAG cost simulator (port of ucas src/x86mca.c).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The ISA-neutral simulator, in Common Lisp: MCA-RUN simulates a block or a
;;;; loop cycle by cycle, and MCA-DAG-COST gives the analytic DAG cost.
;;;;
;;;; An instruction descriptor is a list (or vector) of 7, 10, 11 or 12 elements:
;;;;   (lat rtp uops ports d0 d1 d2 [c0 c1 c2 [nop [class]]])
;;;; where LAT and RTP are latency and reciprocal throughput in cycles, UOPS
;;;; fused-domain uops, PORTS the execution-port bitmask, D0..D2 producer
;;;; indices (-1 for none), C0..C2 carried-dependency flags (0/1 or nil/t),
;;;; NOP marks a zero-uop placeholder (ucas's XC_NONE), and CLASS is the
;;;; register class of the result (1 to 3; 0 or absent: not counted).
;;;;
;;;; Register pressure (MCA-DAG-COST's REGS, (spill n1 n2 n3)): the most values
;;;; of each class live at once, in the order of the block (MCA-LIVE), against
;;;; the N registers of the class (0: no limit). Each value past them is
;;;; spilled: a store and a reload, 2 more uops and SPILL more cycles. With no
;;;; class past its registers the price is the plain DAG cost: it never falls
;;;; below it, and the ports, uops and latency stay in it.

(in-package :isel)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (export '(mca-ports-mask mca-run mca-dag-cost mca-cost-units
            mca-live mca-live-of))

  (defconstant +mca-maxport+ 12)
  (defconstant +mca-liters+ 160)
  (defconstant +mca-lfrom+ 40)
  (defconstant +mca-huge+ 1.0d300)

  (defun mca-ports-mask (ports-str port-names)
    "bitmask of the space-separated port names in PORTS-STR against PORT-NAMES
     (a list of strings, index -> bit). Returns nil if PORTS-STR is nil/empty
     or names a port not in PORT-NAMES."
    (when (and (stringp ports-str) (> (length ports-str) 0) port-names)
      (let ((mask 0) (len (length ports-str)) (i 0) (any nil))
        (loop while (< i len) do
          (loop while (and (< i len) (char= (char ports-str i) #\Space)) do (incf i))
          (when (< i len)
            (let ((start i))
              (loop while (and (< i len) (not (char= (char ports-str i) #\Space))) do (incf i))
              (let* ((tok (subseq ports-str start i))
                     (pos (position tok port-names :test #'string=)))
                (unless (and pos (< pos +mca-maxport+))
                  (return-from mca-ports-mask nil))
                (setq mask (logior mask (ash 1 pos)) any t)))))
        (and any (> mask 0) mask))))

  ;; ---- the simulator (as ucas src/x86mca.c) ----

  (defun mca-unpack-insn (entry)
    "-> (lat-f32 rtp-f32 uops ports d0 d1 d2 c0 c1 c2 nop class)"
    (let* ((v (if (vectorp entry) entry (coerce entry 'vector)))
           (nf (length v)))
      (vector (float (svref v 0) 1.0)
              (float (svref v 1) 1.0)
              (svref v 2)
              (svref v 3)
              (svref v 4)
              (svref v 5)
              (svref v 6)
              (if (>= nf 10) (if (and (svref v 7) (not (eql (svref v 7) 0))) 1 0) 0)
              (if (>= nf 10) (if (and (svref v 8) (not (eql (svref v 8) 0))) 1 0) 0)
              (if (>= nf 10) (if (and (svref v 9) (not (eql (svref v 9) 0))) 1 0) 0)
              (if (>= nf 11) (if (and (svref v 10) (not (eql (svref v 10) 0))) 1 0) 0)
              (if (= nf 12) (svref v 11) 0))))

  (defun mca-unit-bound-p (in)
    (let ((rtp (svref in 1)) (uops (svref in 2)) (np (logcount (svref in 3))))
      (and (>= rtp 2.0)
           (> (* rtp (float np 1.0)) (* 1.5 (float uops 1.0))))))

  (defun mca-pressure (ins)
    "INS' load of each port (a vector of +MCA-MAXPORT+), the least a fractional spread of their uops
     can give, whatever their order: each instruction asks for its demand on its set of ports (a
     unit-bound one, its reciprocal throughput on its first port and its other uops on the set; another,
     the larger of its reciprocal throughput on each port and its uops); the densest set of ports, the
     most demand of the instructions held in it for each port, sets the load of each of its ports, and
     the rest is spread again without it (the load of the busiest port is the least that any spread
     gives: the demand of a set cannot leave it)"
    (let* ((n (length ins))
           (mk (make-array (* 2 n) :initial-element 0))
           (dm (make-array (* 2 n) :initial-element 0.0d0))
           (dn (make-array (* 2 n) :initial-element nil))
           (k 0) (alive 0)
           (pr (make-array +mca-maxport+ :initial-element 0.0d0)))
      (flet ((ask (mask d)
               (when (and (> mask 0) (> d 0.0d0))
                 (let ((j (position mask mk :end k)))
                   (if j
                       (incf (svref dm j) d)
                       (setf (svref mk k) mask (svref dm k) d k (1+ k))))
                 (setq alive (logior alive mask)))))
        (dotimes (i n)
          (let* ((c (svref ins i)) (ports (logand (svref c 3) (1- (ash 1 +mca-maxport+)))) (np (logcount ports)))
            (when (and (= (svref c 10) 0) (> np 0))
              (if (mca-unit-bound-p c)
                  (progn (ask (logand ports (- ports)) (float (svref c 1) 1.0d0))
                         (ask ports (float (1- (svref c 2)) 1.0d0)))
                  (let ((rn (* (svref c 1) (float np 1.0))) (uo (float (svref c 2) 1.0)))
                    (ask ports (float (if (> rn uo) rn uo) 1.0d0))))))))
      (loop while (> alive 0) do
        (let ((best -1.0d0) (bs 0) (s alive))
          (loop while (> s 0) do
            (let ((d 0.0d0))
              (dotimes (j k)
                (when (and (not (svref dn j)) (= 0 (logandc2 (logand (svref mk j) alive) s)))
                  (incf d (svref dm j))))
              (let ((r (/ d (float (logcount s) 1.0d0))))
                (when (or (> r (+ best 1.0d-9))
                          (and (>= r (- best 1.0d-9)) (> (logcount s) (logcount bs))))
                  (setq best r bs s))))
            (setq s (logand (1- s) alive)))
          (when (<= best 1.0d-9) (return))
          (dotimes (p +mca-maxport+)
            (when (logbitp p bs) (setf (svref pr p) best)))
          (dotimes (j k)
            (when (and (not (svref dn j)) (= 0 (logandc2 (logand (svref mk j) alive) bs)))
              (setf (svref dn j) t)))
          (setq alive (logandc2 alive bs))))
      pr))

  (defun mca-latency-bound (ins loop-p)
    (let* ((n (length ins))
           (iters (if loop-p +mca-liters+ 1))
           (tm (make-array (* n iters) :element-type 'double-float :initial-element 0.0d0)))
      (dotimes (it iters)
        (dotimes (i n)
          (let ((c (svref ins i)) (s 0.0d0))
            (dotimes (k 3)
              (let ((d (svref c (+ 4 k))))
                (when (>= d 0)
                  (let ((car-p (= (svref c (+ 7 k)) 1)))
                    (unless (and car-p (= it 0))
                      (let ((v (aref tm (+ (* (if car-p (1- it) it) n) d))))
                        (when (> v s) (setq s v))))))))
            (setf (aref tm (+ (* it n) i)) (+ s (float (svref c 0) 1.0d0))))))
      (if (not loop-p)
          (let ((best 0.0d0))
            (dotimes (i n best)
              (when (> (aref tm i) best) (setq best (aref tm i)))))
          (let ((a 0.0d0) (z 0.0d0))
            (dotimes (i n)
              (let ((va (aref tm (+ (* (1- +mca-lfrom+) n) i)))
                    (vz (aref tm (+ (* (1- iters) n) i))))
                (when (> va a) (setq a va))
                (when (> vz z) (setq z vz))))
            (/ (- z a) (float (- iters +mca-lfrom+) 1.0d0))))))

  (defun mca-limit-keyword (lat port fe)
    (cond ((and (>= lat port) (>= lat fe)) :latency)
          ((>= port fe) :port)
          (t :frontend)))

  (defun mca-run (width rob sched nport insns &optional loop-p)
    "Cycle-level OOO block/loop MCA simulation -> (cycles lat port fe uops
     busiest limit pressure-vec)."
    (let* ((ins (coerce (map 'list #'mca-unpack-insn insns) 'vector))
           (n (length ins)))
      (when (= n 0)
        (return-from mca-run
          (list 0.0d0 0.0d0 0.0d0 0.0d0 0.0d0 0 :latency (make-array nport :initial-element 0.0d0))))
      (let* ((iters (if loop-p +mca-liters+ 1))
             (tot (* n iters))
             (done (make-array tot :element-type 'double-float :initial-element +mca-huge+))
             (left (make-array tot :element-type 'fixnum :initial-element 0))
             (mainleft (make-array tot :element-type 'fixnum :initial-element 0))
             (pfree (make-array +mca-maxport+ :element-type 'double-float :initial-element 0.0d0))
             (pload (make-array +mca-maxport+ :element-type 'double-float :initial-element 0.0d0))
             (ret 0) (disp 0) (first-i 0) (cyc 0.0d0)
             (fe-uops 0.0d0) (cycles 0.0d0))
        (dotimes (i tot)
          (let ((c (svref ins (mod i n))))
            (if (= (svref c 10) 1)
                (setf (aref left i) 0 (aref done i) 0.0d0)
                (setf (aref left i) (if (> (svref c 2) 0) (svref c 2) 1)
                      (aref mainleft i) (if (mca-unit-bound-p c) 1 0)))))
        (dotimes (i n)
          (let ((c (svref ins i)))
            (when (= (svref c 10) 0)
              (incf fe-uops (float (svref c 2) 1.0d0)))))
        (let ((max-cyc (+ (* (float tot 1.0d0) 400.0d0) 1000.0d0)))
          (loop while (and (< ret tot) (< cyc max-cyc)) do
            (let ((budget width) (inwin 0))
              (loop while (and (< ret disp) (<= (aref done ret) cyc)) do (incf ret))
              (loop while (and (< disp tot) (< (- disp ret) rob)) do
                (let* ((m (svref ins (mod disp n)))
                       (uo (if (= (svref m 10) 1) 0 (svref m 2))))
                  (when (and (> uo budget) (< budget width)) (return))
                  (decf budget uo)
                  (incf disp)
                  (when (<= budget 0) (return))))
              (loop while (and (< first-i disp) (= (aref left first-i) 0)) do (incf first-i))
              (loop for i from first-i below disp
                    while (< inwin sched) do
                (when (> (aref left i) 0)
                  (incf inwin)
                  (let* ((m (svref ins (mod i n)))
                         (it (floor i n))
                         (ready t))
                    (dotimes (k 3)
                      (when ready
                        (let ((d (svref m (+ 4 k))))
                          (when (>= d 0)
                            (let ((car-p (= (svref m (+ 7 k)) 1)))
                              (unless (and car-p (= it 0))
                                (let ((gi (+ (* (if car-p (1- it) it) n) d)))
                                  (when (or (>= gi disp) (> (aref done gi) cyc))
                                    (setq ready nil)))))))))
                    (when ready
                      (let* ((ports (svref m 3))
                             (np (logcount ports))
                             (ub (mca-unit-bound-p m)))
                        (loop while (> (aref left i) 0) do
                          (let ((best -1) (occ 0.0d0))
                            (dotimes (p +mca-maxport+)
                              (when (and (logbitp p ports) (<= (aref pfree p) cyc)
                                         (or (< best 0) (< (aref pload p) (aref pload best))))
                                (setq best p)))
                            (when (< best 0) (return))
                            (when (>= (aref done i) (/ +mca-huge+ 2.0d0))
                              (setf (aref done i)
                                    (+ cyc (float (if (> (svref m 0) 0.0) (svref m 0) 1.0) 1.0d0))))
                            (cond
                              ((= (aref mainleft i) 1)
                               (let ((fp -1))
                                 (dotimes (p +mca-maxport+)
                                   (when (logbitp p ports) (setq fp p) (return)))
                                 (when (or (< fp 0) (> (aref pfree fp) cyc)) (return))
                                 (setq best fp occ (float (svref m 1) 1.0d0))
                                 (setf (aref mainleft i) 0)))
                              (ub (setq occ 1.0d0))
                              (t
                               (let* ((den (if (> (svref m 2) 0) (svref m 2) 1))
                                      (o (float (/ (* (svref m 1) (float np 1.0)) (float den 1.0)) 1.0d0)))
                                 (setq occ (if (< o 1.0d0) 1.0d0 o)))))
                            (setf (aref pfree best) (+ cyc occ))
                            (incf (aref pload best) occ)
                            (decf (aref left i))))))))))
            (incf cyc 1.0d0)))
        (if loop-p
            (let ((t-from 0.0d0) (t-to 0.0d0))
              (loop for i from (* (1- +mca-lfrom+) n) below (* +mca-lfrom+ n) do
                (when (> (aref done i) t-from) (setq t-from (aref done i))))
              (loop for i from (* (1- iters) n) below tot do
                (when (> (aref done i) t-to) (setq t-to (aref done i))))
              (setq cycles (/ (- t-to t-from) (float (- iters +mca-lfrom+) 1.0d0))))
            (dotimes (i tot)
              (when (and (> (aref done i) cycles) (< (aref done i) +mca-huge+))
                (setq cycles (aref done i)))))
        (let* ((pr (mca-pressure ins))
               (busiest 0))
          (dotimes (p +mca-maxport+)
            (when (> (svref pr p) (svref pr busiest)) (setq busiest p)))
          (let* ((port-bound (svref pr busiest))
                 (fe-bound (/ fe-uops (float width 1.0d0)))
                 (lat-bound (mca-latency-bound ins loop-p))
                 (pvec (make-array nport :initial-element 0.0d0)))
            (dotimes (p nport) (setf (svref pvec p) (svref pr p)))
            (list cycles lat-bound port-bound fe-bound fe-uops busiest
                  (mca-limit-keyword lat-bound port-bound fe-bound) pvec))))))

  (defun mca-su-need (kids self)
    "Sethi-Ullman over one node: KIDS ((need . hold) ...) in the order of
     NEED - HOLD, the larger first (stable) -> the registers the node needs;
     SELF: its result is of the class. An operand needs at least what it
     holds, so NEED is never below what all of them hold"
    (let ((need 0) (held 0))
      (dolist (k (stable-sort (copy-list kids) #'> :key (lambda (k) (- (car k) (cdr k)))))
        (setq need (max need (+ held (car k))) held (+ held (cdr k))))
      (if self (max need 1) need)))

  (defun mca-live-of (ins)
    "INS unpacked (MCA-UNPACK-INSN) -> (live1 live2 live3), the registers of each class the block needs at
     once in the best order of each instruction's operands"
    (let* ((n (length ins)) (need (make-array (* n 4) :initial-element 0))
           (seen (make-array n :initial-element nil)) (live (list 0 0 0)))
      (dotimes (i n)
        (let* ((c (svref ins i))
               (ds (remove-duplicates
                    (loop for k below 3
                          for d = (svref c (+ 4 k))
                          when (and (>= d 0) (= (svref c (+ 7 k)) 0) (< d i)) collect d)
                    :from-end t)))
          (loop for cls from 1 to 3
                do (let ((nd (mca-su-need
                              (mapcar (lambda (d)
                                        (let ((hold (if (= (svref (svref ins d) 11) cls) 1 0)))
                                          (cons (if (svref seen d) hold (svref need (+ (* d 4) cls))) hold)))
                                      ds)
                              (= (svref c 11) cls))))
                     (setf (svref need (+ (* i 4) cls)) nd)
                     (setf (nth (1- cls) live) (max (nth (1- cls) live) nd))))
          (dolist (d ds) (setf (svref seen d) t))))
      live))

  (defun mca-dag-cost (width rob sched nport insns &optional regs)
    "Analytic steady-state DAG cost: max(port_bound, fe_bound, lat_bound / overlap),
     with REGS ((spill n1 n2 n3)) the spills of the values past the registers
     added -> (dag-cost lat port fe uops busiest live spills)."
    (declare (ignore nport))
    (let* ((ins (coerce (map 'list #'mca-unpack-insn insns) 'vector))
           (n (length ins)))
      (when (= n 0)
        (return-from mca-dag-cost (list 0.0d0 0.0d0 0.0d0 0.0d0 0.0d0 0 (list 0 0 0) 0)))
      (let* ((pr (mca-pressure ins))
             (busiest 0)
             (uops 0.0d0))
        (dotimes (p +mca-maxport+)
          (when (> (svref pr p) (svref pr busiest)) (setq busiest p)))
        (dotimes (i n)
          (let ((c (svref ins i)))
            (when (= (svref c 10) 0)
              (incf uops (float (svref c 2) 1.0d0)))))
        (let* ((port-bound (svref pr busiest))
               (fe-bound (/ uops (float width 1.0d0)))
               (lat-bound (mca-latency-bound ins nil))
               (win (float (min sched rob) 1.0d0))
               (ov (if (> uops 0.0d0) (max 1.0d0 (/ win uops)) 1.0d0))
               (c (max port-bound fe-bound (/ lat-bound ov)))
               (live (mca-live-of ins))
               (spills (if (and regs (> c 0.0d0))
                           (loop for l in live for k in (cdr regs)
                                 when (and (> k 0) (> l k)) sum (- l k))
                           0)))
          (if (= spills 0)
              (list c lat-bound port-bound fe-bound uops busiest live 0)
              ;; a store and a reload for each spill, and its cycles
              (let* ((uops2 (+ uops (* 2.0d0 spills)))
                     (fe2 (/ uops2 (float width 1.0d0)))
                     (ov2 (max 1.0d0 (/ win uops2))))
                (list (+ (max port-bound fe2 (/ lat-bound ov2))
                         (* spills (float (float (max 0 (car regs)) 1.0) 1.0d0)))
                      lat-bound port-bound fe2 uops2 busiest live spills)))))))

  (defun mca-live (insns)
    "-> (live1 live2 live3): the most values of each register class live at
     once when INSNS run in their order (MCA-LIVE-OF)"
    (seventh (mca-dag-cost 1 1 1 1 insns)))

  (defun mca-cost-units (dag-cost lat-bound &optional (uops 0))
    "Integer matcher units from MCA DAG cost, critical-path latency, and
     fused-domain uops: round(1000 * dag_cost) + round(lat_bound) + round(uops).
     Steady-state throughput (dag_cost) decides; latency and uop count break
     ties so a tighter sequence beats a padded one with the same bottleneck."
    (+ (round (* 1000.0d0 dag-cost)) (round lat-bound) (round uops))))
