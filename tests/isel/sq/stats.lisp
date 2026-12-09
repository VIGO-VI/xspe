;; the lowering of tests/isel/sq/hello.c (xcc --lisp) to SUBLEQ, counted: for each bitcode
;; instruction its words and the cells of their code (the static cost: SUBLEQ has no timing),
;; and the words refused (none: the program uses no float, atomic or hcall)
(in-package :isel)
(let ((cells (cbc-sq-program isa.cbc::*cc-image* isa.cbc::+cc-base+ isa.cbc::+cc-run+ :arg 10)))
  (format t "~D cells, ~D of them the bitcode's memory and the code table~%" (length cells)
          (+ +cs-mem+ (- (+ isa.cbc::+cc-base+ (* 8 (length isa.cbc::*cc-image*))) +cs-stop+))))
(dolist (r (reverse *cs-refused*)) (format t "refused at ~X: ~A~%" (first r) (second r)))
(dolist (s (sort (copy-list *cs-stats*) #'string< :key (lambda (e) (string (first e)))))
  (format t "~(~8A~) ~4D words ~7D cells, ~5D a word~%" (first s) (second s) (third s) (round (third s) (second s))))
