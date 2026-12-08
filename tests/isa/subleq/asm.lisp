;; SUBLEQ's encodings and assemblers (src/isa/subleq/asm.lisp): the decoder's word of each
;; model against its definition (A in the low word, B above), random round trips, the fetch
;; reading the same word from memory; the assemblers against cells that their sources give
;; ([MZSQ]'s "?; ? ? ?; ?", [ESO-SUBLEQ]'s "Hello, world!" as text and as numbers); the
;; disassembler read back by the text assembler.
(in-package :isa.subleq)

(defvar *fails* 0)

(defun want (what got expected)
  (format t "~60A ~:[WRONG~%  got  ~S~%  want ~S~;ok~]~%" what (equal got expected) got expected)
  (unless (equal got expected) (incf *fails*)))

;; a deterministic generator: a 64-bit linear congruential one
(defvar *seed* 12345)
(defun rnd (bits)
  (setq *seed* (ldb (byte 64 0) (+ (* *seed* 6364136223846793005) 1442695040888963407)))
  (ldb (byte bits 0) (ash *seed* -11)))

;;; ---- the decoder's word, for every model --------------------------------------------------
(dolist (m (subleq-models))
  (let* ((isa (subleq-model-isa m)) (w (subleq-model-value m :word)) (mask (- (ash 1 w) 1)))
    (want (format nil "~(~A~): the word of A=1 B=2 is 1 + 2 * 2^~D" m w) (subleq-encode isa 1 2) (+ 1 (ash 2 w)))
    (want (format nil "~(~A~): -1 as A, wrapped to the word" m) (subleq-encode isa -1 0) mask)
    (want (format nil "~(~A~): every word decodes as the instruction" m)
          (funcall (subleq-sym m 'decode) (+ (ash 1 (* 2 w)) -1)) 0)
    (let ((ok 0))
      (dotimes (i 200)
        (let* ((a (rnd w)) (b (rnd w)) (word (subleq-encode isa a b)))
          (when (and (equal (subleq-fields isa word) (list a b))
                     (= (funcall (subleq-sym m 'decode) word) 0))
            (incf ok))))
      (want (format nil "~(~A~): 200 random A B round trips" m) ok 200))
    ;; the fetch reads A and B from cells 100 and 101 as the encoder puts them
    (let ((a (rnd w)) (b (rnd w)))
      (ecase w
        (8 (subleq-set-word 8 100 a) (subleq-set-word 8 101 b))
        (16 (subleq-set-word 16 100 a) (subleq-set-word 16 101 b))
        (32 (subleq-set-word 32 100 a) (subleq-set-word 32 101 b))
        (64 (subleq-set-word 64 100 a) (subleq-set-word 64 101 b)))
      (want (format nil "~(~A~): the fetch at 100 is the encoder's word" m)
            (funcall (subleq-sym m 'fetch) 100) (subleq-encode isa a b)))))

;;; ---- the assemblers ------------------------------------------------------------------------
;; [MZSQ]: "The code \"?; ? ? ?; ?\" is translated into 1 1 3 4 5 6 7 7 9"
(want "text: ?; ? ? ?; ?" (subleq-assemble-text "?; ? ? ?; ?") '(1 1 3 4 5 6 7 7 9))
;; [MK2011] section 2: "A:2 B:1 0" labels; "Z Z ?+3" jumps over the next instruction
(want "text: labels, ?+3"
      (subleq-assemble-text (format nil "A B C~%A:2 B:1 0~%C:B B 0"))
      '(3 4 6 2 1 0 4 4 0))
(want "text: data, a negative C, a string"
      (subleq-assemble-text (format nil "Z Z (-1)~%. Z:0 U:-1 H:\"Hi\\n\" E:E"))
      '(3 3 -1 0 -1 72 105 10 8))
(want "text: the expression goes on across spaces"
      (subleq-assemble-text "Z Z -1 Z:0") '(2 1 0))
(want "forms: reduced instructions, labels, data, ?"
      (subleq-assemble '((subleq z) (subleq a b) (subleq a b (- 1)) a (data 7) b (def z 0) (data ?)))
      '(10 10 3 9 10 6 9 10 -1 7 0 12))

;; [ESO-SUBLEQ] "Printing characters in a loop", its assembly and the numbers the page gives for it
(defparameter *eso-hello-text* "# Output the character pointed to by p.
a a ?+1
p Z ?+1
Z a ?+1
Z Z ?+1
a:0 -1 ?+1

# Increment p.
m1 p ?+1

# Check if p < E.
a a ?+1
E Z ?+1
Z a ?+1
Z Z ?+1
p a -1

Z Z 0

p:H Z:0 m1:-1

# Our text \"Hello, world!\\n\" in ASCII codes
H:72 101 108
108 111 44
32 87 111
114 108 100
33 10 E:E
")

(defparameter *eso-hello-numbers* "12 12 3
36 37 6
37 12 9
37 37 12
0 -1 15
38 36 18
12 12 21
53 37 24
37 12 27
37 37 30
36 12 -1
37 37 0
39 0 -1
72 101 108
108 111 44
32 87 111
114 108 100
33 10 53
")

;; the page's text is written for its own assembler [ESO-SUBLEQPY], not for sqasm: its
;; operands are the words of a line (sqasm reads "a:0 -1 ?+1" as two operands, "a:0-1" and
;; "?+1", the expression going on across the space), and its "?+1" is the next instruction
;; ("if v == '?+1': v = addr + 3"), which sqasm writes "?" as a C. So each line is read one word
;; an operand here, a negative operand put in parentheses and "?+1" written "?"
(defun eso-to-sqasm (text)
  (with-output-to-string (o)
    (dolist (line (sq-split-lines text))
      (let ((words nil) (start nil))
        (dotimes (i (+ (length line) 1))
          (let ((c (if (< i (length line)) (char line i) #\Space)))
            (cond ((and (char= c #\Space) start) (push (subseq line start i) words) (setq start nil))
                  ((and (not (char= c #\Space)) (null start)) (setq start i)))))
        (setq words (nreverse words))
        (if (or (null words) (char= (char (first words) 0) #\#))
            (format o "~A~%" line)
            (format o "~{~A~^ ~}~%"
                    (mapcar (lambda (w)
                              (let ((colon (position #\: w)))
                                (if (string= w "?+1") "?" (if (char= (char w (if colon (+ colon 1) 0)) #\-)
                                    (if colon
                                        (format nil "~A(~A)" (subseq w 0 (+ colon 1)) (subseq w (+ colon 1)))
                                        (format nil "(~A)" w))
                                    w))))
                            words)))))))

(want "text: [ESO-SUBLEQ]'s Hello, world! assembles to its numbers"
      (subleq-assemble-text (eso-to-sqasm *eso-hello-text*))
      (subleq-read-numbers *eso-hello-numbers*))

;;; ---- the disassembler, read back -----------------------------------------------------------
(let* ((cells (subleq-read-numbers *eso-hello-numbers*))
       (lines (subleq-disassemble cells :end 39)))
  (format t "~{  ~A~%~}" lines)
  (want "the disassembly of its 13 instructions reads back as their 39 cells"
        (subleq-assemble-text (format nil "~{~A~%~}" (mapcar (lambda (l) (subseq l (+ (position #\: l) 2))) lines)))
        (subseq cells 0 39)))

(format t "~D wrong~%" *fails*)
