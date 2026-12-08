;; SUBLEQ's step on sample states, for every model of the build (src/isa/subleq): each step's
;; pc, cells, output and exception against the values the definition gives ([ESO-SUBLEQ],
;; [MK2011] section 2, [ESO-SUBLEQPY] for eso32, [OISC-WP] for sn32), worked out by hand here.
(in-package :isa.subleq)

(defvar *fails* 0)
(defvar *out* nil "the bytes the reference output got, last first")

;; the test's own output: the bytes are kept, so that the test sees them
(defun subleq-output (cpu v)
  (declare (ignore cpu))
  (push v *out*)
  nil)

(defun want (m what got expected)
  (format t "~(~6A~) ~40A ~D~:[  WRONG, want ~D~;~]~%" m what got (= got expected) expected)
  (unless (= got expected) (incf *fails*)))

(defun cellw (m a) (let ((w (subleq-model-value m :word))) (sext w (subleq-word-at w a))))
(defun subleq-word-at (w a) (ecase w (8 (subleq-word 8 a)) (16 (subleq-word 16 a)) (32 (subleq-word 32 a))
                                (64 (subleq-word 64 a))))
(defun set-cellw (m a v)
  (let ((w (subleq-model-value m :word)))
    (ecase w (8 (subleq-set-word 8 a (wrap 8 v))) (16 (subleq-set-word 16 a (wrap 16 v)))
           (32 (subleq-set-word 32 a (wrap 32 v))) (64 (subleq-set-word 64 a (wrap 64 v))))))

(defun at (m pc a b c &rest cells)
  "a fresh state at PC with the instruction A B C there and CELLS ((addr value) ...)"
  (set-cellw m pc a) (set-cellw m (+ pc 1) b) (set-cellw m (+ pc 2) c)
  (loop for (addr v) on cells by #'cddr do (set-cellw m addr v))
  (setq *out* nil)
  (let ((cpu (make-subleq)))
    (setf (subleq-pc cpu) pc)
    cpu))

(defun step1 (m cpu) (funcall (subleq-sym m 'step) cpu) cpu)

(dolist (m (subleq-models))
  (let* ((w (subleq-model-value m :word)) (io (subleq-model-value m :io))
         (lt (eq (subleq-model-value m :branch) :lt)) (top (subleq-model-value m :mem-words))
         (ones (- (ash 1 w) 1)))
    (format t "~(~A~): ~D-bit cells, ~D of them, I/O ~(~A~), branch ~(~A~)~%" m w top io
            (subleq-model-value m :branch))
    ;; 7 - 7 = 0: SUBLEQ branches, SUBNEG does not
    (let ((cpu (step1 m (at m 0 10 11 6 10 7 11 7))))
      (want m "7 - 7: Mem[B]" (cellw m 11) 0)
      (want m "7 - 7: the pc" (subleq-pc cpu) (if lt 3 6)))
    ;; 10 - 3 = 7: no branch
    (let ((cpu (step1 m (at m 0 10 11 6 10 3 11 10))))
      (want m "10 - 3: Mem[B]" (cellw m 11) 7)
      (want m "10 - 3: the pc" (subleq-pc cpu) 3))
    ;; 3 - 10 = -7: both branch
    (let ((cpu (step1 m (at m 0 10 11 6 10 10 11 3))))
      (want m "3 - 10: Mem[B]" (cellw m 11) -7)
      (want m "3 - 10: the pc" (subleq-pc cpu) 6))
    ;; the least word minus 1 wraps to the greatest: positive, no branch
    (let ((cpu (step1 m (at m 0 10 11 6 10 1 11 (- (ash 1 (- w 1)))))))
      (want m "least - 1: Mem[B] wraps" (cellw m 11) (- (ash 1 (- w 1)) 1))
      (want m "least - 1: the pc" (subleq-pc cpu) 3))
    ;; C is read before Mem[B] is written: B is the instruction's own C
    (let ((cpu (step1 m (at m 0 10 2 6 10 10))))
      (want m "B = its own C: Mem[2]" (cellw m 2) -4)
      (want m "B = its own C: the old C taken" (subleq-pc cpu) 6))
    ;; output at B = -1: 'H'; :mk goes on, :eso branches to C
    (let ((cpu (step1 m (at m 0 10 -1 9 10 72))))
      (want m "output: the byte" (or (first *out*) -1) 72)
      (want m "output: the pc" (subleq-pc cpu) (if (eq io :eso) 9 3))
      (want m "output: no exception" (subleq-exc cpu) +exc-none+))
    ;; input at A = -1: the reference's input has ended, -1; eso32 has no input: an address error
    (let ((cpu (step1 m (at m 0 -1 11 9 11 5))))
      (if (eq io :mk)
          (progn (want m "input at its end: Mem[B]" (cellw m 11) -1)
                 (want m "input: the pc" (subleq-pc cpu) 3))
          (progn (want m "A = -1 without input: address error" (subleq-exc cpu) +exc-address+)
                 (want m "A = -1 without input: Mem[B] kept" (cellw m 11) 5)
                 (want m "A = -1 without input: the address" (subleq-bad cpu) ones))))
    ;; an operand past the memory: an address error, nothing written, the pc kept
    (unless (= top (ash 1 (- w 1)))
      (let ((cpu (step1 m (at m 0 top 11 6 11 5))))
        (want m "A past the memory: address error" (subleq-exc cpu) +exc-address+)
        (want m "A past the memory: the address" (subleq-bad cpu) top)
        (want m "A past the memory: Mem[B] kept" (cellw m 11) 5)
        (want m "A past the memory: the pc kept" (subleq-pc cpu) 0)))
    ;; a negative C: the branch (0 - 3, which both rules take), then the next step halts with the pc kept
    (let ((cpu (step1 m (at m 0 10 12 -1 10 3 12 0))))
      (want m "0 - 3 to (-1): Mem[B]" (cellw m 12) -3)
      (want m "0 - 3 to (-1): the pc" (subleq-pc cpu) ones)
      (step1 m cpu)
      (want m "the step after: halted" (subleq-exc cpu) +exc-halt+)
      (want m "the step after: the pc kept" (subleq-pc cpu) ones))
    ;; a fetch whose three cells do not all fit
    (let ((cpu (make-subleq)))
      (setf (subleq-pc cpu) (- top 2))
      (step1 m cpu)
      (want m "fetch at mem-words - 2: address error" (subleq-exc cpu) +exc-address+)
      (want m "fetch at mem-words - 2: the address" (subleq-bad cpu) (- top 2)))))


;; the state has no register file, and says so (an empty DEFREGS): isel's readers ask
;; for the files (core::find-regs), which is no error on a declaration of none
(dolist (m (subleq-models))
  (want m "register files declared" (length (core::find-regs (subleq-model-isa m))) 0))

(format t "~D wrong~%" *fails*)
