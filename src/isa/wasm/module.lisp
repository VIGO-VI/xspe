;;;; module.lisp - the module binary format read into the instance [WASM3] 5.5.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; WASM-LOAD reads a module's byte vector into the instance's spaces
;;;; (state.lisp): the type, function, memory, global and export sections, and
;;;; the code and data the functions and the memory use. It follows
;;;; binary.lisp's convention: the bytes are a Lisp vector, and the instruction
;;;; stream inside a function body is binary.lisp's (WASM-READ).
;;;;
;;;; What it refuses, by name: an import section (no linker yet), a tag
;;;; section, and a section out of order or past the end.

(in-package :isa.wasm)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun wasm-u32 (cpu bytes p)
    "the unsigned LEB128 at P in BYTES: value and next position"
    (let ((v 0) (shift 0) (more t))
      (loop while more
            do (let ((b (progn (if (>= p (length bytes)) (progn (with-isa (wasm) (raise :bound)) 0) (aref bytes p)))))
                 (when (>= shift 32) (with-isa (wasm) (raise :bound)))
                 (setq v (logior v (ash (logand b #x7F) shift)))
                 (setq shift (+ shift 7))
                 (setq p (+ p 1))
                 (setq more (/= 0 (logand b #x80)))))
      (when (>= v #x100000000) (with-isa (wasm) (raise :bound)))
      (values (wrap 32 v) p)))

  (defun wasm-s32 (cpu bytes p &optional (bits 32))
    "the signed LEB128 at P in BYTES: value and next position"
    (let ((v 0) (shift 0) (more t) (b 0))
      (loop while more
            do (setq b (progn (if (>= p (length bytes)) (progn (with-isa (wasm) (raise :bound)) 0) (aref bytes p))))
               (when (>= shift 35) (with-isa (wasm) (raise :bound)))
               (setq v (logior v (ash (logand b #x7F) shift)))
               (setq shift (+ shift 7))
               (setq p (+ p 1))
               (setq more (/= 0 (logand b #x80))))
      (when (and (/= shift 0) (/= 0 (logand b #x40))) (setq v (- v (ash 1 shift))))
      (unless (typep v (list 'signed-byte bits)) (with-isa (wasm) (raise :bound)))
      (values v p)))

  (defun wasm-module-type (cpu vt)
    "append value type VT to the type vector"
    (let ((k (wasm-rpos cpu)))
      (when (< k 4096) (setf (aref (wasm-tv cpu) k) vt))
      (setf (wasm-rpos cpu) (+ k 1))))

  (defun wasm-utf8 (bytes p n)
    "check the N bytes at P of BYTES are UTF-8: 0, or 1 when they are not"
    (let ((i 0) (r 0))
      (loop while (and (< i n) (= r 0))
            do (let ((b (aref bytes (+ p i))) (need 0) (lo #x80) (hi #xBF))
                 (cond ((< b #x80) (setq need 0))
                       ((= (logand b #xE0) #xC0) (setq need 1)
                        (when (< b #xC2) (setq r 1)))          ; overlong
                       ((= (logand b #xF0) #xE0) (setq need 2)
                        (when (= b #xE0) (setq lo #xA0))       ; overlong
                        (when (= b #xED) (setq hi #x9F)))      ; surrogates
                       ((= (logand b #xF8) #xF0) (setq need 3)
                        (when (> b #xF4) (setq r 1))           ; above U+10FFFF
                        (when (= b #xF0) (setq lo #x90))       ; overlong
                        (when (= b #xF4) (setq hi #x8F)))      ; above U+10FFFF
                       (t (setq r 1)))
                 (if (>= (+ i need) n)
                     (setq r 1)                               ; truncated
                     (progn
                       (dotimes (k need)
                         (let ((c (aref bytes (+ p i 1 k))))
                           (when (or (< c (if (= k 0) lo #x80)) (> c (if (= k 0) hi #xBF)))
                             (setq r 1))))
                       (setq i (+ i need 1))))))
      r))

  (defun wasm-same-bytes (bytes p q n)
    "the N bytes at P and Q of BYTES are the same: 1 or 0"
    (let ((r 1) (i 0))
      (loop while (and (= r 1) (< i n))
            do (if (= (aref bytes (+ p i)) (aref bytes (+ q i)))
                   (setq i (+ i 1))
                   (setq r 0)))
      r))

  (defun wasm-name-eq (bytes p n name)
    "do the N bytes at P of BYTES equal the byte list NAME?"
    (let ((r 1) (k 0))
      (loop while (and (= r 1) (< k n))
            do (if (and (< k (length name)) (< (+ p k) (length bytes)) (= (aref bytes (+ p k)) (nth k name))) (setq k (+ k 1)) (setq r 0)))
      (and (= r 1) (= (length name) n))))

  (defun wasm-load (cpu bytes &optional reg)
    "read the module BYTES into CPU; 0 or a trap code"
    (declare (type wasm cpu))
    (with-isa (wasm)
      (let ((p 0) (end (length bytes)) (dc -1) (dn 0) (lastorder 0))
        (labels ((u32 () (multiple-value-bind (v q) (wasm-u32 cpu bytes p) (setq p q) v))
                 (s32 () (multiple-value-bind (v q) (wasm-s32 cpu bytes p) (setq p q) v))
                 (s33 () (multiple-value-bind (v q) (wasm-s32 cpu bytes p 33) (setq p q) v))
                 (u8 () (when (>= p end) (with-isa (wasm) (raise :bound))) (prog1 (progn (if (>= p (length bytes)) (progn (with-isa (wasm) (raise :bound)) 0) (aref bytes p))) (setq p (+ p 1))))
                 (skip (n) (setq p (+ p n)))
                 (valtype () (let ((b (u8)))
                               (if (member b '(#x63 #x64)) (let ((x (s33))) (when (and (>= x 0) (>= x (wasm-tcount cpu))) (raise :instance)) (+ #x100 b)) b)))
                 (limits () (let ((flags (u8)) (min (u32)))
                   (when (> flags 3) (raise :bound))
                   (when (and (= (logand flags 2) 2) (= (logand flags 1) 0)) (raise :bound))
                              (if (= (logand flags 1) 1) (let ((max (u32))) (list min max))
                                  (list min #xFFFF)))))
          (if (or (< end 8) (/= (aref bytes 0) #x00) (/= (aref bytes 1) #x61)
                  (/= (aref bytes 2) #x73) (/= (aref bytes 3) #x6D)
                  (/= (aref bytes 4) #x01) (/= (aref bytes 5) #x00)
                  (/= (aref bytes 6) #x00) (/= (aref bytes 7) #x00))
              (progn (raise :illegal) 16)
              (progn
                (setq p 8)
                (setf (wasm-tcount cpu) 0 (wasm-fcount cpu) 0 (wasm-gcount cpu) 0
                      (wasm-ecount cpu) 0 (wasm-elem-size cpu) 0 (wasm-rpos cpu) 0 (wasm-mcount cpu) 0 (wasm-fimp cpu) 0)
                (loop while (< p end)
                      do (let ((id (u8)) (size (u32))) 
                                                      (let ((stop (+ p size)))
                             (when (> stop end) (raise :bound))
                             (when (/= id 0)
                               ;; sections come once each, in order (the data count before code)
                               (let ((ord (if (= id 12) 10 (if (= id 10) 11 (if (= id 11) 12 id)))))
                                 (when (<= ord lastorder) (raise :bound))
                                 (setq lastorder ord)))
                             (case id
                               (0                  ; custom: its name is UTF-8, the payload is skipped
                                (let ((nl (u32)))
                                  (if (> (+ p nl) stop)
                                      (raise :bound)
                                      (when (/= 0 (wasm-utf8 bytes p nl)) (raise :illegal)))
                                  (setq p stop)))
                               (1                  ; type
                                (let ((n (u32)))
                                  (dotimes (i n)
                                    (when (/= (u8) #x60) (raise :illegal))
                                    (let ((np (u32)) (ti (wasm-tcount cpu)))
                                      (setf (aref (wasm-tbase cpu) (wrap 8 ti)) (wasm-rpos cpu))
                                      (dotimes (k np) (wasm-module-type cpu (valtype)))
                                      (let ((nr (u32)))
                                        (setf (aref (wasm-tparam cpu) (wrap 8 ti)) np
                                              (aref (wasm-tresult cpu) (wrap 8 ti)) nr)
                                        (dotimes (k nr) (wasm-module-type cpu (valtype))))
                                      (setf (wasm-tcount cpu) (+ ti 1))))))
                               (2                  ; import
                                (let ((n (u32)))
                                  ;; each import takes a byte at least
                                  (when (> n (- stop p)) (setq n (- stop p)) (raise :bound))
                                  (dotimes (i n)
                                    (let* ((ml (u32)) (ms p)) (skip ml)
                                      (let* ((nl (u32)) (fs p)) (skip nl)
                                        (let ((k (u8)))
                                          (case k
                                            (0 (let ((ty (u32)))
                                                 (when (or (>= ty (wasm-tcount cpu))
                                                           (>= (wasm-fcount cpu) 1024))
                                                   (raise :instance))
                                                 (setf (aref (wasm-ftype cpu) (wrap 10 (wasm-fcount cpu))) ty)
                                                 (setf (wasm-fcount cpu) (+ (wasm-fcount cpu) 1))
                                                 ;; resolve the import against the registry: an instance and a function in it
                                                 (let ((hit nil))
                                                   (dolist (x reg)
                                                     (when (and (null hit) (= (third x) 0)
                                                                (wasm-name-eq bytes ms ml (first x))
                                                                (wasm-name-eq bytes fs nl (second x)))
                                                       (setq hit x)))
                                                   (setf (aref (wasm-impinst cpu) (wrap 8 (- (wasm-fcount cpu) 1)))
                                                         (if hit (eighth hit) #xFFFFFFFF)
                                                         (aref (wasm-impfn cpu) (wrap 8 (- (wasm-fcount cpu) 1)))
                                                         (if hit (seventh hit) 0)))
                                                 (setf (wasm-fimp cpu) (+ (wasm-fimp cpu) 1))))
                                            (2 (let ((li (limits)) (hit nil))
                                                 ;; a memory import shares the exporting instance's window
                                                 (dolist (x reg)
                                                   (when (and (null hit) (= (third x) 2)
                                                              (wasm-name-eq bytes ms ml (first x))
                                                              (wasm-name-eq bytes fs nl (second x)))
                                                     (setq hit x)))
                                                 (if (and hit (<= (first li) (fifth hit)))
                                                     (setf (wasm-mem-base cpu) (fourth hit) (wasm-pages cpu) (fifth hit)
                                                           (wasm-limit cpu) (sixth hit) (wasm-mcount cpu) 1)
                                                     (raise :instance))))
                                            ((1 3) (raise :instance)) ; a table or global import
                                            (t (raise :illegal)))))))))
                               (3                  ; function
                                (let ((n (u32)))
                                  (dotimes (i n)
                                    (let ((ty (u32)))
                                      (when (>= ty (wasm-tcount cpu)) (raise :instance))
                                      (setf (aref (wasm-ftype cpu) (wrap 10 (+ (wasm-fcount cpu) i))) ty)))
                                  (setf (wasm-fcount cpu) (+ (wasm-fcount cpu) n))))
                                (5                  ; memory
                                 (let ((n (u32)))
                                   (when (> n 1) (raise :instance))
                                   (setf (wasm-mcount cpu) n)
                                   (dotimes (i n)
                                     (let ((li (limits)))
                                       (if (or (> (first li) 65536) (> (second li) 65536) (> (first li) (second li)))
                                           (raise :instance)
                                           (progn
                                             (setf (wasm-pages cpu) (first li)
                                                   (wasm-limit cpu) (second li))
                                             ;; a new instance's memory starts zero: clear what an
                                             ;; earlier one left, up to the 8-page embedding limit
                                             (dotimes (k (if (> (wasm-pages cpu) 8) #x80000 (ash (wasm-pages cpu) 16)))
                                               (set-mem 8 (wrap 32 (+ (wasm-mem-base cpu) k)) 0))))))))
                               (6                  ; global
                                (let ((n (u32)))
                                  (dotimes (i n)
                                    (let ((vt (valtype)) (gi (wasm-gcount cpu)))
                                      (setq mut (u8)) (when (> mut 1) (raise :bound)) (setf (aref (wasm-gmut cpu) (wrap 8 gi)) mut)
                                      (setf (aref (wasm-gtype cpu) (wrap 8 gi)) vt)
                                      ;; a constant initializer: one value
                                      (let ((v 0) (vty 0) (nvals 0) (more t))
                                        (loop while (and more (< p stop))
                                              do (let ((op (u8)))
                                                   (case op
                                                     (#x41 (setq v (s32) vty #x7F nvals (+ nvals 1)))
                                                     (#x42 (multiple-value-bind (x q) (wasm-s32 cpu bytes p) (declare (ignore x)) (setq p q vty #x7E nvals (+ nvals 1))))
                                                     (#x43 (skip 4) (setq vty #x7D nvals (+ nvals 1)))
                                                     (#x44 (skip 8) (setq vty #x7C nvals (+ nvals 1)))
                                                     (#x23 (let ((x (u32))) (when (or (>= x (wasm-gcount cpu)) (/= (aref (wasm-gmut cpu) (wrap 8 x)) 0)) (raise :instance)) (setq v (aref (wasm-globals cpu) (wrap 8 x)) vty (aref (wasm-gtype cpu) (wrap 8 x)) nvals (+ nvals 1))))
                                                     (#xD0 (s33) (setq vty #x70 nvals (+ nvals 1)))
                                                     (#xD2 (let ((x (u32))) (when (>= x (wasm-fcount cpu)) (raise :instance))) (setq vty #x70 nvals (+ nvals 1)))
                                                     (#x0B (setq more nil))
                                                     (t (raise :illegal)))))
                                      (when more (raise :bound))
                                      (when (or (/= nvals 1) (/= vty vt)) (raise :instance))
                                       (setf (aref (wasm-globals cpu) (wrap 8 gi)) (wrap 128 v))
                                      (setf (wasm-gcount cpu) (+ gi 1)))))))
                               (7                  ; export
                                (let ((n (u32)))
                                  (dotimes (i n)
                                    (let ((nl (u32)) (ns p))
                                    (when (> (+ p nl) stop) (raise :bound))
                                      (skip nl)
                                      (let ((k (u8)) (x (u32)) (j (wasm-ecount cpu)))
                                        (when (or (>= j 256) (and (= k 0) (>= x (wasm-fcount cpu)))
                                                  (= k 1) (= k 4)
                                                  (and (= k 2) (>= x (wasm-mcount cpu)))
                                                  (and (= k 3) (>= x (wasm-gcount cpu))))
                                          (raise :instance))
                                        ;; a name names one export
                                        (dotimes (q (if (> j 256) 256 j))
                                          (when (and (= (aref (wasm-enlen cpu) q) nl)
                                                     (= 1 (wasm-same-bytes bytes ns (aref (wasm-ename cpu) q) nl)))
                                            (raise :instance)))
                                        (setf (aref (wasm-ename cpu) (wrap 8 j)) ns)
                                        (setf (aref (wasm-enlen cpu) (wrap 8 j)) nl)
                                        (setf (aref (wasm-ekind cpu) (wrap 8 j)) k)
                                        (setf (aref (wasm-eidx cpu) (wrap 8 j)) x)
                                        (setf (wasm-ecount cpu) (+ j 1)))))))
                               (10                 ; code
                                (let ((n (u32)) (fbase 0))
                                  (when (/= n (- (wasm-fcount cpu) (wasm-fimp cpu))) (raise :instance))
                                  (dotimes (i n)
                                    (let ((bs (u32)) (bstart p) (lb (u32)) (total 0))
                                      (setf (aref (wasm-flbase cpu) (wrap 10 (+ i (wasm-fimp cpu)))) fbase)
                                      (dotimes (j lb)
                                        (let ((cnt (u32)) (vt (valtype)))
                                          ;; a local starts as zero: a non-nullable reference has no default
                                          (when (= (logand vt #xFF) #x64) (raise :instance))
                                          (cond ((> (+ total cnt) #xFFFFFFFF) (raise :bound))
                                                ((> (+ fbase total cnt) 4096) (raise :instance))
                                                (t (dotimes (k cnt)
                                                      (setf (aref (wasm-flocals cpu) (+ fbase total k)) (logand vt #xFF)))
                                                   (setq total (+ total cnt))))))
                                      (setf (aref (wasm-flocal cpu) (wrap 10 (+ i (wasm-fimp cpu)))) total)
                                      (setq fbase (+ fbase total))
                                      (setf (aref (wasm-fcode cpu) (wrap 10 (+ i (wasm-fimp cpu)))) p)
                                      (setf (aref (wasm-fend cpu) (wrap 10 (+ i (wasm-fimp cpu)))) (+ bstart bs))
                                      (setq p (+ bstart bs))))))
                               (11                 ; data
                                (let ((n (u32)))
                                  (setq dn n) (when (and (>= dc 0) (/= n dc)) (raise :bound))
                                  (dotimes (i n)
                                    (let ((flags (u32)))
                                      (let ((more (member flags '(0 2))) (off 0) (nvals 0) (vty 0))
                                        (when (= flags 2) (when (>= (u32) (wasm-mcount cpu)) (raise :instance)))
                                        (loop while (and more (< p stop))
                                              do (let ((op (u8)))
                                                   (case op
                                                     (#x41 (setq off (s32) nvals (+ nvals 1) vty #x7F))
                                                     (#x23 (let ((x (u32))) (when (>= x (wasm-gcount cpu)) (raise :instance)) (setq off (aref (wasm-globals cpu) (wrap 8 x)) nvals (+ nvals 1) vty (aref (wasm-gtype cpu) (wrap 8 x)))))
                                                     (#x0B (setq more nil))
                                                     (t (raise :illegal)))))
                                        (when more (raise :bound))
                                        (when (or (/= nvals 1) (/= vty #x7F)) (raise :instance))
                                        (let ((sz (u32)))
                                          ;; the segment must fit the section, and an active one its memory
                                          (if (or (> (+ p sz) stop)
                                                  (and (member flags '(0 2)) (or (= (wasm-mcount cpu) 0) (> (+ (wrap 32 off) sz) (ash (wasm-pages cpu) 16)))))
                                              (raise :bound)
                                              (progn
                                                (when (member flags '(0 2))
                                                  (dotimes (k sz)
                                                    (set-mem 8 (wrap 32 (+ (wasm-mem-base cpu) off k)) (aref bytes (+ p k)))))
                                                ;; a passive segment's bytes live in the window, above the memory cap
                                                (when (= flags 1)
                                                  (let ((at (+ #x80000 (wasm-data-size cpu))))
                                                    (dotimes (k sz)
                                                      (set-mem 8 (wrap 32 (+ (wasm-mem-base cpu) at k)) (aref bytes (+ p k))))
                                                    (setf (wasm-data-base cpu) at
                                                          (wasm-data-size cpu) (+ (wasm-data-size cpu) sz))))
                                                (skip sz)))))))))
                               (12 (setq dc (u32))) ; data count: no more to do
                               (otherwise (raise :instance)))
                             (unless (= p stop) (raise :bound))
                             (setq p stop))))
                (when (and (>= dc 0) (/= dc dn)) (raise :bound))
                (if (/= 0 (wasm-exc cpu)) (wasm-exc cpu) (wasm-validate cpu bytes)))))))))
