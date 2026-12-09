;;;; bus.lisp - a machine's memory map under an ISA's loads, stores and fetches: one layer for every ISA.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; An ISA whose machines may have devices in the address space has a build
;;;; switch, XSPE_<ISA>_BUS (cmake/switch.cmake: mips-bus, hexagon-bus ...).
;;;; With it on, the ISA's files load its src/isa/<isa>/bus.lisp, which is
;;;; one DEFBUS form: the bus functions with the flat memory as their
;;;; default, and the ISA's memory declared again with that bus (core's MEM
;;;; and SET-MEM then call them, mem.lisp DEFMEM :bus). A build with the
;;;; switch off loads no such file: its accesses are the flat memory's,
;;;; inline, and pay nothing for the bus.
;;;;
;;;;   (defbus PREFIX STATE &key order addr-width sizes fetch lanes bus)
;;;;
;;;;   PREFIX-readN (a) -> the N-bit value in ORDER     N in SIZES
;;;;   PREFIX-writeN (a v) -> nil
;;;;   PREFIX-fetchF (a) -> the instruction word         F = FETCH, when given: the F-bit read
;;;;                                                     until the machine tells them apart
;;;;
;;;; ORDER is the ISA's byte order, a keyword or a model form (expanded with
;;;; STATE's ISA in scope); ADDR-WIDTH the address's width as DEFMEM's;
;;;; LANES (:sizes (8 16) :shift MACRO) makes the writes of those sizes take
;;;; the CPU's data lines, a 32-bit word, of which memory takes the access's
;;;; lanes, (ldb (byte N (MACRO N/8 a)) lines) (the MIPS models' SB and SH,
;;;; src/isa/mips/state.lisp SET-MEM-LANES); BUS is DEFMEM's :bus value
;;;; (default PREFIX; a model form when the prefix depends on the model, as
;;;; the VR4300's data cache). The functions are declared notinline: the
;;;; machine's own definitions, loaded later, are the ones ECL calls and
;;;; ctil lowers (docs/lisp.md, "Packages").
;;;;
;;;; A machine defines the functions again, by hand (the PS1's
;;;; src/sys/ps1/bus.lisp: mirrors, bus errors, lanes, a cost a word) or
;;;; from its map, declared once:
;;;;
;;;;   (defbusmap PREFIX STATE &key order sizes devices)
;;;;     DEVICES: ((NAME BASE SIZE :read RFN :write WFN [:share S]) ...)
;;;;     (RFN offset bytes) -> the value (up to 64 bits), (WFN offset bytes value) -> nil
;;;;
;;;; and the build decides how a device access reaches the device: the
;;;; MMIO mechanism (below), per guest/host pair.
;;;;
;;;; ---- the MMIO mechanism: a call an access, or a host fault -----------------------------
;;;;
;;;; Two ways for a guest's access to reach a device:
;;;;
;;;;   :call   every load and store is a call of the bus function, which
;;;;           compares the address with the window of the map's devices,
;;;;           then with each device's range, and calls the device or the
;;;;           flat memory. Every access pays the call and the window's
;;;;           compare, devices or not.
;;;;   :fault  the bus functions are the flat memory's, inline; the device
;;;;           pages are host memory mapped with no access (PROT_NONE), so
;;;;           an access to one faults on the host, and the fault handler
;;;;           decodes the faulting host instruction, calls the device
;;;;           through the map and resumes after the instruction. RAM pays
;;;;           nothing; a device access pays the fault.
;;;;
;;;; Which one a build uses is not the machine's choice: the machine
;;;; declares its map once (DEFBUSMAP), and BUS-MMIO-MECHANISM chooses at
;;;; build time from the pair's costs:
;;;;
;;;;   :fault when the pair can fault (DEFBUS-FAULT-HOST) and
;;;;          fault-units * share < call-units * 1000000
;;;;   :call  otherwise
;;;;
;;;; SHARE is the devices' accesses per million of the guest's memory
;;;; accesses (DEFBUSMAP's :share, summed; a machine's estimate from its
;;;; runs), CALL-UNITS the bus call's price on the host (a call, a return
;;;; and the window's compare: BUS-CALL-UNITS), FAULT-UNITS the pair's
;;;; measured fault round trip in the same units.
;;;;
;;;; No host of this tree can fault yet: no resolute installs a SIGSEGV or
;;;; SIGBUS handler, none maps guest pages PROT_NONE, and no recompiler or
;;;; interpreter can resume a guest access after a host fault. A pair that
;;;; could would declare (DEFBUS-FAULT-HOST guest host :units N) and need:
;;;;   1. the resolute: device pages of the flat memory mapped PROT_NONE at
;;;;      start (the map's ranges, a table the handler reads), a
;;;;      sigaction(SIGSEGV/SIGBUS, SA_SIGINFO) handler;
;;;;   2. the handler: the faulting address (si_addr) minus the memory's
;;;;      base to the guest physical address, the device found in the map's
;;;;      table, the host instruction at the context's pc decoded (its
;;;;      width, direction and register: the handful of load and store forms
;;;;      the interpreter's or the recompiler's tiles emit for MEM and
;;;;      SET-MEM, known at build time), the device's RFN or WFN called, the
;;;;      register written, the pc stepped past the instruction;
;;;;   3. the order of the guest's effects: a device write that raises an
;;;;      interrupt is seen at the next packet as with :call, as the
;;;;      handler returns before the guest's next instruction.
;;;; Until then every pair is :call (bus-mmio-mechanism).
;;;;
;;;; Measured on the build machine (an i5-9400, FreeBSD 15.1, clang 19, 2026-12-09):
;;;; a load from a PROT_NONE page answered by a SIGSEGV handler that sets
;;;; the register and steps rip, 1135 ns the round trip; a call of a bus
;;;; function that compares the window and returns, 0.9 ns more than the
;;;; flat load. So :fault pays when the devices take fewer than about 800
;;;; of a million accesses: a recompiler's pair whose devices are rare. In
;;;; the Hexagon interpreter (src/sys/adsp, 227 ns a packet) the bus with
;;;; the DSPs' map costs 4% on a loop of loads and stores (about 7 ns an
;;;; access, far more than the call alone: the C compiler's code around the
;;;; call, not measured further), the devices' share is near 0, and the
;;;; fault would win there too once a host can take it.

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun bus-size-type (n) (ecase n (8 'u8) (16 'u16) (32 'u32) (64 'u64) (128 'u128)))

  (defun bus-names (prefix dir sizes)
    (mapcar (lambda (n) (bus-fn prefix dir n)) sizes))

  (defun bus-order-form (order n)
    "the ORDER argument of an N-bit flat access: none for a byte"
    (if (= n 8) nil (list order))))

(defmacro defbus (prefix state &key (order :be) (addr-width 32) (sizes '(8 16 32 64)) fetch lanes (bus nil bus-p))
  "the bus functions of the ISA of state type STATE, PREFIX-readN, PREFIX-writeN (N in SIZES) and
   PREFIX-fetchF (F = FETCH), with the flat memory in ORDER as their default, and the ISA's memory
   declared again with the bus (DEFMEM :bus BUS, default PREFIX)"
  (let* ((atype (if (> addr-width 32) 'u64 'u32))
         (lane-sizes (getf lanes :sizes)) (shift (getf lanes :shift))
         (fetch-fn (when fetch (bus-fn prefix "FETCH" fetch))))
    (when (and lane-sizes (not shift)) (error "DEFBUS ~S: :lanes ~S needs a :shift" prefix lanes))
    `(progn
       (declaim (notinline ,@(when fetch-fn (list fetch-fn))
                           ,@(bus-names prefix "READ" sizes) ,@(bus-names prefix "WRITE" sizes)))
       ,@(loop for n in sizes
               collect `(defun ,(bus-fn prefix "READ" n) (a)
                          (declare (type ,atype a))
                          (with-isa (,state) (mem-read ,n a ,@(bus-order-form order n)))))
       ,@(when fetch-fn
           `((defun ,fetch-fn (a) (declare (type ,atype a)) (,(bus-fn prefix "READ" fetch) a))))
       ,@(loop for n in sizes
               collect (if (member n lane-sizes)
                           `(defun ,(bus-fn prefix "WRITE" n) (a lines)
                              (declare (type ,atype a lines))
                              (with-isa (,state)
                                (mem-write ,n a (ldb (byte ,n (,shift ,(floor n 8) a)) lines) ,@(bus-order-form order n)))
                              nil)
                           `(defun ,(bus-fn prefix "WRITE" n) (a v)
                              (declare (type ,atype a) (type ,(bus-size-type n) v))
                              (with-isa (,state) (mem-write ,n a v ,@(bus-order-form order n)))
                              nil)))
       (defmem ,state :order ,order :addr-width ,addr-width :bus ,(if bus-p bus prefix)))))

;;; ---- the MMIO mechanism of a pair ---------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *bus-fault-hosts* nil
    "the (guest host units) of the pairs that can take a device access as a host fault (DEFBUS-FAULT-HOST)")

  (defun bus-build-host ()
    "the build's CPU host (its build model's :rec-host), :x86 when no build is loaded"
    (getf (find-model 'build nil) :rec-host :x86))

  (defun bus-call-units (ndevices)
    "a memory access's price through the bus in cost units (docs/cost.md: 1000 a cycle of
     throughput): a call and a return, a cycle each, and the window's subtract, compare and
     branch (DEFBUSMAP), a cycle each; NDEVICES is the map's, whose compares only device
     accesses pay"
    (declare (ignore ndevices))
    (+ (* 2 1000) (* 3 1000)))

  (defun bus-mmio-mechanism (guest &key (host (bus-build-host)) (share 0) (ndevices 1))
    "the MMIO mechanism of GUEST's accesses on HOST: :fault when the pair can fault and the faults of
     SHARE device accesses a million cost less than a million bus calls, else :call"
    (let ((f (find-if (lambda (e) (and (eq (first e) guest) (eq (second e) host))) *bus-fault-hosts*)))
      (if (and f (< (* (third f) share) (* (bus-call-units ndevices) 1000000)))
          :fault
          :call))))

(defmacro defbus-fault-host (guest host &key units)
  "declare that GUEST's accesses on HOST can reach a device through a host fault (bus.lisp, \"The
   MMIO mechanism\"), a round trip of UNITS"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (push (list ',guest ',host ,units) *bus-fault-hosts*)
     ',guest))

(defmacro defbusmap (prefix state &key (order :be) (sizes '(8 16 32 64)) devices)
  "a machine's map, declared once: DEVICES ((name base size :read rfn :write wfn [:share s]) ...) over
   the flat memory. The bus functions of PREFIX (DEFBUS) are defined again by the build's mechanism
   for STATE's ISA on its host (BUS-MMIO-MECHANISM): :call, a compare a device in every access"
  (let* ((share (reduce #'+ devices :key (lambda (d) (getf (cdddr d) :share 0))))
         (mech (bus-mmio-mechanism state :share share :ndevices (length devices))))
    (unless (eq mech :call)
      (error "DEFBUSMAP ~S: the ~S mechanism has no host side yet (src/core/bus.lisp)" prefix mech))
    (flet ((dispatch (a otherwise k)
             ;; (wrap 32 (- a base)) < size: one subtract and an unsigned compare a device, inside
             ;; one such compare of the window that holds them all (RAM's accesses pay that one)
             (let ((lo (reduce #'min devices :key #'second))
                   (hi (reduce #'max devices :key (lambda (d) (+ (second d) (third d))))))
               `(if (< (wrap 32 (- ,a ,lo)) ,(- hi lo))
                    (cond ,@(loop for (nil base size . props) in devices
                                  collect `((< (wrap 32 (- ,a ,base)) ,size) ,(funcall k props `(wrap 32 (- ,a ,base)))))
                          (t ,otherwise))
                    ,otherwise))))
      `(progn
         (eval-when (:compile-toplevel :load-toplevel :execute)
           (setf (getf (gethash ',state *mems*) :busmap) '(:mechanism ,mech :devices ,devices)))
         ,@(loop for n in sizes
                 collect `(defun ,(bus-fn prefix "READ" n) (a)
                            (declare (type u32 a))
                            ,(dispatch 'a `(with-isa (,state) (mem-read ,n a ,@(bus-order-form order n)))
                                       (lambda (props off) `(wrap ,n (,(getf props :read) ,off ,(floor n 8)))))))
         ,@(loop for n in sizes
                 collect `(defun ,(bus-fn prefix "WRITE" n) (a v)
                            (declare (type u32 a) (type ,(bus-size-type n) v))
                            ,(dispatch 'a `(with-isa (,state) (mem-write ,n a v ,@(bus-order-form order n)))
                                       (lambda (props off) `(,(getf props :write) ,off ,(floor n 8) (wrap 64 v))))
                            nil))))))
