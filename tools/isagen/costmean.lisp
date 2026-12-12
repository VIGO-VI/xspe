;;;; costmean.lisp - the generic GPU cost model of an API family as src/isa/spirv/cost/generic/<name>.lisp (was tools/costmean/costmean.py)
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Settings: dir (src/isa/spirv/cost), name (the family of *cm-families*: vkdesk, vkmobile or applegpu). It
;;;; reads the SPIR-V cost models of the family's members (dir/<vendor>/<family>/<chip>.lisp, costgen's output)
;;;; and writes the family's generic model (docs/build-models.md, "GPU"; docs/cost.md, "Generic models").
;;;;
;;;; The mean, per class, is the weighted geometric mean of the members' prices (cost and latency each on their
;;;; own). Why geometric: a price is a ratio, the issue cost of the class over that of an fadd on the same card.
;;;; For ratios r_i and weights w_i (sum 1), G(r) = prod r_i^w_i has G(r / s) = G(r) / G(s), so the mean of the
;;;; prices over fadd equals the mean of the cards' own prices over the mean fadd: the result does not depend on
;;;; the class the unit is taken from, which the arithmetic mean does not have (A(1/r) != 1/A(r)). It is also the
;;;; mean that minimises the weighted sum of squared log errors, sum w_i (log m - log r_i)^2, the error a cost
;;;; model's ranking cares about (a factor of 2 too high is as wrong as a factor of 2 too low).
;;;;
;;;; The weights: each microarchitecture family (the <family> directory) weighs 1, shared equally by its chips,
;;;; so two Pascal cards do not count twice. A class only some members price is the mean of those that do (its
;;;; source :gmean-N says how many); a class none prices is left out (unavailable, as in the members). A price of
;;;; 0 (an operation that is free on that card) has no logarithm: the class is 0 when members of half the weight
;;;; or more price it 0, else the mean of the others. The folds and fusions are those every member has, as
;;;; costgen's generic-gpu does.

(in-package :isagen)

(defparameter *cm-families*
  ;; name, doc, members as <vendor>/<family>/<chip>; the order of the classes is the first member's
  '(("vkdesk"
     "a desktop GPU through Vulkan (XSPE_GPU_MODEL vk-1.3-desktop): the weighted geometric mean of the desktop and handheld-PC GPUs measured on the card"
     ("nvidia/pascal/gp108" "nvidia/pascal/gp107" "nvidia/ampere/ga104" "nvidia/ada/ad102"
      "amd/rdna2/navi22" "amd/rdna2/vangogh" "amd/gcn5/raven" "amd/gcn5/renoir"))
    ("vkmobile"
     "a mobile GPU through Vulkan (XSPE_GPU_MODEL vk-1.3-mobile): the weighted geometric mean of the mobile GPUs measured on the device"
     ("arm/valhall/g715"))
    ("applegpu"
     "an Apple GPU (XSPE_GPU_MODEL apple-m1): the weighted geometric mean of the Apple GPUs measured on the device"
     ("apple/apple10/m5"))))

(defun cm-space-p (c) (and c (scan-space-p c)))

