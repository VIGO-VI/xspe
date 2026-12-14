;; the shared texture-refusal accounting (src/isel/rsxpair.lisp): a format is
;; recorded once and not again, eight distinct formats fit, and a reset clears
;; both the count and the list.  No message is printed here: the sentence is
;; the pair's, and a test of it must name that pair.

(in-package :rsxpair)

(defun show (what x)
  (format t "~A ~D~%" what x))

(let ((r (make-texrefusal)) (a #x10086) (b #x10087))
  (show "new" (texrefusal-record r a))
  (show "same" (texrefusal-record r a))
  (show "said" (texrefusal-said r))
  (show "other" (texrefusal-record r b))
  (show "said-two" (texrefusal-said r))
  (show "count" (texrefusal-count r))
  (texrefusal-reset r)
  (show "said-reset" (texrefusal-said r))
  (show "count-reset" (texrefusal-count r)))

;; eight distinct formats fit; the ninth is not said, and is still not recorded
(let ((r (make-texrefusal)))
  (dotimes (i 10)
    (texrefusal-record r (+ #x20000 i)))
  (show "said-full" (texrefusal-said r))
  (show "ninth" (texrefusal-record r #x20008)))
