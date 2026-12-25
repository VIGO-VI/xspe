;;;; link.lisp - SWF loading, ABC linking, AVM1/AVM2 initialization, and HLE hooks.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

;;; guest memory regions
(defconstant +rt-swf+ #x00400000)
(defconstant +rt-swf-room+ #x02000000)      ; 32 MiB raw SWF
(defconstant +rt-body+ #x02400000)
(defconstant +rt-body-room+ #x04000000)     ; 64 MiB decompressed body
(defconstant +rt-swfix+ #x06400000)
(defconstant +rt-swfix-room+ #x00400000)    ; 4 MiB SWF tag index
(defconstant +rt-abcix+ #x06800000)
(defconstant +rt-abcix-room+ #x01000000)    ; 16 MiB ABC index
(defconstant +rt-heap+ #x08000000)
(defconstant +rt-heap-end+ #x20000000)      ; 384 MiB guest VM heap

;;; active VM kind
(defconstant +vm-none+ 0)
(defconstant +vm-avm1+ 1)
(defconstant +vm-avm2+ 2)

;;; runtime stop reasons
(defconstant +rt-ok+ 0)
(defconstant +rt-format+ 1)
(defconstant +rt-unsupported+ 2)
(defconstant +rt-no-code+ 3)
(defconstant +rt-no-global+ 4)
(defconstant +rt-no-method+ 5)
(defconstant +rt-no-prop+ 6)
(defconstant +rt-no-class+ 7)
(defconstant +rt-no-api+ 8)
(defconstant +rt-refused+ 9)
(defconstant +rt-illegal+ 10)
(defconstant +rt-pending+ 11)
(defconstant +rt-no-heap+ 12)
(defconstant +rt-budget+ 13)

(defvar *rt-avm1* (isa.avm1:make-avm1))
(defvar *rt-avm2* (isa.avm2:make-avm2))
(declaim (type isa.avm1:avm1 *rt-avm1*) (type isa.avm2:avm2 *rt-avm2*))
(declaim (type u32 *rt-vm* *rt-stop* *rt-arg* *rt-swf-bytes* *rt-name-ea* *rt-name-len*))
(defparameter *rt-vm* 0)
(defparameter *rt-stop* 0)
(defparameter *rt-arg* 0)
(defparameter *rt-swf-bytes* 0)
(defparameter *rt-name-ea* 0)
(defparameter *rt-name-len* 0)
;; the ABC units of the movie: each DoABC block has its own index
(defparameter *rt-abcs* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-fn-str* (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-cls-name-hash* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-cls-rec* (make-array 1024 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-script-scopes* (make-array 65536 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-abc-ea* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-abc-len* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-abc-count* 0)
(defparameter *rt-abc-slice* 0)
(defparameter *rt-abc-cur* 0)

;; AVM2 HLE state, shared with the non-HLE runtime fallbacks
(defparameter *hle-display-class* 0)
(defparameter *hle-event-class* 0)
(defparameter *hle-eventobj-class* 0)
(defparameter *hle-more-class* 0)
(defparameter *hle-array-class* 0)
(defparameter *hle-type-str* 0)
(defparameter *hle-stage* 0)
(defparameter *hle-graphics-str* 0)
(defparameter *hle-first-str* 0)
(defparameter *hle-last-str* 0)
(defparameter *hle-next-str* 0)
(defparameter *hle-count-str* 0)
(defparameter *hle-fill-str* 0)
(defparameter *hle-rx-str* 0)
(defparameter *hle-ry-str* 0)
(defparameter *hle-rw-str* 0)
(defparameter *hle-rh-str* 0)
(defparameter *hle-x-str* 0)
(defparameter *hle-y-str* 0)
(defparameter *hle-kind-str* 0)
(defparameter *hle-fs-n* 0)
(defparameter *hle-fs-obj* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-fs-frame* (make-array 128 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *hle-fs-fn* (make-array 128 :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *hle-avm2-fs-last* 0)
(defparameter *hle-loaderinfo* 0)
(defparameter *hle-date-class* 0)
(defparameter *hle-string-class* 0)
(defparameter *hle-vector-class* 0)
(defparameter *hle-bytearray-class* 0)
(defparameter *hle-wrap-str* 0)
(defparameter *hle-time-str* 0)
(defparameter *hle-ef-frame* 0)
(defparameter *timer-clock* 0)
(defparameter *rt-script-cur* 0)
(defparameter *rt-doc-done* 0)

;; SymbolClass records: character id -> class name bytes in the SWF body
(defconstant +rt-sym-max+ 256)
(defparameter *rt-sym-n* 0)
(defparameter *rt-sym-chars* (make-array +rt-sym-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *rt-sym-ea* (make-array +rt-sym-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-sym-len* (make-array +rt-sym-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *rt-sym-name-ea* 0)
(defparameter *rt-sym-name-len* 0)

(defmacro stop (why arg) `(progn (setq *rt-stop* ,why *rt-arg* ,arg) 0))

;;; ---- HLE hooks (hle/flash.lisp defines them again in hle mode) ----------------

(declaim (notinline hle-avm1-start hle-avm1-resolve hle-avm1-native
                    hle-movie-created hle-movie-frame hle-movie-sync hle-movie-named
                    hle-movie-tick hle-avm2-frame-script hle-avm2-display-method-p
                    hle-avm2-enterframe
                    hle-avm2-start hle-avm2-find hle-avm2-call hle-avm2-construct hle-avm2-get hle-avm2-set
                    hle-avm2-render
                    hle-avm2-coerce-s))

(defun hle-movie-sync (cpu mid e)
  "write the MovieClip properties of MID into display entry E"
  (declare (type isa.avm1:avm1 cpu) (type u16 mid) (type u32 e) (ignorable cpu mid e))
  nil)

(defun hle-movie-created (cpu mid)
  (declare (type isa.avm1:avm1 cpu) (type u16 mid) (ignorable cpu mid))
  nil)

(defun hle-movie-frame (cpu mid)
  (declare (type isa.avm1:avm1 cpu) (type u16 mid) (ignorable cpu mid))
  nil)

(defun hle-movie-tick (cpu)
  (declare (type isa.avm1:avm1 cpu) (ignorable cpu))
  nil)

(defun hle-avm2-frame-script (cpu frame)
  (declare (type isa.avm2:avm2 cpu) (type u16 frame) (ignorable cpu frame))
  0)

(defun hle-avm2-display-method-p (ea len)
  (declare (type u32 ea len) (ignorable ea len))
  0)

(defun hle-avm2-enterframe (cpu)
  (declare (type isa.avm2:avm2 cpu) (ignorable cpu))
  0)

(defun hle-movie-named (mid e)
  (declare (type u16 mid) (type u32 e) (ignorable mid e))
  nil)

(defun hle-avm1-start (cpu) (declare (type isa.avm1:avm1 cpu) (ignorable cpu)) 1)
(defun hle-avm1-resolve (cpu name-ea)
  (declare (type isa.avm1:avm1 cpu) (type u32 name-ea) (ignorable cpu name-ea))
  0)
(defun hle-avm1-native (cpu kind)
  (declare (type isa.avm1:avm1 cpu) (type u32 kind) (ignorable cpu kind))
  0)

(defun hle-avm2-start (cpu) (declare (type isa.avm2:avm2 cpu) (ignorable cpu)) 1)
(defun hle-avm2-find (cpu name-ea name-len)
  (declare (type isa.avm2:avm2 cpu) (type u32 name-ea name-len) (ignorable cpu name-ea name-len))
  0)
(defun hle-avm2-call (cpu rtag rval name-ea name-len nargs retp)
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag) (type u64 rval)
           (type u32 name-ea name-len nargs retp)
           (ignorable cpu rtag rval name-ea name-len nargs retp))
  0)
(defun hle-avm2-construct (cpu rec o ridx nargs)
  (declare (type isa.avm2:avm2 cpu) (type u32 rec o nargs) (type u16 ridx)
           (ignorable cpu rec o ridx nargs))
  0)
(defun hle-avm2-render ()
  nil)

(defun hle-avm2-get (cpu rtag rval name-ea name-len)
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag) (type u64 rval)
           (type u32 name-ea name-len) (ignorable cpu rtag rval name-ea name-len))
  0)
(defun hle-avm2-set (cpu rtag rval name-ea name-len vtag vval)
  (declare (type isa.avm2:avm2 cpu) (type u8 rtag vtag) (type u64 rval vval)
           (type u32 name-ea name-len) (ignorable cpu rtag rval name-ea name-len vtag vval))
  0)
(defun hle-avm2-coerce-s (cpu tag val)
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (ignorable cpu tag val))
  0)

(defun set-stop-name (ea len)
  (declare (type u32 ea len))
  (setq *rt-name-ea* ea *rt-name-len* len))

(defun rt-load-abcs ()
  "parse every DoABC block of the loaded SWF into its ABC index -> fmt-ok, or an error"
  (let* ((tags (mem-read 32 (+ +rt-swfix+ swf-ix-tags)))
         (nt (mem-read 32 (+ +rt-swfix+ swf-ix-ntags)))
         (cnt (mem-read 32 (+ +rt-swfix+ swf-ix-abc-cnt)))
         (slice (wrap 32 (floor +rt-abcix-room+ (if (= cnt 0) 1 cnt))))
         (unit 0))
    (declare (type u32 tags nt cnt slice unit))
    (dotimes (i nt)
      (let ((tt (mem-read 32 (+ tags (* i swf-tag-size) swf-t-type))))
        (declare (type u32 tt))
        (when (and (or (= tt 72) (= tt 82)) (< unit 128))
          (let ((pay (mem-read 32 (+ tags (* i swf-tag-size) swf-t-ea)))
                (tlen (mem-read 32 (+ tags (* i swf-tag-size) swf-t-len)))
                (ix (wrap 32 (+ +rt-abcix+ (* unit slice))))
                (off 0))
            (declare (type u32 pay tlen ix off))
            ;; DoABCDefine has a flags word and a name string before the ABC
            (when (= tt 82)
              (when (< tlen 5) (return-from rt-load-abcs fmt-e-format))
              ;; the name is a NUL-terminated string, as swf-parse reads it
              (setq off (wrap 32 (+ 4 (cstr-len (+ pay 4) (- tlen 4)) 1))))
            (let ((aea (+ pay off))
                  (alen (- tlen off)))
              (declare (type u32 aea alen))
              (let ((arc (abc-parse aea alen ix slice)))
                (declare (type s32 arc))
                (when (/= arc fmt-ok) (return-from rt-load-abcs arc)))
              (setf (aref *rt-abcs* unit) ix
                    (aref *rt-abc-ea* unit) aea
                    (aref *rt-abc-len* unit) alen)
              (setq unit (+ unit 1)))))))
    (setq *rt-abc-count* unit *rt-abc-slice* slice)
    (if (= unit 0) fmt-e-format fmt-ok)))


(defun rt-load-symbols ()
  "read every SymbolClass (tag 76) record into the *RT-SYM-* arrays -> 1"
  (setq *rt-sym-n* 0 *rt-sym-name-ea* 0 *rt-sym-name-len* 0)
  (let* ((tags (mem-read 32 (+ +rt-swfix+ swf-ix-tags)))
         (nt (mem-read 32 (+ +rt-swfix+ swf-ix-ntags))))
    (declare (type u32 tags nt))
    (dotimes (i nt 1)
      (let ((tt (mem-read 32 (+ tags (* i swf-tag-size) swf-t-type))))
        (declare (type u32 tt))
        (when (or (= tt swf-tag-symbol-class) (= tt 56))
          (let ((pay (mem-read 32 (+ tags (* i swf-tag-size) swf-t-ea)))
                (tlen (mem-read 32 (+ tags (* i swf-tag-size) swf-t-len))))
            (declare (type u32 pay tlen))
            (when (>= tlen 2)
              (let ((cnt (le16 pay))
                    (p (+ pay 2))
                    (left (- tlen 2)))
                (declare (type u32 cnt p left))
                (dotimes (k cnt)
                  (when (< left 2) (return))
                  (let ((cid (le16 p)))
                    (declare (type u16 cid))
                    (setq p (+ p 2) left (- left 2))
                    (let ((nlen (cstr-len p left)))
                      (declare (type u32 nlen))
                      (when (and (< left nlen) (> left 0))
                        ;; no terminator in the payload
                        (return-from rt-load-symbols 1))
                      (when (< *rt-sym-n* +rt-sym-max+)
                        (setf (aref *rt-sym-chars* *rt-sym-n*) cid
                              (aref *rt-sym-ea* *rt-sym-n*) p
                              (aref *rt-sym-len* *rt-sym-n*) nlen)
                        (setq *rt-sym-n* (+ *rt-sym-n* 1)))
                      (let ((skip (+ nlen 1)))
                        (declare (type u32 skip))
                        (when (> skip left) (return))
                        (setq p (+ p skip) left (- left skip))))))))))))))

(defun rt-sym-name (char)
  "find the SymbolClass name of CHAR -> 1 (setting *RT-SYM-NAME-EA/LEN*), or 0"
  (declare (type u16 char))
  (setq *rt-sym-name-ea* 0 *rt-sym-name-len* 0)
  (let ((r 0))
    (dotimes (i *rt-sym-n* r)
      (when (and (= r 0) (= (aref *rt-sym-chars* i) char))
        (setq *rt-sym-name-ea* (aref *rt-sym-ea* i)
              *rt-sym-name-len* (aref *rt-sym-len* i)
              r 1)))))

(defun rt-load (size)
  "parse SWF of SIZE bytes at +RT-SWF+ and select AVM1 or AVM2 -> 1 or 0"
  (declare (type u32 size))
  (setq *rt-vm* +vm-none+ *rt-stop* +rt-ok+ *rt-arg* 0 *rt-swf-bytes* size
        *rt-name-ea* 0 *rt-name-len* 0)
  (let ((rc (swf-parse +rt-swf+ size +rt-body+ +rt-body-room+ +rt-swfix+ +rt-swfix-room+)))
    (declare (type s32 rc))
    (when (/= rc fmt-ok) (return-from rt-load (stop +rt-format+ (wrap 32 rc)))))
  (rt-load-symbols)
  (let ((ver (mem-read 32 (+ +rt-swfix+ swf-ix-ver)))
        (comp (mem-read 32 (+ +rt-swfix+ swf-ix-comp)))
        (frames (mem-read 32 (+ +rt-swfix+ swf-ix-frames)))
        (fps (ash (mem-read 32 (+ +rt-swfix+ swf-ix-fps)) -8))
        (ntags (mem-read 32 (+ +rt-swfix+ swf-ix-ntags)))
        (abc-cnt (mem-read 32 (+ +rt-swfix+ swf-ix-abc-cnt)))
        (avm1-cnt (mem-read 32 (+ +rt-swfix+ swf-ix-avm1-cnt))))
    (declare (type u32 ver comp frames fps ntags abc-cnt avm1-cnt))
    (when (>= *fmt-verbose* 1)
      (host-write-string "swf: v") (host-write-udec ver)
      (host-write-string (cond ((= comp 1) " CWS") ((= comp 2) " ZWS") (t " FWS")))
      (host-write-string " frames ") (host-write-udec frames)
      (host-write-string " fps ") (host-write-udec fps)
      (host-write-string " tags ") (host-write-udec ntags)
      (host-write-string (if (> abc-cnt 0) " AVM2"
                             (if (or (> avm1-cnt 0)
                                     (> (mem-read 32 (+ +rt-swfix+ swf-ix-shows)) 0))
                                 " AVM1" " no-code")))
      (host-newline))
    (cond ((> abc-cnt 0)
           (let ((arc (rt-load-abcs)))
             (declare (type s32 arc))
             (cond ((= arc fmt-e-unsupported)
                    (return-from rt-load (stop +rt-unsupported+ 46)))
                   ((/= arc fmt-ok)
                    (return-from rt-load (stop +rt-format+ (wrap 32 arc))))))
           (setq *rt-vm* +vm-avm2+)
           1)
          ((> avm1-cnt 0)
           (setq *rt-vm* +vm-avm1+)
           1)
          ;; an animation without code is an AVM1 movie: its timeline runs
          ((> (mem-read 32 (+ +rt-swfix+ swf-ix-shows)) 0)
           (setq *rt-vm* +vm-avm1+)
           1)
          (t (stop +rt-no-code+ 0)))))

(defun avm2-register-classes (cpu unit script)
  "put the classes of script SCRIPT of unit UNIT in the globals -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit script))
  (when (>= unit *rt-abc-count*) (return-from avm2-register-classes 0))
  (let ((aix (aref *rt-abcs* unit)))
    (declare (type u32 aix))
    (setf (isa.avm2:avm2-abc cpu) aix)
    (let ((ns (mem-read 32 (+ aix abc-ix-nscript))))
      (declare (type u32 ns))
      (when (>= script ns) (return-from avm2-register-classes 0))
      (let* ((scr (+ (mem-read 32 (+ aix abc-ix-scripts)) (* script abc-scr-size)))
             (g (isa.avm2:avm2-globals cpu))
             (scope (if (and (< unit 128) (< script 512))
                        (aref *rt-script-scopes* (+ (* unit 512) script))
                        0))
             (tp (mem-read 32 (+ scr abc-sc-traits)))
             (nt (mem-read 32 (+ scr abc-sc-ntraits))))
        (declare (type u32 scr g scope tp nt))
        (dotimes (k nt)
          (setq tp (isa.avm2:avm2-trait-next tp #xFFFFFFFF))
          (when (= tp 0) (return))
          (when (= isa.avm2:*tr-kind* 4)
            (let ((ea (abc-mn-str isa.avm2:*tr-name*))
                  (len *rt-mn-len*))
              (declare (type u32 ea len))
              (when (/= ea 0)
                (let ((ks (isa.avm2:avm2-make-str cpu ea len))
                      (rec (isa.avm2:avm2-class-at cpu isa.avm2:*tr-method*))
                      (disp isa.avm2:*tr-disp*))
                  (declare (type u32 ks rec disp))
                  (when (and (/= ks 0) (/= rec 0))
                    (isa.avm2:avm2-obj-set cpu g ks isa.avm2:+t-cls+ rec)
                    (mem-write 32 (+ rec isa.avm2:+avm2-cls-scope+) scope)
                    (when (/= scope 0)
                      (isa.avm2:avm2-obj-set cpu scope ks isa.avm2:+t-cls+ rec)
                      (when (> disp 0)
                        (isa.avm2:avm2-obj-set-slot cpu scope disp isa.avm2:+t-cls+ (wrap 64 rec))))))))))))
    1))

(defun avm2-register-script-traits (cpu unit script)
  "put the method and slot traits of script SCRIPT of unit UNIT in the globals"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit script))
  (when (>= unit *rt-abc-count*) (return-from avm2-register-script-traits 0))
  (let ((aix (aref *rt-abcs* unit))
        (g (isa.avm2:avm2-globals cpu))
        (scope (if (and (< unit 128) (< script 512))
                   (aref *rt-script-scopes* (+ (* unit 512) script))
                   0)))
    (declare (type u32 aix g scope))
    (setf (isa.avm2:avm2-abc cpu) aix)
    (let* ((scr (+ (mem-read 32 (+ aix abc-ix-scripts)) (* script abc-scr-size)))
           (nt (mem-read 32 (+ scr abc-sc-ntraits)))
           (p (mem-read 32 (+ scr abc-sc-traits))))
      (declare (type u32 scr nt p))
      (dotimes (k nt)
        (setq p (isa.avm2:avm2-trait-next p #xFFFFFFFF))
        (when (= p 0) (return))
        (let ((kind isa.avm2:*tr-kind*)
              (ea (abc-mn-str isa.avm2:*tr-name*))
              (len *rt-mn-len*))
          (declare (type u32 kind ea len))
          (when (/= ea 0)
            (let ((ks (isa.avm2:avm2-make-str cpu ea len)))
              (declare (type u32 ks))
              (when (/= ks 0)
                (cond ((= kind 4) nil)
                      ((or (= kind 1) (= kind 2) (= kind 3) (= kind 5))
                       (let ((m isa.avm2:*tr-method*)
                             (disp isa.avm2:*tr-disp*))
                         (declare (type u32 m disp))
                         (let ((fv (logior (ash (wrap 64 aix) 32)
                                           (wrap 64 m))))
                           (declare (type u64 fv))
                           (isa.avm2:avm2-obj-set cpu g ks isa.avm2:+t-fn+ fv)
                           (when (/= scope 0)
                             (isa.avm2:avm2-obj-set cpu scope ks isa.avm2:+t-fn+ fv)
                             (when (> disp 0)
                               (isa.avm2:avm2-obj-set-slot cpu scope disp
                                                            isa.avm2:+t-fn+ fv))))))
                      ((or (= kind 0) (= kind 6))
                       (let ((disp isa.avm2:*tr-disp*))
                         (declare (type u32 disp))
                         (isa.avm2:avm2-obj-set cpu g ks isa.avm2:+t-undef+ 0)
                         (when (/= scope 0)
                           (isa.avm2:avm2-obj-set cpu scope ks isa.avm2:+t-undef+ 0)
                           (when (> disp 0)
                             (isa.avm2:avm2-obj-set-slot cpu scope disp isa.avm2:+t-undef+ 0))))))))))))
  1))

(defun avm2-register-all (cpu)
  "put every script's classes and traits in the globals, so a name resolves in any order"
  (declare (type isa.avm2:avm2 cpu))
  (let ((u 0))
    (declare (type u32 u))
    (loop (when (>= u *rt-abc-count*) (return 1))
          (let ((ns (mem-read 32 (+ (aref *rt-abcs* u) abc-ix-nscript))))
            (declare (type u32 ns))
            (dotimes (k ns)
              (let ((sc (isa.avm2:avm2-make-obj cpu 0 8)))
                (declare (type u32 sc))
                (when (and (< u 128) (< k 512))
                  (setf (aref *rt-script-scopes* (+ (* u 512) k)) sc))
                (avm2-register-classes cpu u k)
                (avm2-register-script-traits cpu u k))))
          (setq u (+ u 1)))))

(defun rt-sym-class-rec (cpu char)
  "resolve the class named by the SymbolClass record of CHAR -> class record, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u16 char))
  (when (= (rt-sym-name char) 0) (return-from rt-sym-class-rec 0))
  (let ((ea *rt-sym-name-ea*)
        (len *rt-sym-name-len*))
    (declare (type u32 ea len))
    (let ((rec (avm2-class-by-name cpu ea len)))
      (declare (type u32 rec))
      (when (= rec 0)
        ;; a package-qualified SWF name resolves by its part after the last dot
        (let ((off 0) (i 0))
          (declare (type u32 off i))
          (loop while (< i len) do
            (when (= (mem-read 8 (+ ea i)) 46) (setq off (+ i 1)))
            (setq i (+ i 1)))
          (when (and (> off 0) (< off len))
            (setq rec (avm2-class-by-name cpu (+ ea off) (- len off))))))
      rec)))

(defun avm2-start-script (cpu unit script)
  "set up the frame of script SCRIPT of ABC unit UNIT -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 unit script))
  (when (>= unit *rt-abc-count*) (return-from avm2-start-script 0))
  (let ((aix (aref *rt-abcs* unit)))
    (declare (type u32 aix))
    (let ((ns (mem-read 32 (+ aix abc-ix-nscript)))
          (nbody (mem-read 32 (+ aix abc-ix-nbody))))
      (declare (type u32 ns nbody))
      (when (or (= ns 0) (= nbody 0) (>= script ns)) (return-from avm2-start-script 0))
      (let* ((scr (+ (mem-read 32 (+ aix abc-ix-scripts)) (* script abc-scr-size)))
             (midx (mem-read 32 (+ scr abc-sc-init)))
             (mt (mem-read 32 (+ aix abc-ix-methods)))
             (bidx (mem-read 32 (+ mt (* midx abc-m-size) abc-m-body))))
        (declare (type u32 scr midx mt bidx))
        (when (= bidx #xFFFFFFFF) (return-from avm2-start-script 0))
        (let* ((b (+ (mem-read 32 (+ aix abc-ix-bodies)) (* bidx abc-body-size)))
               (cea (mem-read 32 (+ b abc-b-code)))
               (clen (mem-read 32 (+ b abc-b-codelen)))
               (locs (mem-read 32 (+ b abc-b-locals)))
               (fl (if (< locs 16) 16 locs)))
          (declare (type u32 b cea clen locs fl))
          ;; a fresh script frame has undefined locals and local 0 = global object
          (dotimes (li fl)
            (setf (aref (isa.avm2:avm2-tags cpu) (wrap 16 li)) isa.avm2:+t-undef+
                  (aref (isa.avm2:avm2-vals cpu) (wrap 16 li)) 0))
          (setf (aref (isa.avm2:avm2-tags cpu) 0) isa.avm2:+t-obj+
                (aref (isa.avm2:avm2-vals cpu) 0) (isa.avm2:avm2-globals cpu))
          (setf (isa.avm2:avm2-lp cpu) 0
                (isa.avm2:avm2-fl cpu) fl
                (isa.avm2:avm2-sp cpu) (+ fl isa.avm2:+link-slots+)
                (isa.avm2:avm2-sc cpu) 0
                (isa.avm2:avm2-depth cpu) 0
                (isa.avm2:avm2-pc cpu) cea
                (isa.avm2:avm2-npc cpu) cea
                (isa.avm2:avm2-cb cpu) cea
                (isa.avm2:avm2-cend cpu) (+ cea clen)
                (isa.avm2:avm2-abc cpu) aix
                (isa.avm2:avm2-mth cpu) b
                (isa.avm2:avm2-exc cpu) 0
                (isa.avm2:avm2-xarg cpu) 0
                (isa.avm2:avm2-halt cpu) isa.avm2:+halt-run+)
          (setq *rt-abc-cur* unit *rt-script-cur* script)
          1)))))


(defun rt-start ()
  "initialize selected VM for entry execution -> 1 or 0"
  (cond ((= *rt-vm* +vm-avm1+)
         (let ((cpu *rt-avm1*))
           (setq *timer-clock* 0)
           (setf (isa.avm1:avm1-sp cpu) 0
                 (isa.avm1:avm1-depth cpu) 0
                 (isa.avm1:avm1-pc cpu) 0
                 (isa.avm1:avm1-npc cpu) 0
                 (isa.avm1:avm1-cb cpu) 0
                 (isa.avm1:avm1-cend cpu) 0
                 (isa.avm1:avm1-cp cpu) 0
                 (isa.avm1:avm1-cplen cpu) 0
                 (isa.avm1:avm1-swfver cpu) (wrap 8 (mem-read 32 (+ +rt-swfix+ swf-ix-ver)))
                 (isa.avm1:avm1-heap cpu) +rt-heap+
                 (isa.avm1:avm1-hend cpu) +rt-heap-end+
                 (isa.avm1:avm1-exc cpu) 0
                 (isa.avm1:avm1-xarg cpu) 0
                 (isa.avm1:avm1-halt cpu) isa.avm1:+halt-run+)
           (let ((g (isa.avm1:avm1-make-obj cpu 32)))
             (when (= g 0) (return-from rt-start (stop +rt-no-heap+ 0)))
             (setf (isa.avm1:avm1-globals cpu) g))
           (movie-reset)
           (hle-avm1-start cpu)))
        ((= *rt-vm* +vm-avm2+)
         (let ((cpu *rt-avm2*))
           (setq *timer-clock* 0 *hle-loaderinfo* 0 *hle-avm2-fs-last* 0 *hle-fs-n* 0
                 *hle-ef-frame* 0)
           (setf (isa.avm2:avm2-heap cpu) +rt-heap+
                 (isa.avm2:avm2-hend cpu) +rt-heap-end+
                 (isa.avm2:avm2-abc cpu) 0
                 (isa.avm2:avm2-exc cpu) 0
                 (isa.avm2:avm2-xarg cpu) 0
                 (isa.avm2:avm2-halt cpu) isa.avm2:+halt-run+)
           (setq *rt-doc-done* 0)
           (dotimes (ci 1024)
             (setf (aref *rt-cls-name-hash* ci) 0 (aref *rt-cls-rec* ci) 0))
           (isa.avm2:avm2-class-reset)
           (movie-reset)
           (let ((g (isa.avm2:avm2-make-obj cpu 0 32)))
             (when (= g 0) (return-from rt-start (stop +rt-no-heap+ 0)))
             (setf (isa.avm2:avm2-globals cpu) g)
             ;; local 0 = global scope object
             (setf (aref (isa.avm2:avm2-tags cpu) 0) isa.avm2:+t-obj+
                   (aref (isa.avm2:avm2-vals cpu) 0) g))
           (if (= (hle-avm2-start cpu) 1)
               (progn (avm2-register-all cpu) (avm2-start-script cpu 0 0))
               (stop +rt-no-heap+ 0))))
        (t (stop +rt-no-code+ 0))))