(defun cm-quoted-at (text p)
  "the end (past the closing quote) of \"((?:[^\"\\\\]|\\\\.)*)\" at P, or NIL"
  (when (and (< p (length text)) (char= (char text p) #\"))
    (let ((q (1+ p)) (n (length text)))
      (loop
        (cond ((>= q n) (return nil))
              ((char= (char text q) #\") (return (1+ q)))
              ((char= (char text q) #\\)
               (if (and (< (1+ q) n) (char/= (char text (1+ q)) #\Newline)) (incf q 2) (return nil)))
              (t (incf q)))))))

(defun cm-strings (text)
  "each \"...\" of TEXT, its body as written (escapes kept), left to right"
  (let ((out nil) (p 0))
    (loop
      (let ((k (position #\" text :start p)))
        (unless k (return (nreverse out)))
        (let ((e (cm-quoted-at text k)))
          (if e
              (progn (push (subseq text (1+ k) (1- e)) out) (setq p e))
              (setq p (1+ k))))))))

(defun cm-ws-newline-end (text p)
  "the end of the run of whitespace at P when it holds a newline, else NIL"
  (let ((e p) (nl nil))
    (loop while (and (< e (length text)) (scan-space-p (char text e)))
          do (when (char= (char text e) #\Newline) (setq nl t))
             (incf e))
    (and nl e)))

(defun cm-section (text key close then)
  "the text between KEY and the first CLOSE after it that a run of whitespace with a newline follows, then
   THEN (\"\" for nothing): the regex KEY(.*?)CLOSE\\s*\\n\\s*THEN, or NIL"
  (let ((k (search key text)))
    (when k
      (let ((start (+ k (length key))) (p (+ k (length key))))
        (loop
          (let ((c (search close text :start2 p)))
            (unless c (return nil))
            (let ((e (cm-ws-newline-end text (+ c (length close)))))
              (when (and e (<= (+ e (length then)) (length text)) (string= then text :start2 e :end2 (+ e (length then))))
                (return (subseq text start c))))
            (setq p (1+ c))))))))

(defun cm-number (s)
  "a price as written (an integer or a decimal), a double"
  (unless (and (plusp (length s)) (every (lambda (c) (or (digit-char-p c) (find c "-."))) s))
    (die "a price that is not a number: ~A" s))
  (let ((v (read-from-string (format nil "~Ad0" s))))
    (float v 1d0)))

(defun cm-key-char-p (c)
  "[a-z0-9-]"
  (or (and (char<= #\a c) (char<= c #\z)) (and (char<= #\0 c) (char<= c #\9)) (char= c #\-)))

(defun cm-row (line)
  "^\\s*\\(\\(?(:[a-z0-9-]+) \\(:x (\\S+) (\\S+) nil nil (:[a-z0-9-]+)\\)\\)+\\s*(;.*)?$: (class lat cost), or NIL"
  (let* ((n (length line)) (p 0))
    (flet ((lit (s) (let ((e (+ p (length s))))
                      (when (and (<= e n) (string= s line :start2 p :end2 e)) (setq p e) t)))
           (key () (let ((s p))
                     (when (and (< p n) (char= (char line p) #\:))
                       (incf p)
                       (loop while (and (< p n) (cm-key-char-p (char line p))) do (incf p))
                       (and (> p (1+ s)) (subseq line s p)))))
           (tok () (let ((s p))
                     (loop while (and (< p n) (not (scan-space-p (char line p)))) do (incf p))
                     (and (> p s) (subseq line s p)))))
      (loop while (and (< p n) (scan-space-p (char line p))) do (incf p))
      (when (lit "(")
        (lit "(")
        (let ((cls (key)))
          (when (and cls (lit " (:x "))
            (let ((lat (tok)))
              (when (and lat (lit " "))
                (let ((cost (tok)))
                  (when (and cost (lit " nil nil ") (key) (lit "))"))
                    (loop while (lit ")"))
                    (loop while (and (< p n) (scan-space-p (char line p))) do (incf p))
                    (when (or (= p n) (char= (char line p) #\;))
                      (list cls lat cost))))))))))))

(defun cm-model (path)
  "(doc rows order folds fuse): rows a hash table class -> (lat . cost), each NIL or a double"
  (let* ((text (file-string path))
         (doc (let ((k (search ":doc " text)))
                (loop while k
                      do (let ((e (cm-quoted-at text (+ k 5))))
                           (when e (return (subseq text (+ k 6) (1- e)))))
                         (setq k (search ":doc " text :start2 (1+ k))))))
         (folds (cm-section text ":folds (" ")" ""))
         (fuse (cm-section text ":fuse (" "))" ":rows"))
         (rows (make-hash-table :test #'equal))
         (order nil)
         (r (search ":rows" text)))
    (unless r (die "~A: no :rows" path))
    (dolist (line (split (subseq text (+ r 5)) (string #\Newline)))
      (let ((m (cm-row line)))
        (when m
          (destructuring-bind (cls lat cost) m
            (setf (gethash cls rows) (cons (if (string= lat "nil") nil (cm-number lat))
                                           (if (string= cost "nil") nil (cm-number cost))))
            (push cls order)))))
    (list (or doc "") rows (nreverse order) (and folds (cm-strings folds)) (and fuse (cm-strings fuse)))))

(defun cm-gmean (pairs)
  "PAIRS (weight . value): the weighted geometric mean, with the zero rule of the header"
  (let ((tot 0d0) (zero 0d0))
    (dolist (p pairs) (setq tot (+ tot (car p))))
    (dolist (p pairs) (when (= (cdr p) 0) (setq zero (+ zero (car p)))))
    (if (>= (* zero 2) tot)
        0d0
        (let ((wn 0d0) (s 0d0))
          (dolist (p pairs) (unless (= (cdr p) 0) (setq wn (+ wn (car p)))))
          (dolist (p pairs) (unless (= (cdr p) 0) (setq s (+ s (* (car p) (log (cdr p)))))))
          (exp (/ s wn))))))

(defun cm-num (x)
  "as costgen writes a number: at most 4 decimals, no trailing zeros"
  (let* ((s (format nil "~,4F" x))
         (s (string-right-trim "." (string-right-trim "0" s))))
    (if (or (string= s "-0") (string= s "")) "0" s)))

(defun cm-lisp-str (s)
  (with-output-to-string (o)
    (write-char #\" o)
    (loop for c across s
          do (when (or (char= c #\\) (char= c #\")) (write-char #\\ o))
             (write-char c o))
    (write-char #\" o)))

(defun cm-last-slash (m)
  (let ((at nil)) (dotimes (i (length m) at) (when (char= (char m i) #\/) (setq at i)))))
(defun cm-family-of (m) (subseq m 0 (cm-last-slash m)))
(defun cm-chip-of (m) (subseq m (1+ (cm-last-slash m))))

(defun costmean ()
  (let* ((dir (need-setting "dir"))
         (name (need-setting "name"))
         (fam (or (assoc name *cm-families* :test #'string=) (die "no family ~A" name)))
         (doc (second fam))
         (members (third fam))
         (models (mapcar (lambda (m) (cm-model (format nil "~A/~A.lisp" dir m))) members))
         (weights (mapcar (lambda (m)
                            (/ 1d0 (count (cm-family-of m) members :key #'cm-family-of :test #'string=)))
                          members))
         (order nil))
    (dolist (md models)
      (dolist (c (third md))
        (unless (member c order :test #'string=) (setq order (append order (list c))))))
    (flet ((common (k)
             (remove-if-not (lambda (f) (every (lambda (md) (member f (nth k md) :test #'string=)) models))
                            (nth k (first models)))))
      (let ((folds (common 3)) (fuse (common 4)) (rows nil))
        (emit ";;;; ~A.lisp - SPIR-V cost model ~A, a generic GPU of its API family (generated, do not edit).~%" name name)
        (emit-line ";;;; SPDX-License-Identifier: GPL-3.0-or-later")
        (emit-line ";;;;")
        (emit-line ";;;; GENERATED by tools/isagen (costmean.lisp) from the committed models (weight each):")
        (loop for m in members for w in weights for md in models
              do (let ((d (first md)))
                   (emit ";;;;   ~22A ~A  ~A~%" m (cm-num w) (subseq d 0 (min 72 (length d))))))
        (emit-line ";;;; Per class the weighted geometric mean of the members' cost and latency, each family")
        (emit-line ";;;; (directory) of weight 1 shared by its chips; the source :gmean-N says how many members")
        (emit-line ";;;; priced the class. Why this mean: tools/isagen/costmean.lisp, docs/cost.md (\"Generic models\").")
        (emit ";;;; Regenerate with the target cost_mean_~A-regen (tools/isagen/sources.cmake);~%" name)
        (emit ";;;; the test cost_mean_~A_regen checks the committed file against a fresh run.~%" name)
        (emit-line ";;;;")
        (emit-line ";;;; The unit is ucas's: issue cost per warp instruction relative to an fadd. A row:")
        (emit-line ";;;; (class (:x latency cost nil nil source)).")
        (emit-line)
        (emit-line "(in-package :isa.spirv)")
        (emit-line)
        (emit "(defcostmodel ~A :isa :spirv :role :gpu :unit :fadd~%" name)
        (emit "  :doc ~A~%" (cm-lisp-str doc))
        (emit "  :props (:gmean (~{~A~^ ~})~%" (mapcar (lambda (m) (cm-lisp-str (cm-chip-of m))) members))
        (emit "          :folds (~{~A~^ ~})~%" (mapcar #'cm-lisp-str folds))
        (emit "          :fuse (~{~A~^~%                 ~}))~%" (mapcar #'cm-lisp-str fuse))
        (emit-line "  :rows")
        (dolist (c order)
          (let ((have (loop for md in models for w in weights
                            for r = (gethash c (second md))
                            when (and r (cdr r)) collect (cons w r))))
            (when have
              (let* ((cost (cm-gmean (mapcar (lambda (h) (cons (car h) (cddr h))) have)))
                     (lats (remove-if-not #'cadr have))
                     (lat (if lats (cm-num (cm-gmean (mapcar (lambda (h) (cons (car h) (cadr h))) lats))) "nil")))
                (push (format nil "(~A (:x ~A ~A nil nil :gmean-~D))" c lat (cm-num cost) (length have)) rows)))))
        (setq rows (nreverse rows))
        (emit "  (~A~%" (first rows))
        (dolist (r (rest rows)) (emit "   ~A~%" r))
        (emit-line "  ))")))))

(costmean)
