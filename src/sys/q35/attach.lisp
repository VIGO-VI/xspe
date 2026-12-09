;;;; attach.lisp - how a device attaches to the Q35 board: PCI functions on bus 0, legacy port ranges, fixed MMIO windows.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; The interface of README.md, "The attach interface". A glue file of
;;;; src/sys/q35 declares its device with one of the macros below; each
;;;; declaration is kept at build time, and board.lisp (loaded after every
;;;; glue file) makes the board's decode from them: a COND over the declared
;;;; ranges and functions, each calling the device's functions by their
;;;; names (NAME-CFG-READ ...). Nothing is looked up at run time.

(in-package :sys.q35)

(eval-when (:compile-toplevel :load-toplevel :execute)
  ;; each: (name dev fn io mmio tick rom vga)
  (defvar *q35-pci* nil)
  ;; each: (name (lo hi) ...)
  (defvar *q35-ports* nil)
  ;; each: (name base size)
  (defvar *q35-mmio* nil)
  ;; each: (name): NAME-RESET called at power-on and reset, in load order
  (defvar *q35-resets* nil)
  ;; each: (name): NAME-SYNC and NAME-NEXT, a device with time of its own (timers-sync, next-event)
  (defvar *q35-timers* nil)

  (defun q35-keep (var entry)
    "ENTRY into the list of symbol VAR, replacing one of the same name: the declarations in load order"
    (set var (append (remove (first entry) (symbol-value var) :key #'first) (list entry)))
    nil)

  (defun q35-fn (name suffix)
    "the symbol NAME-SUFFIX of SYS.Q35, where every glue file is (a name may be a symbol another package exports,
     the name of its device's structure)"
    (intern (format nil "~A-~A" (symbol-name name) suffix) (find-package :sys.q35))))

(defmacro define-q35-pci (name &key dev (fn 0) io mmio tick rom vga)
  "a PCI function of bus 0 at device DEV, function FN; the glue defines NAME-RESET, NAME-CFG-READ (off), NAME-CFG-WRITE
   (off v mask), NAME-LINE, and with :IO, :MMIO, :TICK, :ROM, :VGA the hooks README.md lists"
  (unless (and (integerp dev) (<= 0 dev 31) (integerp fn) (<= 0 fn 7))
    (error "define-q35-pci ~A: :dev 0-31 and :fn 0-7, not ~A and ~A" name dev fn))
  (let ((clash (find-if (lambda (e) (and (not (eq (first e) name)) (= (second e) dev) (= (third e) fn))) *q35-pci*)))
    (when clash (error "define-q35-pci ~A: 00:~2,'0X.~D is ~A's already" name dev fn (first clash))))
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (q35-keep '*q35-pci* '(,name ,dev ,fn ,io ,mmio ,tick ,rom ,vga))))

(defmacro define-q35-ports (name &rest ranges)
  "legacy I/O port ranges (LO HI), inclusive; the glue defines NAME-PORT-READ (port size) and NAME-PORT-WRITE (port size v)"
  (dolist (r ranges)
    (unless (and (consp r) (integerp (first r)) (integerp (second r)) (<= 0 (first r) (second r) #xFFFF))
      (error "define-q35-ports ~A: a range is (LO HI) with 0 <= LO <= HI <= FFFFh, not ~A" name r))
    (dolist (e *q35-ports*)
      (unless (eq (first e) name)
        (dolist (o (rest e))
          (when (and (<= (first r) (second o)) (<= (first o) (second r)))
            (error "define-q35-ports ~A: ports ~X-~X overlap ~A's ~X-~X" name (first r) (second r) (first e)
                   (first o) (second o)))))))
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (q35-keep '*q35-ports* '(,name ,@ranges))))

(defmacro define-q35-mmio (name base size)
  "a fixed MMIO window of SIZE bytes at physical BASE; the glue defines NAME-MMIO-READ (off size) and NAME-MMIO-WRITE
   (off size v)"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (q35-keep '*q35-mmio* '(,name ,base ,size))))

(defmacro define-q35-reset (name)
  "NAME-RESET (no arguments) is called at power-on and at each reset of the machine, after the CPU's (a port or
   MMIO device's state; a PCI function's NAME-RESET is called without this)"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (q35-keep '*q35-resets* '(,name))))

(defmacro define-q35-timer (name)
  "a device with time of its own: the board calls NAME-SYNC (no arguments) after each run slice, with *TICKS* the
   machine's time, and NAME-NEXT -> the CPU ticks to its next event (#xFFFFFFFFFFFFFFFF: none), so a halted CPU
   wakes for it"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (q35-keep '*q35-timers* '(,name))))
