;;;; prims.lisp - a draw's lines and triangles as a list, the provoking vertex at the corner that the host reads.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A flat attribute has the value of one vertex of its primitive, the provoking one: the first or the last by the
;;;; guest's convention, a polygon's always its first ([GLPROV], table 2.12). A host has its own convention, and may
;;;; have no quads, polygons or fans. (defgfxprim topology ...) declares what a topology's run of vertices is made of,
;;;; and the GFX-PRIMS-* functions list it for any host: each line or triangle in the guest's winding, turned so that
;;;; its provoking vertex is the first corner, or the last.

(in-package :core)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defvar *gfx-prims* nil "((topology corners count first last provoke-first provoke-last) ...), forms over I and N"))

(defmacro defgfxprim (topology (corners count) &key first (last first) provoke)
  "a run of N vertices of TOPOLOGY is COUNT lines (CORNERS 2) or triangles (3). Primitive I has the vertices FIRST
   when the guest's first vertex provokes, LAST when its last does; PROVOKE is the one that does, for each"
  `(eval-when (:compile-toplevel :load-toplevel :execute)
     (setq *gfx-prims*
           (append (remove ,(gfx-enum-code 'topology topology) *gfx-prims* :key #'first)
                   (list (list ,(gfx-enum-code 'topology topology) ,corners ',count ',first ',last
                               ',(first provoke) ',(second provoke)))))
     ',topology))

(defgfxprim line-list (2 (floor n 2))
  :first ((* 2 i) (+ (* 2 i) 1)) :provoke ((* 2 i) (+ (* 2 i) 1)))
(defgfxprim line-strip (2 (if (< n 2) 0 (- n 1)))
  :first (i (+ i 1)) :provoke (i (+ i 1)))
(defgfxprim line-loop (2 (if (< n 2) 0 n))              ; the last one closes the loop
  :first (i (if (= (+ i 1) n) 0 (+ i 1))) :provoke (i (if (= (+ i 1) n) 0 (+ i 1))))
(defgfxprim triangle-list (3 (floor n 3))
  :first ((* 3 i) (+ (* 3 i) 1) (+ (* 3 i) 2)) :provoke ((* 3 i) (+ (* 3 i) 2)))
(defgfxprim triangle-strip (3 (if (< n 3) 0 (- n 2)))    ; every other triangle's first two are exchanged
  :first ((+ i (logand i 1)) (- (+ i 1) (logand i 1)) (+ i 2)) :provoke (i (+ i 2)))
(defgfxprim triangle-fan (3 (if (< n 3) 0 (- n 2)))
  :first (0 (+ i 1) (+ i 2)) :provoke ((+ i 1) (+ i 2)))
(defgfxprim polygon (3 (if (< n 3) 0 (- n 2)))
  :first (0 (+ i 1) (+ i 2)) :provoke (0 0))
;; a quad's two triangles must both have its provoking vertex: a b c d is a b c, a c d from a, a b d, b c d from d
(defgfxprim quad-list (3 (* 2 (floor n 4)))
  :first ((* 4 (ash i -1)) (+ (* 4 (ash i -1)) 1 (logand i 1)) (+ (* 4 (ash i -1)) 2 (logand i 1)))
  :last ((+ (* 4 (ash i -1)) (logand i 1)) (+ (* 4 (ash i -1)) 1 (logand i 1)) (+ (* 4 (ash i -1)) 3))
  :provoke ((* 4 (ash i -1)) (+ (* 4 (ash i -1)) 3)))
;; quad q of a strip goes round 2q, 2q + 1, 2q + 3, 2q + 2: both ends of its diagonal provoke in one convention or other
(defgfxprim quad-strip (3 (if (< n 4) 0 (* 2 (floor (- n 2) 2))))
  :first ((* 2 (ash i -1)) (+ (* 2 (ash i -1)) 1 (* 2 (logand i 1))) (+ (* 2 (ash i -1)) 3 (- (logand i 1))))
  :provoke ((* 2 (ash i -1)) (+ (* 2 (ash i -1)) 3)))

(defmacro define-gfx-prims ()
  "the GFX-PRIMS-* functions of *GFX-PRIMS*, for code that is lowered"
  (flet ((cases (f) (mapcar (lambda (r) `(,(first r) ,(funcall f r))) *gfx-prims*)))
    `(progn
       (defun gfx-prims-corners (topology)
         "2 for a topology of lines, 3 of triangles, 0 for one that is not listed"
         (declare (type u8 topology))
         (case topology ,@(cases #'second) (otherwise 0)))
       (defun gfx-prims-count (topology n)
         "how many lines or triangles a run of N vertices of TOPOLOGY is"
         (declare (type u8 topology) (type u32 n))
         (case topology ,@(cases #'third) (otherwise 0)))
       (defun gfx-prims-corner (topology last i k n)
         "the position, in a run of N vertices, of corner K of primitive I; LAST 1 when the last vertex provokes"
         (declare (type u8 topology) (type u1 last) (type u32 i k n) (ignorable n))
         (case topology
           ,@(cases (lambda (r)
                      (flet ((corner (forms)
                               `(case k ,@(loop for f in (butlast forms) for c from 0 collect `(,c ,f))
                                  (otherwise ,(car (last forms))))))
                        (if (equal (fourth r) (fifth r))
                            (corner (fourth r))
                            `(if (= last 1) ,(corner (fifth r)) ,(corner (fourth r)))))))
           (otherwise 0)))
       (defun gfx-prims-provoking (topology last i n)
         "the position of the vertex that provokes primitive I of a run of N vertices"
         (declare (type u8 topology) (type u1 last) (type u32 i n) (ignorable n))
         (case topology
           ,@(cases (lambda (r) `(if (= last 1) ,(seventh r) ,(sixth r))))
           (otherwise 0))))))
(define-gfx-prims)

(defun gfx-prims-source (topology last host-last h n)
  "the position, in a run of N vertices of TOPOLOGY, of element H of its list: LAST 1 when the guest's last vertex
   provokes, HOST-LAST 1 when the host reads the last corner"
  (declare (type u8 topology) (type u1 last host-last) (type u32 h n))
  (let* ((m (gfx-prims-corners topology)) (i (floor h (max 1 m))) (j (- h (* i m)))
         (from (gfx-prims-provoking topology last i n)) (turn 0))
    (declare (type u32 m i j from turn))
    (when (= m 0) (return-from gfx-prims-source h))
    (dotimes (k m) (when (= (gfx-prims-corner topology last i k n) from) (setq turn k)))
    (gfx-prims-corner topology last i (mod (+ turn j (if (= host-last 1) 1 0)) m) n)))
