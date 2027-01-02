;;;; movie.lisp - SWF movie clips: the character dictionary, the display list and the timeline.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A movie is one slot of *MV-*, the root at 0 and one slot per placed
;;;; DefineSprite instance. Each movie owns +MV-DL-MAX+ display entries in
;;;; *DL*, kept sorted by depth: a PlaceObject changes the entry at its depth,
;;;; a RemoveObject deletes it, and a ShowFrame ends the frame. A timeline is
;;;; the SWF tag stream of the movie (the body for the root, a sprite's control
;;;; tags for a sprite), read in order, so placement and DoAction interleave as
;;;; they do in Flash [SWF19].

(in-package :sys.flash)

;; capacities
(defconstant +mv-max+ 2048)            ; a game can keep hundreds of clips that are not on the stage
(defconstant +mv-dl-max+ 256)
(defconstant +ch-max+ 65535)             ; an id has 16 bits [SWF19]
(defconstant +mv-none+ #xFFFF)
;; loaded movie timelines: dictionary 0 is the root SWF, slots 1..16 are
;; installed by loadMovie, loadMovieNum or MovieClipLoader
;; AVM1 levels 0..15, each a root movie slot with its own dictionary
(defconstant +mv-level-max+ 16)

;; one display entry: a run of u32 words in *DL*
(defconstant +dl-depth+ 0)
(defconstant +dl-char+ 1)
(defconstant +dl-child+ 2)
(defconstant +dl-clip+ 3)
(defconstant +dl-ratio+ 4)
(defconstant +dl-name-ea+ 5)
(defconstant +dl-name-len+ 6)
(defconstant +dl-visible+ 7)
(defconstant +dl-mat+ 8)        ; a b c d tx ty (16.16 scale, twips translate)
(defconstant +dl-cx+ 14)       ; mult r g b a (8.8), add r g b a
(defconstant +dl-bstate+ 22)    ; a button's state: 0 up, 1 over, 2 down
(defconstant +dl-obj+ 23)        ; the AVM2 object of a character that is no sprite, or 0
(defconstant +dl-frame+ 24)      ; the 1-based frame that placed it, plus +DL-KEPT+, or 0 from a script
(defconstant +dl-size+ 25)
;; a jump back keeps the entry, and its frame is not applied again yet
(defconstant +dl-kept+ #x10000)

(defconstant +mv-cx-base+ (* +mv-max+ +mv-dl-max+ +dl-size+))
(defconstant +mv-cx-levels+ 40)
(defparameter *dl*
  (make-array (+ (* +mv-max+ +mv-dl-max+ +dl-size+)
                 (* +mv-cx-levels+ 8))
              :element-type '(unsigned-byte 32) :initial-element 0))

(defparameter *mv-used* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *mv-parent* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element +mv-none+))
(defparameter *mv-depth* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *mv-char* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *mv-start* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-cursor* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-end* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-frame* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *mv-total* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *mv-playing* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *mv-count* (make-array +mv-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *mv-alloc-cursor* 1)
(declaim (type u16 *mv-alloc-cursor*))
(defparameter *mv-made* 0)              ; the clips made since the last collection (gc.lisp)
(defparameter *mv-obj* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-fresh* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *mv-seq* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-seq-next* 1)
(declaim (type u32 *mv-seq-next*))
;; last timeline frame whose AVM2 frame scripts ran, per movie slot
(defparameter *hle-fs-last-clip* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
;; AVM1 clip actions: SWF byte range and load/enter state per placed clip
(defparameter *mv-act-ea* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-act-len* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-act-state* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))

;; the character dictionary: character id -> slot
(defparameter *ch-count* 0)
(defparameter *ch-id* (make-array +ch-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ch-type* (make-array +ch-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ch-ea* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ch-len* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
;; a bitmap's decoded picture and size, made on its first draw
(defparameter *ch-data* (make-array +ch-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ch-w* (make-array +ch-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ch-h* (make-array +ch-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ch-slot* (make-array (* +mv-dict-max+ 65536) :element-type '(unsigned-byte 16) :initial-element 0))
;; dictionary that allocated each character slot
(defparameter *ch-dict* (make-array +ch-max+ :element-type '(unsigned-byte 8) :initial-element 0))
;; character dictionary chosen for each movie: a loaded timeline selects its
;; own dictionary, its normal children inherit it, and the root is dictionary 0
(defparameter *mv-dict* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
;; the load slot owned by a movie, or 0 when it only inherits a dictionary
(defparameter *mv-dict-own* (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *mv-cur-dict* 0)
;; a picture loaded into a movie by loadMovie: ARGB bytes and pixel size
(defparameter *mv-pic* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-pic-w* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-pic-h* (make-array +mv-max+ :element-type '(unsigned-byte 32) :initial-element 0))
;; loaded SWF bodies, indexed by dictionary slot 1..+MV-DICT-MAX+-1
(defconstant +mv-load-raw-max+ 16777216)
(defconstant +mv-load-body-max+ 33554432)
(defparameter *ld-raw-len* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-body* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-blen* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-ix* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-frames* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-ver* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-fps* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-bg* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
;; the JPEGTables tag of the file, which its DefineBits tags share
(defparameter *ld-jt-ea* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-jt-len* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-has-bg* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
;; AVM1 script color transforms per movie slot: 8 fixed8 words and active flags.
(defparameter *mv-cxform*
  (make-array (* +mv-max+ 8) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-cxform-on*
  (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
;; Last-synced AVM1 transform property bits (_x _y _xscale _yscale _rotation) per movie slot.
(defparameter *mv-sync-props*
  (make-array (* +mv-max+ 5) :element-type '(unsigned-byte 64) :initial-element 0))
(defparameter *mv-sync-on*
  (make-array +mv-max+ :element-type '(unsigned-byte 8) :initial-element 0))
;; ExportAssets names per loaded movie dictionary.
(defconstant +ld-exp-max+ 128)
(defparameter *ld-exp-n* (make-array +mv-dict-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-exp-cid* (make-array (* +mv-dict-max+ +ld-exp-max+) :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *ld-exp-ea* (make-array (* +mv-dict-max+ +ld-exp-max+) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *ld-exp-len* (make-array (* +mv-dict-max+ +ld-exp-max+) :element-type '(unsigned-byte 32) :initial-element 0))
;; AVM1 level N -> its root movie slot, or +MV-NONE+ when absent
(defparameter *mv-level-mid* (make-array +mv-level-max+ :element-type '(unsigned-byte 16) :initial-element #xFFFF))

;; stage and counters
(defparameter *flash-bg* #xFFFFFF)
(defparameter *flash-stage-w* 0)
(defparameter *flash-stage-h* 0)
(defparameter *mv-overflow* 0)

(defmacro mv-full (what n)
  "count something that found no place among the N of WHAT, and name the first such loss"
  `(progn
     (when (= *mv-overflow* 0)
       (host-write-string ,(format nil "flash: no room for all ~a at a time" what)) (host-write-string " (limit ")
       (host-write-udec ,n) (host-write-string ")") (host-newline))
     (setq *mv-overflow* (+ *mv-overflow* 1))))

;; the last removal of each depth in the frames of a jump, valid when its number is that of the jump
(defparameter *mv-gone* (make-array 65536 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-gone-id* (make-array 65536 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-gone-n* 0)
(defparameter *mv-insns* 0)
(defparameter *mv-cur-movie* 0)
(defparameter *mv-draw-mid* 0)
;; set while replaying earlier frames of a nested AVM1 timeline for display
(defparameter *hle-swf-avm1-skip* 0)

(declaim (notinline draw-clear draw-reset-all))

(defun dict-find (id)
  "the dictionary slot of character ID in the current dictionary, or #XFFFFFFFF"
  (declare (type u16 id))
  (let ((k (aref *ch-slot* (+ (* *mv-cur-dict* 65536) id))))
    (declare (type u16 k))
    (if (= k 0) #xFFFFFFFF (wrap 32 (- k 1)))))

(defun dict-add (id ttype ea len)
  "record character ID as tag TTYPE at EA, LEN bytes in the current dictionary
   -> its slot, or #XFFFFFFFF"
  (declare (type u16 id ttype) (type u32 ea len))
  (let* ((base (* *mv-cur-dict* 65536))
         (k (aref *ch-slot* (+ base id))))
    (declare (type u32 base) (type u16 k))
    (if (/= k 0)
        (let ((s (wrap 32 (- k 1))))
          (setf (aref *ch-type* s) ttype (aref *ch-ea* s) ea (aref *ch-len* s) len)
          s)
        (if (>= *ch-count* +ch-max+)
            (progn (mv-full "the characters" +ch-max+) #xFFFFFFFF)
            (let ((s *ch-count*))
              (setf (aref *ch-id* s) id
                    (aref *ch-type* s) ttype
                    (aref *ch-ea* s) ea
                    (aref *ch-len* s) len
                    (aref *ch-data* s) 0
                    (aref *ch-dict* s) *mv-cur-dict*
                    (aref *ch-slot* (+ base id)) (wrap 16 (+ s 1)))
              (setq *ch-count* (+ s 1))
              s)))))

(defun dl-base (mid)
  (declare (type u16 mid))
  (* mid +mv-dl-max+ +dl-size+))

(defun dl-find (mid depth)
  "the entry index at DEPTH in the display list of MID, or #XFFFFFFFF"
  (declare (type u16 mid depth))
  (let ((lo 0)
        (hi (aref *mv-count* mid))
        (base (dl-base mid)))
    (declare (type u32 lo hi base))
    (loop (when (>= lo hi) (return #xFFFFFFFF))
          (let* ((m (ash (+ lo hi) -1))
                 (d (aref *dl* (+ base (* m +dl-size+) +dl-depth+))))
            (declare (type u32 m d))
            (cond ((= d depth) (return m))
                  ((< d depth) (setq lo (+ m 1)))
                  (t (setq hi m)))))))

(defun dl-new (mid depth)
  "the entry at DEPTH in MID, inserted in depth order -> index, or #XFFFFFFFF"
  (declare (type u16 mid depth))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid))
        (lo 0)
        (hi 0))
    (declare (type u16 n) (type u32 base lo hi))
    (setq hi n)
    (loop (when (>= lo hi) (return))
          (let* ((m (ash (+ lo hi) -1))
                 (d (aref *dl* (+ base (* m +dl-size+) +dl-depth+))))
            (declare (type u32 m d))
            (cond ((= d depth) (return-from dl-new m))
                  ((< d depth) (setq lo (+ m 1)))
                  (t (setq hi m)))))
    (when (>= n +mv-dl-max+)
      (mv-full "the children of a clip" +mv-dl-max+)
      (return-from dl-new #xFFFFFFFF))
    (let ((pos lo)
          (j n))
      (declare (type u32 pos) (type u16 j))
      (loop (when (<= j pos) (return))
            (let ((src (+ base (* (- j 1) +dl-size+)))
                  (dst (+ base (* j +dl-size+))))
              (dotimes (f +dl-size+)
                (setf (aref *dl* (+ dst f)) (aref *dl* (+ src f)))))
            (setq j (- j 1)))
      (let ((e (+ base (* pos +dl-size+))))
        (declare (type u32 e))
        (dotimes (f +dl-size+)
          (setf (aref *dl* (+ e f)) 0))
        (setf (aref *dl* (+ e +dl-depth+)) depth
              (aref *dl* (+ e +dl-child+)) +mv-none+
              (aref *dl* (+ e +dl-visible+)) 1
              (aref *dl* (+ e +dl-mat+ 0)) #x10000
              (aref *dl* (+ e +dl-mat+ 3)) #x10000
              (aref *dl* (+ e +dl-cx+ 0)) 256
              (aref *dl* (+ e +dl-cx+ 1)) 256
              (aref *dl* (+ e +dl-cx+ 2)) 256
              (aref *dl* (+ e +dl-cx+ 3)) 256))
      (setf (aref *mv-count* mid) (+ n 1))
      pos)))

(defun dl-plain (e)
  "give entry E the transform of a new one"
  (declare (type u32 e))
  (dotimes (i 6) (setf (aref *dl* (+ e +dl-mat+ i)) (if (or (= i 0) (= i 3)) #x10000 0)))
  (dotimes (i 8) (setf (aref *dl* (+ e +dl-cx+ i)) (if (< i 4) 256 0)))
  (setf (aref *dl* (+ e +dl-ratio+)) 0)
  nil)

(defun mv-clear (mid)
  "mark every active display entry of MID free"
  (declare (type u16 mid))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid)))
    (declare (type u16 n) (type u32 base))
    (dotimes (i n)
      (let ((e (+ base (* i +dl-size+))))
        (declare (type u32 e))
        (setf (aref *dl* (+ e +dl-depth+)) #xFFFF
              (aref *dl* (+ e +dl-child+)) +mv-none+
              (aref *dl* (+ e +dl-obj+)) 0))))
  (setf (aref *mv-count* mid) 0))

(defun mv-dict-release (mid)
  "release the loaded movie dictionary owned by MID, if any"
  (declare (type u16 mid))
  (let ((slot (aref *mv-dict-own* mid)))
    (declare (type u8 slot))
    (when (and (> slot 0) (< slot +mv-dict-max+))
      (let ((base (* slot 65536)))
        (declare (type u32 base))
        (dotimes (id 65536)
          (let ((k (aref *ch-slot* (+ base id))))
            (declare (type u16 k))
            (when (and (/= k 0) (< (- k 1) +ch-max+))
              (setf (aref *ch-slot* (+ base id)) 0
                    (aref *ch-data* (- k 1)) 0)))))
      (setf (aref *ld-exp-n* slot) 0
            (aref *mv-dict-own* mid) 0
            (aref *ld-body* slot) 0
            (aref *ld-raw-len* slot) 0
            (aref *ld-blen* slot) 0
            (aref *ld-ix* slot) 0
            (aref *ld-frames* slot) 0
            (aref *ld-ver* slot) 0
            (aref *ld-fps* slot) 0
            (aref *ld-bg* slot) 0
            (aref *ld-has-bg* slot) 0
            (aref *ld-jt-len* slot) 0)))
  nil)

(defun mv-root-mid (mid)
  "the root movie slot of the level holding MID, or +MV-NONE+"
  (declare (type u16 mid))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0))
    (return-from mv-root-mid +mv-none+))
  (let ((cur mid) (guard 0))
    (declare (type u16 cur) (type u32 guard))
    (loop while (< guard 64) do
      (let ((par (aref *mv-parent* cur)))
        (declare (type u16 par))
        (if (or (= par +mv-none+) (>= par +mv-max+)
                (= (aref *mv-used* par) 0) (= par cur))
            (return)
            (setq cur par)))
      (setq guard (+ guard 1)))
    cur))

(defun mv-level-get (level)
  "the active root movie slot of AVM1 level LEVEL, or +MV-NONE+"
  (declare (type u32 level))
  (cond ((= level 0) 0)
        ((>= level +mv-level-max+) +mv-none+)
        (t (let ((m (aref *mv-level-mid* level)))
             (declare (type u16 m))
             (if (and (< m +mv-max+) (= (aref *mv-used* m) 1)
                      (= (aref *mv-parent* m) +mv-none+))
                 m
                 +mv-none+)))))

(defun movie-dict-ver ()
  "the SWF version of the current movie dictionary"
  (let ((d *mv-cur-dict*))
    (declare (type u32 d))
    (if (and (> d 0) (< d +mv-dict-max+))
        (aref *ld-ver* d)
        (mem-read 32 (+ +rt-swfix+ swf-ix-ver)))))

(defun picture-size-p (ver w h)
  "1 if a script of the SWF version VER can make a BitmapData of W x H [RUFFLE core/src/bitmap.rs]"
  (declare (type u32 ver w h))
  (b2i (and (/= w 0) (/= h 0)
            (cond ((<= ver 9) (and (<= w 2880) (<= h 2880)))
                  ((<= ver 12) (and (< w 8192) (< h 8192) (< (* w h) 16777216)))
                  (t (and (<= w #x6666666) (<= h #x6666666) (< (* (the u64 w) h) #x20000000)))))))

(defun picture-p (w h)
  "1 if W x H is the size of a picture. A tag or a file can hold each size that the player knows."
  (declare (type u32 w h))
  (picture-size-p 13 w h))

(defun movie-dict-fps ()
  "the 8.8 frame rate of the current movie dictionary"
  (let ((d *mv-cur-dict*))
    (declare (type u32 d))
    (if (and (> d 0) (< d +mv-dict-max+))
        (aref *ld-fps* d)
        (mem-read 32 (+ +rt-swfix+ swf-ix-fps)))))

(defun dl-obj-free (e whole)
  "display entry E ends or changes its character: its AVM2 object leaves the timeline. WHOLE is 1
   if the clip that holds the entry goes too"
  (declare (type u32 e whole))
  (let ((o (aref *dl* (+ e +dl-obj+))))
    (declare (type u32 o))
    (when (/= o 0)
      (hle-avm2-entry-free o (if (= whole 1) e #xFFFFFFFF))
      (setf (aref *dl* (+ e +dl-obj+)) 0)))
  nil)

(defun mv-free (mid)
  "free MID and every movie it holds"
  (declare (type u16 mid))
  (when (or (= mid +mv-none+) (>= mid +mv-max+)) (return-from mv-free nil))
  (when (= (aref *mv-used* mid) 0) (return-from mv-free nil))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid)))
    (declare (type u16 n) (type u32 base))
    (dotimes (i n)
      (let* ((e (+ base (* i +dl-size+)))
             (child (aref *dl* (+ e +dl-child+))))
        (declare (type u32 e child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (mv-free (wrap 16 child)))
        (when (/= (aref *dl* (+ e +dl-obj+)) 0)
          (dl-obj-free e 1))
        (setf (aref *dl* (+ e +dl-depth+)) #xFFFF
              (aref *dl* (+ e +dl-child+)) +mv-none+))))
  (hle-movie-clip-unload mid)
  (when (= *rt-vm* +vm-avm1+)
    (let ((o (aref *mv-obj* mid)))
      (declare (type u32 o))
      (when (/= o 0)
        (isa.avm1:avm1-obj-set-native *rt-avm1* o 5 0 0 0 0))
      (setf (aref *mv-obj* mid) 0)))
  (hle-avm2-movie-unbind mid)
  (mv-dict-release mid)
  (setf (aref *mv-used* mid) 0
        (aref *mv-playing* mid) 0
        (aref *mv-fresh* mid) 0
        (aref *mv-count* mid) 0
        (aref *mv-dict* mid) 0
        (aref *mv-pic* mid) 0
        (aref *mv-pic-w* mid) 0
        (aref *mv-pic-h* mid) 0
        (aref *mv-act-ea* mid) 0
        (aref *mv-act-len* mid) 0
        (aref *mv-act-state* mid) 0
        (aref *mv-seq* mid) 0)
  (draw-clear mid)
  (when (> mid 0)
    (setq *mv-alloc-cursor* mid))
  nil)

(defun mv-alloc (parent depth char start end total)
  "a new movie slot for a sprite placed by PARENT at DEPTH -> movie id, or +MV-NONE+"
  (declare (type u16 parent depth char total) (type u32 start end))
  (let ((mid +mv-none+)
        (s *mv-alloc-cursor*))
    (declare (type u16 mid s))
    (when (or (= s 0) (>= s +mv-max+)) (setq s 1))
    (dotimes (i (- +mv-max+ 1))
      (when (= (aref *mv-used* s) 0)
        (setq mid s)
        (setq *mv-alloc-cursor* (if (>= (+ s 1) +mv-max+) 1 (wrap 16 (+ s 1))))
        (return))
      (setq s (if (>= (+ s 1) +mv-max+) 1 (wrap 16 (+ s 1)))))
    (when (= mid +mv-none+)
      (mv-full "the clips" +mv-max+)
      (return-from mv-alloc +mv-none+))
    (setf (aref *mv-used* mid) 1
          (aref *mv-parent* mid) parent
          (aref *mv-depth* mid) depth
          (aref *mv-char* mid) char
          (aref *mv-start* mid) start
          (aref *mv-cursor* mid) start
          (aref *mv-end* mid) end
          (aref *mv-frame* mid) 0
          (aref *mv-total* mid) total
          (aref *mv-playing* mid) 1
          (aref *mv-fresh* mid) 0
          (aref *mv-obj* mid) 0
          (aref *mv-dict* mid) (if (and (< parent +mv-max+)
                                        (= (aref *mv-used* parent) 1))
                                   (aref *mv-dict* parent)
                                   0)
          (aref *mv-dict-own* mid) 0
          (aref *mv-pic* mid) 0
          (aref *mv-pic-w* mid) 0
          (aref *mv-pic-h* mid) 0
          (aref *mv-act-ea* mid) 0
          (aref *mv-act-len* mid) 0
          (aref *mv-act-state* mid) 0
          (aref *mv-cxform-on* mid) 0
          (aref *mv-sync-on* mid) 0
          (aref *mv-seq* mid) *mv-seq-next*)
    (setq *mv-seq-next* (wrap 32 (+ *mv-seq-next* 1)))
    (draw-clear mid)
    (mv-clear mid)
    (hle-movie-created *rt-avm1* mid)
    (setq *mv-made* (+ *mv-made* 1))
    mid))

(defun mv-define-tag-p (ttype)
  "1 if TType defines a character"
  (declare (type u16 ttype))
  (if (or (= ttype swf-tag-define-shape) (= ttype swf-tag-define-shape2)
          (= ttype swf-tag-define-shape3) (= ttype swf-tag-define-shape4)
          (= ttype swf-tag-define-morph-shape) (= ttype swf-tag-define-morph-shape2)
          (= ttype swf-tag-define-sprite) (= ttype swf-tag-define-bits)
          (= ttype swf-tag-define-bits-jpeg2) (= ttype swf-tag-define-bits-jpeg3)
          (= ttype swf-tag-define-bits-jpeg4) (= ttype swf-tag-define-bits-lossless)
          (= ttype swf-tag-define-bits-lossless2) (= ttype swf-tag-define-font)
          (= ttype swf-tag-define-font2) (= ttype swf-tag-define-font3)
          (= ttype swf-tag-define-text) (= ttype swf-tag-define-text2)
          (= ttype swf-tag-define-edit-text) (= ttype swf-tag-define-button)
          (= ttype swf-tag-define-button2)
          (= ttype swf-tag-define-binary)
          (= ttype swf-tag-define-sound)
          (= ttype swf-tag-define-video-stream))
      1
      0))

(defun mov-scan (ea end level dict)
  "add every character definition of the tag stream [EA, END) to dictionary DICT"
  (declare (type u32 ea end level))
  (declare (type u32 dict))
  (let ((old *mv-cur-dict*))
    (setq *mv-cur-dict* dict)
    (when (<= level 16)
      (let ((p ea))
        (declare (type u32 p))
        (loop
          (when (>= (+ p 2) end) (return))
          (let* ((cl (le16 p))
                 (tt (ash cl -6))
                 (tl (logand cl #x3F))
                 (hdr 2))
            (declare (type u32 cl tt tl hdr))
            (when (= tl #x3F)
              (when (> (+ p 6) end) (return))
              (setq tl (le32 (+ p 2)) hdr 6))
            (let ((pay (+ p hdr)))
              (declare (type u32 pay))
              (when (> (+ pay tl) end) (return))
              (when (= tt swf-tag-end) (return))
              (cond ((= tt swf-tag-define-sprite)
                     (when (>= tl 4)
                       (dict-add (le16 pay) tt pay tl)
                       (mov-scan (+ pay 4) (+ pay tl) (+ level 1) dict)))
                    ((= tt swf-tag-jpeg-tables)
                     (setf (aref *ld-jt-ea* dict) pay (aref *ld-jt-len* dict) tl))
                    ((= tt swf-tag-video-frame)
                     (video-index-frame pay tl))
                    ((/= (mv-define-tag-p tt) 0)
                     (when (>= tl 2) (dict-add (le16 pay) tt pay tl))))
              (setq p (+ pay tl)))))))
    (setq *mv-cur-dict* old))
  nil)

(defun mv-set-child (mid e cid)
  "make the sprite Cid of entry E in MID its child movie"
  (declare (type u16 mid e cid))
  (let* ((base (+ (dl-base mid) (* e +dl-size+)))
         (old (aref *dl* (+ base +dl-child+)))
         (old-dict *mv-cur-dict*))
    (declare (type u32 base old old-dict))
    (setf (aref *dl* (+ base +dl-frame+)) (+ (aref *mv-frame* mid) 1))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (when (and (/= old +mv-none+) (< old +mv-max+))
      (mv-free (wrap 16 old)))
    (dl-obj-free base 0)
    (setf (aref *dl* (+ base +dl-child+)) +mv-none+)
    (let ((s (dict-find cid)))
      (declare (type u32 s))
      (when (and (/= s #xFFFFFFFF) (= (aref *ch-type* s) swf-tag-define-sprite))
        (let* ((ea (aref *ch-ea* s))
               (len (aref *ch-len* s))
               (cmid (mv-alloc mid (wrap 16 (aref *dl* (+ base +dl-depth+))) cid
                               (+ ea 4) (+ ea len) (le16 (+ ea 2)))))
          (declare (type u32 ea len) (type u16 cmid))
          (setf (aref *dl* (+ base +dl-child+)) cmid))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun mat-parse (ea base)
  "read a MATRIX at EA into the 6 words at BASE -> the next byte address"
  (declare (type u32 ea base))
  (let ((bp 0) (nb 0) (a #x10000) (b 0) (c 0) (d #x10000) (tx 0) (ty 0))
    (declare (type u32 bp nb a b c d tx ty))
    (let ((hs (swf-read-sbits ea bp 1)))
      (setq bp (+ bp 1))
      (when (/= hs 0)
        (setq nb (logand (swf-read-sbits ea bp 5) 31))
        (setq bp (+ bp 5))
        (setq a (swf-read-sbits ea bp nb))
        (setq bp (+ bp nb))
        (setq d (swf-read-sbits ea bp nb))
        (setq bp (+ bp nb))))
    (let ((hr (swf-read-sbits ea bp 1)))
      (setq bp (+ bp 1))
      (when (/= hr 0)
        (setq nb (logand (swf-read-sbits ea bp 5) 31))
        (setq bp (+ bp 5))
        (setq b (swf-read-sbits ea bp nb))
        (setq bp (+ bp nb))
        (setq c (swf-read-sbits ea bp nb))
        (setq bp (+ bp nb))))
    (setq nb (logand (swf-read-sbits ea bp 5) 31))
    (setq bp (+ bp 5))
    (when (> nb 0)
      (setq tx (swf-read-sbits ea bp nb))
      (setq bp (+ bp nb))
      (setq ty (swf-read-sbits ea bp nb))
      (setq bp (+ bp nb)))
    (setf (aref *dl* (+ base 0)) a
          (aref *dl* (+ base 1)) b
          (aref *dl* (+ base 2)) c
          (aref *dl* (+ base 3)) d
          (aref *dl* (+ base 4)) tx
          (aref *dl* (+ base 5)) ty)
    (+ ea (ash (+ bp 7) -3))))

(defun cx-parse (ea base alpha)
  "read a CXFORM at EA into 8 words at BASE (ALPHA 1 for CXFORMWITHALPHA) -> next address"
  (declare (type u32 ea base alpha))
  (let ((bp 0) (nb 0))
    (declare (type u32 bp nb))
    (dotimes (i 8) (setf (aref *dl* (+ base i)) 0))
    (setf (aref *dl* (+ base 0)) 256 (aref *dl* (+ base 1)) 256
          (aref *dl* (+ base 2)) 256 (aref *dl* (+ base 3)) 256)
    (let ((had (if (/= (swf-read-sbits ea bp 1) 0) 1 0))
          (has (if (/= (swf-read-sbits ea (+ bp 1) 1) 0) 1 0)))
      (declare (type u32 had has))
      (setq nb (logand (swf-read-sbits ea (+ bp 2) 4) 15) bp (+ bp 6))
      (when (= has 1)
        (dotimes (i (if (= alpha 1) 4 3))
          (let ((v (swf-read-sbits ea bp nb)))
            (setq bp (+ bp nb))
            (setf (aref *dl* (+ base i)) v))))
      (when (= had 1)
        (dotimes (i (if (= alpha 1) 4 3))
          (let ((v (swf-read-sbits ea bp nb)))
            (setq bp (+ bp nb))
            (setf (aref *dl* (+ base 4 i)) v)))))
    (+ ea (ash (+ bp 7) -3))))

(defun mv-clip-actions-end (start end)
  "end address after CLIPACTIONS at START, or #XFFFFFFFF when malformed"
  (declare (type u32 start end))
  (when (> (+ start 6) end) (return-from mv-clip-actions-end #xFFFFFFFF))
  (let ((fw (if (>= (movie-dict-ver) 6) 4 2))
        (p (+ start 2))
        (ok 1)
        (res #xFFFFFFFF))
    (declare (type u32 fw p ok res))
    (when (> (+ p fw) end) (setq ok 0))
    (when (= ok 1) (setq p (+ p fw)))
    (loop while (and (= ok 1) (= res #xFFFFFFFF)) do
      (let ((ev 0) (sz 0))
        (declare (type u32 ev sz))
        (if (> (+ p fw) end)
            (setq ok 0)
            (progn
              (setq ev (if (= fw 4) (le32 p) (wrap 32 (le16 p))))
              (if (= ev 0)
                  (setq res (+ p fw) ok 0)
                  (if (> (+ p fw 4) end)
                      (setq ok 0)
                      (progn
                        (setq sz (le32 (+ p fw)))
                        (setq p (+ p fw 4))
                        (if (and (/= (logand ev #x20000) 0) (< sz 1))
                            (setq ok 0)
                            (if (> sz (- end p))
                                (setq ok 0)
                                (progn
                                  (when (/= (logand ev #x20000) 0)
                                    (setq p (+ p 1) sz (- sz 1)))
                                  (if (> sz (- end p))
                                      (setq ok 0)
                                      (setq p (+ p sz)))))))))))))
    res))

(defun mv-read-clip-actions (mid base start end)
  "store CLIPACTIONS at START in entry BASE of movie MID and fire load"
  (declare (type u16 mid) (type u32 base start end))
  (let ((ae (mv-clip-actions-end start end)))
    (declare (type u32 ae))
    (when (/= ae #xFFFFFFFF)
      (let ((child (aref *dl* (+ base +dl-child+))))
        (declare (type u32 child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (let ((cm (wrap 16 child)))
            (unless (and (= (aref *mv-act-ea* cm) start)
                         (/= (aref *mv-act-state* cm) 0))
              (setf (aref *mv-act-ea* cm) start
                    (aref *mv-act-len* cm) (- ae start)
                    (aref *mv-act-state* cm) 0)
              (hle-movie-clip-load cm)))
          t)))))

(defun mv-attach (mid cid depth name-ea name-len)
  "attach character CID from the dictionary at DEPTH in MID with instance name
   NAME-EA/NAME-LEN -> display entry index, or #XFFFFFFFF"
  (declare (type u16 mid cid depth) (type u32 name-ea name-len))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0) (= (dict-find cid) #xFFFFFFFF))
    (return-from mv-attach #xFFFFFFFF))
  (let ((ei (dl-new mid depth)))
    (declare (type u32 ei))
    (when (= ei #xFFFFFFFF) (return-from mv-attach #xFFFFFFFF))
    (let ((base (+ (dl-base mid) (* ei +dl-size+))))
      (declare (type u32 base))
      (setf (aref *dl* (+ base +dl-char+)) cid
            (aref *dl* (+ base +dl-name-ea+)) name-ea
            (aref *dl* (+ base +dl-name-len+)) name-len)
      (mv-set-child mid (wrap 16 ei) cid)
      (let ((child (aref *dl* (+ base +dl-child+))))
        (declare (type u32 child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (mv-prime (wrap 16 child))))
      (hle-movie-named mid base)
      ei)))

(defun mv-create-empty (mid depth name-ea name-len)
  "create an empty child clip in MID at DEPTH with instance NAME-EA/NAME-LEN
   -> display entry index, or #XFFFFFFFF"
  (declare (type u16 mid depth) (type u32 name-ea name-len))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0))
    (return-from mv-create-empty #xFFFFFFFF))
  (let ((ei (dl-new mid depth)))
    (declare (type u32 ei))
    (when (= ei #xFFFFFFFF) (return-from mv-create-empty #xFFFFFFFF))
    (let ((base (+ (dl-base mid) (* ei +dl-size+))))
      (declare (type u32 base))
      (let ((old (aref *dl* (+ base +dl-child+))))
        (declare (type u32 old))
        (when (and (/= old +mv-none+) (< old +mv-max+))
          (mv-free (wrap 16 old))))
      (let ((child (mv-alloc mid depth 0 0 0 1)))
        (declare (type u16 child))
        (setf (aref *dl* (+ base +dl-char+)) 0
              (aref *dl* (+ base +dl-name-ea+)) name-ea
              (aref *dl* (+ base +dl-name-len+)) name-len
              (aref *dl* (+ base +dl-child+)) child))
      (hle-movie-named mid base)
      ei)))

(defun mv-place2 (mid pay len)
  "a PlaceObject2 tag at PAY, LEN bytes"
  (declare (type u16 mid) (type u32 pay len))
  (when (< len 3) (return-from mv-place2 nil))
  (let* ((flags (mem-read 8 pay))
         (depth (le16 (+ pay 1)))
         (q (+ pay 3))
         (ei (dl-find mid depth))
         (have (/= ei #xFFFFFFFF))
         (move (logand flags 1))
         (char-p (logand flags 2))
         (e 0))
    (declare (type u32 flags q ei e) (type u16 depth) (type u8 move char-p))
    ;; a PlaceObject without Move does not recreate a clip already at the
    ;; depth during a timeline rewind, and Modify needs an existing clip.
    (when (and (= move 1) (= char-p 0) (not have))
      (return-from mv-place2 nil))
    (setq e (if have ei (dl-new mid depth)))
    (when (= e #xFFFFFFFF) (return-from mv-place2 nil))
    (let ((base (+ (dl-base mid) (* e +dl-size+))))
      (declare (type u32 base))
      (when (/= char-p 0)
        (let ((cid (le16 q)))
          (declare (type u16 cid))
          (setq q (+ q 2))
          (when (or (not have) (= move 1))
            (setf (aref *dl* (+ base +dl-char+)) cid)
            (mv-set-child mid e cid))))
      (when (/= (logand flags 4) 0)
        (setq q (mat-parse q (+ base +dl-mat+))))
      (when (/= (logand flags 8) 0)
        ;; PlaceObject2 carries CXFORMWITHALPHA [SWF19]
        (setq q (cx-parse q (+ base +dl-cx+) 1)))
      (when (/= (logand flags #x10) 0)
        (setf (aref *dl* (+ base +dl-ratio+)) (le16 q))
        (setq q (+ q 2)))
      (when (/= (logand flags #x20) 0)
        (let ((n 0))
          (declare (type u32 n))
          (loop (when (or (>= (+ q n) (+ pay len)) (= (mem-read 8 (+ q n)) 0)) (return))
                (setq n (+ n 1)))
          (setf (aref *dl* (+ base +dl-name-ea+)) q
                (aref *dl* (+ base +dl-name-len+)) n)
          (setq q (+ q n 1))))
      (when (/= (logand flags #x40) 0)
        (setf (aref *dl* (+ base +dl-clip+)) (le16 q))
        (setq q (+ q 2)))
      (when (> (aref *dl* (+ base +dl-name-len+)) 0)
        (hle-movie-named mid base))
      (hle-movie-place-sync *rt-avm1* mid base)
      (when (and (/= (logand flags #x80) 0) (< q (+ pay len)))
        (mv-read-clip-actions mid base q (+ pay len))))
    nil))

(defun mv-skip-filters (q end)
  "skip a SWF FILTERLIST at Q bounded by END [SWF19] -> next byte address, or #xFFFFFFFF"
  (declare (type u32 q end))
  (when (>= q end) (return-from mv-skip-filters #xFFFFFFFF))
  (let ((n (mem-read 8 q))
        (i 0))
    (declare (type u32 n i))
    (setq q (+ q 1))
    (loop while (< i n) do
      (when (>= q end) (return-from mv-skip-filters #xFFFFFFFF))
      (let ((fid (mem-read 8 q))
            (skip 0))
        (declare (type u32 fid skip))
        (setq q (+ q 1))
        (cond
          ((= fid 0) (setq skip 23))    ; DropShadowFilter
          ((= fid 1) (setq skip 9))     ; BlurFilter
          ((= fid 2) (setq skip 15))    ; GlowFilter
          ((= fid 3) (setq skip 27))    ; BevelFilter
          ((or (= fid 4) (= fid 7))     ; GradientGlowFilter / GradientBevelFilter
           (when (>= q end) (return-from mv-skip-filters #xFFFFFFFF))
           (let ((cnt (mem-read 8 q)))
             (declare (type u32 cnt))
             (setq skip (+ 1 (* cnt 5) 19))))
          ((= fid 5)                    ; ConvolutionFilter
           (when (> (+ q 2) end) (return-from mv-skip-filters #xFFFFFFFF))
           (let ((mx (mem-read 8 q))
                 (my (mem-read 8 (+ q 1))))
             (declare (type u32 mx my))
             (setq skip (+ 2 (* mx my 4) 13))))
          ((= fid 6) (setq skip 80))    ; ColorMatrixFilter
          (t (return-from mv-skip-filters #xFFFFFFFF)))
        (when (> (+ q skip) end) (return-from mv-skip-filters #xFFFFFFFF))
        (setq q (+ q skip)))
      (setq i (+ i 1))))
  q)

(defun mv-place3 (mid pay len)
  "a PlaceObject3 tag at PAY, LEN bytes"
  (declare (type u16 mid) (type u32 pay len))
  (when (< len 4) (return-from mv-place3 nil))
  (let* ((flags (le16 pay))
         (depth (le16 (+ pay 2)))
         (q (+ pay 4))
         (e (dl-new mid depth)))
    (declare (type u32 flags q e) (type u16 depth))
    (when (= e #xFFFFFFFF) (return-from mv-place3 nil))
    (let ((base (+ (dl-base mid) (* e +dl-size+))))
      (declare (type u32 base))
      ;; class name before the character id
      (when (or (/= (logand flags #x800) 0)
                (and (/= (logand flags #x1000) 0) (= (logand flags 2) 0)))
        (let ((n 0))
          (declare (type u32 n))
          (loop (when (or (>= (+ q n) (+ pay len)) (= (mem-read 8 (+ q n)) 0)) (return))
                (setq n (+ n 1)))
          (setq q (+ q n 1))))
      (when (/= (logand flags 2) 0)
        (let ((cid (le16 q)))
          (declare (type u16 cid))
          (setq q (+ q 2))
          (setf (aref *dl* (+ base +dl-char+)) cid)
          (mv-set-child mid e cid)))
      (when (/= (logand flags 4) 0)
        (setq q (mat-parse q (+ base +dl-mat+))))
      (when (/= (logand flags 8) 0)
        (setq q (cx-parse q (+ base +dl-cx+) 1)))
      (when (/= (logand flags #x10) 0)
        (setf (aref *dl* (+ base +dl-ratio+)) (le16 q))
        (setq q (+ q 2)))
      (when (/= (logand flags #x20) 0)
        (let ((n 0))
          (declare (type u32 n))
          (loop (when (or (>= (+ q n) (+ pay len)) (= (mem-read 8 (+ q n)) 0)) (return))
                (setq n (+ n 1)))
          (setf (aref *dl* (+ base +dl-name-ea+)) q
                (aref *dl* (+ base +dl-name-len+)) n)
          (setq q (+ q n 1))))
      (when (/= (logand flags #x40) 0)
        (setf (aref *dl* (+ base +dl-clip+)) (le16 q))
        (setq q (+ q 2)))
      (when (/= (logand flags #x100) 0)
        (setq q (mv-skip-filters q (+ pay len))))
      (when (/= q #xFFFFFFFF)
        (when (/= (logand flags #x200) 0) (setq q (+ q 1)))
        (when (/= (logand flags #x400) 0) (setq q (+ q 1)))
        (when (/= (logand flags #x2000) 0)
          (setf (aref *dl* (+ base +dl-visible+)) (mem-read 8 q))
          (setq q (+ q 1)))
        (when (/= (logand flags #x4000) 0) (setq q (+ q 4)))
        (when (> (aref *dl* (+ base +dl-name-len+)) 0)
          (hle-movie-named mid base))
        (hle-movie-place-sync *rt-avm1* mid base)
        (when (and (/= (logand flags #x80) 0) (< q (+ pay len)))
          (mv-read-clip-actions mid base q (+ pay len))))
      (when (and (= q #xFFFFFFFF) (> (aref *dl* (+ base +dl-name-len+)) 0))
        (hle-movie-named mid base)))
    nil))

(defun mv-place1 (mid pay len)
  "a PlaceObject tag at PAY, LEN bytes"
  (declare (type u16 mid) (type u32 pay len))
  (when (< len 4) (return-from mv-place1 nil))
  (let* ((cid (le16 pay))
         (depth (le16 (+ pay 2)))
         (e (dl-new mid depth)))
    (declare (type u16 cid depth) (type u32 e))
    (when (= e #xFFFFFFFF) (return-from mv-place1 nil))
    (let ((base (+ (dl-base mid) (* e +dl-size+))))
      (declare (type u32 base))
      (setf (aref *dl* (+ base +dl-char+)) cid)
      (mv-set-child mid e cid)
      (let ((q (mat-parse (+ pay 4) (+ base +dl-mat+))))
        (declare (type u32 q))
        (when (< q (+ pay len))
          (cx-parse q (+ base +dl-cx+) 0)))
      (hle-movie-place-sync *rt-avm1* mid base)
      nil)))

(defun mv-remove-depth (mid depth)
  (declare (type u16 mid depth))
  (let ((i (dl-find mid depth)))
    (declare (type u32 i))
    (when (= i #xFFFFFFFF) (return-from mv-remove-depth nil))
    (let* ((base (dl-base mid))
           (child (aref *dl* (+ base (* i +dl-size+) +dl-child+)))
           (n (aref *mv-count* mid)))
      (declare (type u32 base child) (type u16 n))
      (when (and (/= child +mv-none+) (< child +mv-max+))
        (mv-free (wrap 16 child)))
      (dl-obj-free (+ base (* i +dl-size+)) 0)
      (let ((j i))
        (declare (type u32 j))
        (loop (when (>= (+ j 1) n) (return))
              (let ((dst (+ base (* j +dl-size+)))
                    (src (+ base (* (+ j 1) +dl-size+))))
                (dotimes (f +dl-size+)
                  (setf (aref *dl* (+ dst f)) (aref *dl* (+ src f)))))
              (setq j (+ j 1))))
      (let ((last (+ base (* (- n 1) +dl-size+))))
        (dotimes (f +dl-size+)
          (setf (aref *dl* (+ last f)) 0))
        (setf (aref *dl* (+ last +dl-depth+)) #xFFFF
              (aref *dl* (+ last +dl-child+)) +mv-none+))
      (setf (aref *mv-count* mid) (- n 1)))
    nil))

(defun mv-remove-clip (mid)
  "remove clip MID from its parent's display list"
  (declare (type u16 mid))
  (when (or (>= mid +mv-max+) (= mid 0) (= (aref *mv-used* mid) 0))
    (return-from mv-remove-clip nil))
  (let ((par (aref *mv-parent* mid)))
    (declare (type u16 par))
    (when (and (/= par +mv-none+) (< par +mv-max+) (= (aref *mv-used* par) 1))
      (let* ((base (dl-base par))
             (n (aref *mv-count* par))
             (i 0)
             (depth #xFFFF))
        (declare (type u32 base i depth) (type u16 n))
        (loop while (and (< i n) (= depth #xFFFF)) do
          (if (= (aref *dl* (+ base (* i +dl-size+) +dl-child+)) mid)
              (setq depth (aref *dl* (+ base (* i +dl-size+) +dl-depth+)))
              (setq i (+ i 1))))
        (when (/= depth #xFFFF)
          (mv-remove-depth par (wrap 16 depth))))))
  nil)

(defun mv-replaced-same-frame (mid depth next end)
  "1 when a later placement in this frame takes DEPTH with the same character
   as the entry already there, so the child movie keeps its timeline -> 1 or 0. In AVM2 the
   placement makes a new object [RUFFLE]."
  (declare (type u16 mid depth) (type u32 next end))
  (when (= *rt-vm* +vm-avm2+) (return-from mv-replaced-same-frame 0))
  (let ((i (dl-find mid depth)))
    (declare (type u32 i))
    (when (= i #xFFFFFFFF) (return-from mv-replaced-same-frame 0))
    (let* ((e (+ (dl-base mid) (* i +dl-size+)))
           (cid (aref *dl* (+ e +dl-char+)))
           (p next)
           (found 0)
           (done 0))
      (declare (type u32 e cid p found done))
      (loop while (and (= done 0) (= found 0) (< (+ p 2) end)) do
        (let* ((cl (le16 p))
               (tt (ash cl -6))
               (tl (logand cl #x3F))
               (hdr 2))
          (declare (type u32 cl tt tl hdr))
          (when (= tl #x3F)
            (if (> (+ p 6) end)
                (setq done 1)
                (setq tl (le32 (+ p 2)) hdr 6)))
          (when (= done 0)
            (let ((pay (+ p hdr)))
              (declare (type u32 pay))
              (if (> (+ pay tl) end)
                  (setq done 1)
                  (cond
                    ((or (= tt swf-tag-show-frame) (= tt swf-tag-end))
                     (setq done 1))
                    ((= tt swf-tag-place-object)
                     (when (and (>= tl 4) (= (le16 (+ pay 2)) depth)
                                (= (le16 pay) cid))
                       (setq found 1)))
                    ((= tt swf-tag-place-object2)
                     (when (>= tl 5)
                       (let ((fl (mem-read 8 pay))
                             (d (le16 (+ pay 1))))
                         (declare (type u32 fl) (type u16 d))
                         (when (and (= d depth) (/= (logand fl 2) 0)
                                    (= (le16 (+ pay 3)) cid))
                           (setq found 1)))))
                    ((= tt swf-tag-place-object3)
                     (when (>= tl 4)
                       (let ((fl (le16 pay))
                             (d (le16 (+ pay 2)))
                             (q 0))
                         (declare (type u32 fl q) (type u16 d))
                         (setq q (+ pay 4))
                         (when (or (/= (logand fl #x800) 0)
                                   (and (/= (logand fl #x1000) 0)
                                        (= (logand fl 2) 0)))
                           (loop while (and (< q (+ pay tl))
                                            (/= (mem-read 8 q) 0)) do
                             (setq q (+ q 1)))
                           (setq q (+ q 1)))
                         (when (and (= d depth) (/= (logand fl 2) 0)
                                    (<= (+ q 2) (+ pay tl))
                                    (= (le16 q) cid))
                           (setq found 1)))))
                    (t nil)))
            (when (= found 0) (setq p (+ pay tl)))))))
      found)))

(defun mv-remove1 (mid pay len next end)
  (declare (type u16 mid) (type u32 pay len next end))
  (when (>= len 4)
    (let ((depth (le16 (+ pay 2))))
      (declare (type u16 depth))
      (when (= (mv-replaced-same-frame mid depth next end) 0)
        (mv-remove-depth mid depth))))
  nil)

(defun mv-remove2 (mid pay len next end)
  (declare (type u16 mid) (type u32 pay len next end))
  (when (>= len 2)
    (let ((depth (le16 pay)))
      (declare (type u16 depth))
      (when (= (mv-replaced-same-frame mid depth next end) 0)
        (mv-remove-depth mid depth))))
  nil)

(defun mv-place-depth (tt pay)
  "the depth that the place or remove tag TT at PAY names, or #xFFFF for any other tag"
  (declare (type u32 tt pay))
  (wrap 16 (cond ((= tt swf-tag-place-object) (le16 (+ pay 2)))
                 ((= tt swf-tag-place-object2) (le16 (+ pay 1)))
                 ((= tt swf-tag-place-object3) (le16 (+ pay 2)))
                 ((= tt swf-tag-remove-object) (le16 (+ pay 2)))
                 ((= tt swf-tag-remove-object2) (le16 pay))
                 (t #xFFFF))))

(defun mv-place-again (mid tt pay len)
  "a place tag of a frame that a jump back went to, for the entry that stayed: its transform and
   ratio alone, as it is the same object [RUFFLE] -> 1, or 0 if no entry stayed there"
  (declare (type u16 mid) (type u32 tt pay len))
  (let ((i (dl-find mid (mv-place-depth tt pay))) (e 0) (q 0) (flags 0) (fresh 0))
    (declare (type u32 i e q flags fresh))
    (when (= i #xFFFFFFFF) (return-from mv-place-again 0))
    (setq e (+ (dl-base mid) (* i +dl-size+)))
    (when (= (logand (aref *dl* (+ e +dl-frame+)) +dl-kept+) 0) (return-from mv-place-again 0))
    (cond
      ((= tt swf-tag-place-object)
       (setq flags 4 fresh 1 q (+ pay 4)))
      ((= tt swf-tag-place-object2)
       (setq flags (mem-read 8 pay) q (+ pay 3)))
      (t
       (setq flags (le16 pay) q (+ pay 4))
       (when (or (/= (logand flags #x800) 0) (and (/= (logand flags #x1000) 0) (= (logand flags 2) 0)))
         (loop while (and (< q (+ pay len)) (/= (mem-read 8 q) 0)) do (setq q (+ q 1)))
         (setq q (+ q 1)))))
    (when (/= tt swf-tag-place-object)
      (when (= (logand flags 1) 0) (setq fresh 1))
      (when (/= (logand flags 2) 0) (setq q (+ q 2))))
    (when (= fresh 1) (dl-plain e))
    (when (/= (logand flags 4) 0) (setq q (mat-parse q (+ e +dl-mat+))))
    (if (= tt swf-tag-place-object)
        (when (< q (+ pay len)) (cx-parse q (+ e +dl-cx+) 0))
        (when (/= (logand flags 8) 0) (setq q (cx-parse q (+ e +dl-cx+) 1))))
    (when (and (/= tt swf-tag-place-object) (/= (logand flags #x10) 0))
      (setf (aref *dl* (+ e +dl-ratio+)) (le16 q)))
    (hle-movie-place-sync *rt-avm1* mid e)
    1))

(defun mv-display-tag (mid tt pay len next end)
  "apply the display list tag TT of LEN bytes at PAY; NEXT is the tag after it -> 1, or 0 for any
   other tag"
  (declare (type u16 mid) (type u32 tt pay len next end))
  (cond
    ((or (= tt swf-tag-place-object) (= tt swf-tag-place-object2) (= tt swf-tag-place-object3))
     (when (and (>= len 4) (= (mv-place-again mid tt pay len) 1)) (return-from mv-display-tag 1))
     (cond ((= tt swf-tag-place-object) (mv-place1 mid pay len))
           ((= tt swf-tag-place-object2) (mv-place2 mid pay len))
           (t (mv-place3 mid pay len)))
     1)
    ((or (= tt swf-tag-remove-object) (= tt swf-tag-remove-object2))
     ;; an entry that a jump back kept did not exist at the time of an earlier removal
     (cond ((= (mv-kept-p mid (mv-place-depth tt pay)) 1) nil)
           ((= tt swf-tag-remove-object) (mv-remove1 mid pay len next end))
           (t (mv-remove2 mid pay len next end)))
     1)
    (t 0)))

(defun mv-frame-applied (mid)
  "the frame of MID is whole: the entries that it placed are no longer waiting for their frame"
  (declare (type u16 mid))
  (dotimes (i (aref *mv-count* mid))
    (let ((e (+ (dl-base mid) (* i +dl-size+) +dl-frame+)))
      (declare (type u32 e))
      (when (<= (logand (aref *dl* e) #xFFFF) (aref *mv-frame* mid))
        (setf (aref *dl* e) (logand (aref *dl* e) #xFFFF)))))
  nil)

(defun mv-rewind (mid target)
  "MID goes back to frame TARGET: the entries of later frames go, and the others wait for theirs"
  (declare (type u16 mid target))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid))
        (i 0)
        (dst 0))
    (declare (type u16 n dst) (type u32 base i))
    (loop while (< i n) do
      (let* ((se (+ base (* i +dl-size+)))
             (f (logand (aref *dl* (+ se +dl-frame+)) #xFFFF)))
        (declare (type u32 se f))
        (if (> f target)
            (let ((child (aref *dl* (+ se +dl-child+)))
                  (had-unload 0))
              (declare (type u32 child) (type u8 had-unload))
              (when (and (/= child +mv-none+) (< child +mv-max+))
                (when (/= (aref *mv-act-len* (wrap 16 child)) 0) (setq had-unload 1))
                (mv-free (wrap 16 child)))
              (when (/= (aref *dl* (+ se +dl-obj+)) 0)
                (dl-obj-free se 0))
              ;; If an onUnload action ran and could have mutated MID's display list,
              ;; compact current live tail immediately and fall back to checking *mv-count*.
              (when (and (= had-unload 1) (/= (aref *mv-count* mid) n))
                (return-from mv-rewind (mv-rewind mid target)))
              (setq i (+ i 1)))
            (progn
              (when (/= f 0)
                (setf (aref *dl* (+ se +dl-frame+)) (logior f +dl-kept+)))
              (when (/= dst i)
                (let ((de (+ base (* dst +dl-size+))))
                  (declare (type u32 de))
                  (dotimes (k +dl-size+)
                    (setf (aref *dl* (+ de k)) (aref *dl* (+ se k))))))
              (setq dst (+ dst 1)
                    i (+ i 1))))))
    (let ((j dst))
      (declare (type u16 j))
      (loop while (< j n) do
        (let ((e (+ base (* j +dl-size+))))
          (declare (type u32 e))
          (setf (aref *dl* (+ e +dl-depth+)) #xFFFF
                (aref *dl* (+ e +dl-child+)) +mv-none+
                (aref *dl* (+ e +dl-obj+)) 0))
        (setq j (+ j 1))))
    (setf (aref *mv-count* mid) dst))
  nil)

(defun mv-replay (mid p want lookahead)
  "apply the display list tags of MID from P until WANT frames are done. A place whose object a
   later tag removes again makes no object. When LOOKAHEAD is 1, pass 0 also scans frame WANT+1."
  (declare (type u16 mid want lookahead) (type u32 p))
  (let ((end (aref *mv-end* mid)) (start p) (from (aref *mv-frame* mid)))
    (declare (type u32 end start) (type u16 from))
    (setq *mv-gone-n* (+ *mv-gone-n* 1))
    ;; pass 0 notes the last removal at each depth, and pass 1 applies what is after it
    (dotimes (pass 2)
      (setf (aref *mv-frame* mid) from)
      (setq p start)
      (loop while (and (< p end)
                       (< (aref *mv-frame* mid)
                          (if (= pass 0) (wrap 16 (+ want lookahead)) want))) do
        (let* ((cl (le16 p)) (tt (ash cl -6)) (tl (logand cl #x3F)) (hdr 2) (pay 0) (d 0))
          (declare (type u32 cl tt tl hdr pay) (type u16 d))
          (when (= tl #x3F) (setq tl (le32 (+ p 2)) hdr 6))
          (setq pay (+ p hdr) p (+ pay tl) d (mv-place-depth tt pay))
          (cond
            ((= tt swf-tag-end) (setq p end))
            ((= tt swf-tag-show-frame)
             (setf (aref *mv-frame* mid) (wrap 16 (+ (aref *mv-frame* mid) 1)))
             (when (= pass 1) (mv-frame-applied mid)))
            ((/= d #xFFFF)
             (let ((rem (b2i (or (= tt swf-tag-remove-object) (= tt swf-tag-remove-object2)))))
               (declare (type u32 rem))
               (cond
                 ((= pass 0)
                  (when (= rem 1)
                    (setf (aref *mv-gone* d) pay (aref *mv-gone-id* d) *mv-gone-n*)))
                 ((and (= rem 0) (= (aref *mv-gone-id* d) *mv-gone-n*) (< pay (aref *mv-gone* d))) nil)
                 (t (mv-display-tag mid tt pay tl p end)))))))))
    (setf (aref *mv-frame* mid) want))
  nil)

(defun mv-kept-p (mid depth)
  "1 if a jump back kept the entry at DEPTH and its frame is not applied yet"
  (declare (type u16 mid depth))
  (let ((i (dl-find mid depth)))
    (declare (type u32 i))
    (if (= i #xFFFFFFFF)
        0
        (b2i (/= (logand (aref *dl* (+ (dl-base mid) (* i +dl-size+) +dl-frame+)) +dl-kept+) 0)))))

(defconstant +fa-max+ 64)
(defparameter *fa-n* 0)
(defparameter *fa-pay* (make-array +fa-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *fa-len* (make-array +fa-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *mv-goto-pending* 0)
(declaim (type u8 *mv-goto-pending*))

(defun mv-frame-action (pay len)
  "queue a frame action to run when the frame shows"
  (declare (type u32 pay len))
  (when (and (< *fa-n* +fa-max+) (> len 0))
    (setf (aref *fa-pay* *fa-n*) pay
          (aref *fa-len* *fa-n*) len)
    (setq *fa-n* (+ *fa-n* 1)))
  nil)

(defun mv-flush-actions (mid)
  "run the queued frame actions of MID in order"
  (declare (type u16 mid))
  (let ((n *fa-n*) (i 0))
    (declare (type u32 n i))
    (setq *fa-n* 0)
    (loop while (< i n) do
      (let ((pay (aref *fa-pay* i))
            (len (aref *fa-len* i)))
        (declare (type u32 pay len))
        (when (= *rt-stop* +rt-ok+)
          (mv-action mid pay len)))
      (setq i (+ i 1))))
  nil)

(defun mv-action (mid pay len)
  "run the AVM1 action block [PAY, PAY+LEN) in MID"
  (declare (type u16 mid) (type u32 pay len))
  (when (or (/= *rt-vm* +vm-avm1+) (/= *hle-swf-avm1-skip* 0) (= len 0))
    (return-from mv-action nil))
  (let ((cpu *rt-avm1*)
        (old *mv-cur-movie*)
        (old-dict *mv-cur-dict*)
        (oldscope 0))
    (declare (type isa.avm1:avm1 cpu) (type u32 old old-dict oldscope))
    (setq oldscope (isa.avm1:avm1-scope cpu)
          *mv-cur-movie* mid
          *mv-cur-dict* (aref *mv-dict* mid))
    (setf (isa.avm1:avm1-pc cpu) pay
          (isa.avm1:avm1-npc cpu) pay
          (isa.avm1:avm1-cb cpu) pay
          (isa.avm1:avm1-cend cpu) (+ pay len)
          (isa.avm1:avm1-cp cpu) 0
          (isa.avm1:avm1-cplen cpu) 0
          (isa.avm1:avm1-exc cpu) 0
          (isa.avm1:avm1-xarg cpu) 0
          (isa.avm1:avm1-scope cpu)
          (if (< mid +mv-max+) (aref *mv-obj* mid) 0)
          (isa.avm1:avm1-halt cpu) isa.avm1:+halt-run+)
    (let ((k 0))
      (declare (type u32 k))
      (loop
        (when (/= (isa.avm1:avm1-exc cpu) 0)
          (unless (= (rt-handle-avm1 cpu) 1) (return)))
        (when (/= (isa.avm1:avm1-halt cpu) isa.avm1:+halt-run+) (return))
        ;; a script that never ends is named, as Flash's own timeout is
        (when (>= k #x1E8480)
          (stop +rt-budget+ 0)
          (return))
        (let ((n (isa.avm1:avm1-run cpu 1000000)))
          (declare (type u32 n))
          (setq k (+ k n))
          (when (= n 0) (return))))
      (setq *mv-insns* (+ *mv-insns* k)))
    (setf (isa.avm1:avm1-scope cpu) oldscope)
    (setq *mv-cur-movie* old
          *mv-cur-dict* old-dict))
  nil)

(defun mv-prime (mid)
  "apply the first frame display tags of newly attached sprite MID and mark it fresh"
  (declare (type u16 mid))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (= (aref *mv-start* mid) 0))
    (return-from mv-prime nil))
  (let ((old-dict *mv-cur-dict*))
    (declare (type u32 old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (let ((p (aref *mv-start* mid))
          (end (aref *mv-end* mid))
          (done 0))
      (declare (type u32 p end done))
    (loop while (and (= done 0) (< p end)) do
      (let* ((cl (le16 p))
             (tt (ash cl -6))
             (tl (logand cl #x3F))
             (hdr 2))
        (declare (type u32 cl tt tl hdr))
        (when (= tl #x3F)
          (setq tl (le32 (+ p 2)) hdr 6))
        (let ((pay (+ p hdr)))
          (declare (type u32 pay))
          (setq p (+ pay tl))
          (cond
            ((= tt swf-tag-end) (setq done 1))
            ((= tt swf-tag-show-frame)
             (setf (aref *mv-frame* mid) 1
                   (aref *mv-cursor* mid) p
                   (aref *mv-fresh* mid) 1)
             (setq done 1))
            ((= tt swf-tag-place-object2) (mv-place2 mid pay tl))
            ((= tt swf-tag-place-object3) (mv-place3 mid pay tl))
            ((= tt swf-tag-place-object) (mv-place1 mid pay tl))
            ((= tt swf-tag-remove-object) (mv-remove1 mid pay tl p end))
            ((= tt swf-tag-remove-object2) (mv-remove2 mid pay tl p end))
            ((= tt swf-tag-define-sprite)
             (when (>= tl 4) (dict-add (le16 pay) tt pay tl)))
            ((/= (mv-define-tag-p tt) 0)
             (when (>= tl 2) (dict-add (le16 pay) tt pay tl)))
            (t nil))))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun movie-step (mid level)
  "run the tags of MID up to its next ShowFrame, then one frame of each child -> 1, or 0"
  (declare (type u16 mid level))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0) (> level 32))
    (return-from movie-step 0))
  (let ((old-dict *mv-cur-dict*))
    (declare (type u32 old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
  (when (> mid 0) (hle-movie-clip-tick mid))
  (when (or (= (aref *mv-playing* mid) 1) (= (aref *mv-frame* mid) 0))
   (let ((done 0) (passes 0))
    (declare (type u32 done passes))
    (setq *fa-n* 0)
    (when (= (aref *mv-start* mid) 0)
      (setq done 1))
    (loop while (= done 0) do
      (let ((cur (aref *mv-cursor* mid)))
        (declare (type u32 cur))
        (when (>= cur (aref *mv-end* mid))
          (if (<= (aref *mv-total* mid) 1)
              ;; a single-frame movie holds its frame; its frame action
              ;; runs once until a script moves the playhead again
              (setq done 1)
              (progn
                (setq passes (+ passes 1))
                ;; a stream with no ShowFrame must not loop forever
                (when (> passes 2)
                  (setf (aref *mv-playing* mid) 0)
                  (setq done 1))
                (setf (aref *mv-cursor* mid) (aref *mv-start* mid)
                      (aref *mv-frame* mid) 0)
                (mv-rewind mid 1)
                (setq cur (aref *mv-start* mid)))))
        (when (= done 0)
          (let* ((cl (le16 cur))
                 (tt (ash cl -6))
                 (tl (logand cl #x3F))
                 (hdr 2))
          (declare (type u32 cl tt tl hdr))
          (when (= tl #x3F)
            (setq tl (le32 (+ cur 2)) hdr 6))
          (let ((pay (+ cur hdr)))
            (declare (type u32 pay))
            (setf (aref *mv-cursor* mid) (+ pay tl))
            (cond
              ((= tt swf-tag-end)
               (mv-flush-actions mid)
               (if (<= (aref *mv-total* mid) 1)
                   (progn
                     (setf (aref *mv-cursor* mid) (aref *mv-end* mid))
                     (setq done 1))
                   (progn
                     (setq passes (+ passes 1))
                     (when (> passes 2)
                       (setf (aref *mv-playing* mid) 0)
                       (setq done 1))
                     (setf (aref *mv-cursor* mid) (aref *mv-start* mid)
                           (aref *mv-frame* mid) 0)
                     (mv-rewind mid 1))))
              ((= tt swf-tag-show-frame)
               (setf (aref *mv-frame* mid) (wrap 16 (+ 1 (aref *mv-frame* mid))))
               (mv-frame-applied mid)
               (mv-prime-dl mid 0)
               (hle-movie-frame *rt-avm1* mid)
               (setq *mv-goto-pending* 0)
               (mv-flush-actions mid)
               ;; ActionGotoFrame (mv-goto) queues the target frame without
               ;; running it; mv-goto-now already applied the target frame
               ;; synchronously, so do not advance to target+1 in this tick.
               (unless (and (= *rt-stop* +rt-ok+)
                            (= (aref *mv-playing* mid) 1)
                            (= *mv-goto-pending* 1))
                 (setq done 1)))
              ((= (mv-display-tag mid tt pay tl (aref *mv-cursor* mid) (aref *mv-end* mid)) 1) nil)
              ((= tt swf-tag-do-action) (mv-frame-action pay tl))
              ((= tt swf-tag-start-sound) (sound-start-tag pay tl))
              ((= tt swf-tag-do-init-action)
               (when (> tl 2) (mv-action mid (+ pay 2) (- tl 2))))
              ((= tt swf-tag-define-sprite)
               (when (>= tl 4) (dict-add (le16 pay) tt pay tl)))
              ((/= (mv-define-tag-p tt) 0)
               (when (>= tl 2) (dict-add (le16 pay) tt pay tl)))
              (t nil)))))))))
  ;; each child runs one frame of its own
  (let ((n (aref *mv-count* mid))
        (i 0))
    (declare (type u16 n) (type u32 i))
    (loop (when (>= i n) (return))
          (let ((child (aref *dl* (+ (dl-base mid) (* i +dl-size+) +dl-child+))))
            (declare (type u32 child))
            (when (and (/= child +mv-none+) (< child +mv-max+))
              (if (= (aref *mv-fresh* (wrap 16 child)) 1)
                  (setf (aref *mv-fresh* (wrap 16 child)) 0)
                  (movie-step (wrap 16 child) (+ level 1)))))
          (setq i (+ i 1))))
    (setq *mv-cur-dict* old-dict))
  1)

(defun mv-frame-start (mid want)
  "the first tag after the first WANT frames of MID"
  (declare (type u16 mid want))
  (let ((p (aref *mv-start* mid)) (end (aref *mv-end* mid)) (seen 0))
    (declare (type u32 p end seen))
    (loop while (and (< seen want) (< p end)) do
      (let* ((cl (le16 p)) (tt (ash cl -6)) (tl (logand cl #x3F)) (hdr 2))
        (declare (type u32 cl tt tl hdr))
        (when (= tl #x3F) (setq tl (le32 (+ p 2)) hdr 6))
        (when (= tt swf-tag-end) (return-from mv-frame-start (aref *mv-start* mid)))
        (when (= tt swf-tag-show-frame) (setq seen (+ seen 1)))
        (setq p (+ p hdr tl))))
    (if (< seen want) (aref *mv-start* mid) p)))

(defun mv-goto (mid target play)
  "move MID's playhead to frame TARGET (1-based), playing if PLAY is 1. The display list becomes
   that of the frame before it, and the next step applies TARGET itself."
  (declare (type u16 mid target play))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)) (return-from mv-goto nil))
  (when (= (aref *mv-start* mid) 0)
    (setf (aref *mv-cursor* mid) 0
          (aref *mv-frame* mid) 1
          (aref *mv-playing* mid) play)
    (return-from mv-goto nil))
  (let ((total (aref *mv-total* mid)) (now (aref *mv-frame* mid)) (want 0))
    (declare (type u16 total now want))
    (when (< total 1) (return-from mv-goto nil))
    (when (< target 1) (setq target 1))
    (when (> target total) (setq target total))
    (setq want (wrap 16 (- target 1)))
    (setf (aref *mv-playing* mid) play)
    (let ((to (mv-frame-start mid want)) (old-dict *mv-cur-dict*))
      (declare (type u32 to old-dict))
      (setq *mv-cur-dict* (aref *mv-dict* mid))
      (cond
        ((> target now)
         (when (> want now) (mv-replay mid (mv-frame-start mid now) want 1)))
        (t
         (mv-rewind mid target)
         (when (< target now)
           (setf (aref *mv-frame* mid) 0)
           (mv-replay mid (aref *mv-start* mid) want 1))))
      (setf (aref *mv-cursor* mid) to
            (aref *mv-frame* mid) want)
      (setq *mv-goto-pending* 1)
      (hle-movie-frame *rt-avm1* mid)
      (setq *mv-cur-dict* old-dict)))
  nil)

(defun mv-run-frame-actions (mid target)
  "run the DoAction tags of 1-based frame TARGET of MID in order"
  (declare (type u16 mid target))
  (when (and (= *rt-vm* +vm-avm1+) (>= target 1))
    (let ((p (mv-frame-start mid (wrap 16 (- target 1))))
          (end (aref *mv-end* mid)) (done 0))
      (declare (type u32 p end done))
      (loop while (and (= done 0) (< p end) (= *rt-stop* +rt-ok+)
                       (= (aref *mv-frame* mid) target)) do
        (let* ((cl (le16 p)) (tt (ash cl -6)) (tl (logand cl #x3F)) (hdr 2) (pay 0))
          (declare (type u32 cl tt tl hdr pay))
          (when (= tl #x3F) (setq tl (le32 (+ p 2)) hdr 6))
          (setq pay (+ p hdr) p (+ pay tl))
          (cond
            ((or (= tt swf-tag-show-frame) (= tt swf-tag-end))
             (setq done 1))
            ((and (= tt swf-tag-do-action) (> tl 0))
             (hle-avm1-run-block mid pay tl)))))))
  nil)

(defun mv-prime-dl (mid depth)
  "apply frame 1 display tags of newly placed child clips (frame 0) of MID up to DEPTH levels,
   keeping frame, cursor, and fresh state so actions and clip events run in normal order"
  (declare (type u16 mid depth))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0) (>= depth 8))
    (return-from mv-prime-dl nil))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid))
        (old-dict *mv-cur-dict*))
    (declare (type u16 n) (type u32 base old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (dotimes (i n)
      (let ((child (aref *dl* (+ base (* i +dl-size+) +dl-child+))))
        (declare (type u32 child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (let ((cm (wrap 16 child)))
            (declare (type u16 cm))
            (when (and (= (aref *mv-frame* cm) 0) (= (aref *mv-count* cm) 0))
              (let ((old-f (aref *mv-frame* cm))
                    (old-cur (aref *mv-cursor* cm))
                    (old-fr (aref *mv-fresh* cm)))
                (declare (type u16 old-f) (type u32 old-cur) (type u8 old-fr))
                (mv-prime cm)
                (mv-prime-dl cm (wrap 16 (+ depth 1)))
                (setf (aref *mv-frame* cm) old-f
                      (aref *mv-cursor* cm) old-cur
                      (aref *mv-fresh* cm) old-fr)))))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun mv-prime-children (mid depth)
  "prime any newly placed child clips (frame 0) of MID up to DEPTH levels, running frame 1 actions"
  (declare (type u16 mid depth))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0) (>= depth 8))
    (return-from mv-prime-children nil))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid))
        (old-dict *mv-cur-dict*))
    (declare (type u16 n) (type u32 base old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (dotimes (i n)
      (let ((child (aref *dl* (+ base (* i +dl-size+) +dl-child+))))
        (declare (type u32 child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (let ((cm (wrap 16 child)))
            (declare (type u16 cm))
            (when (= (aref *mv-frame* cm) 0)
              (mv-prime cm)
              (mv-prime-children cm (wrap 16 (+ depth 1)))
              (mv-run-frame-actions cm 1))))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun mv-goto-now (mid target play)
  "seek MID to 1-based TARGET, apply its display list and actions synchronously, and set playing to PLAY"
  (declare (type u16 mid target play))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)) (return-from mv-goto-now nil))
  (when (= (aref *mv-start* mid) 0)
    (setf (aref *mv-cursor* mid) 0
          (aref *mv-frame* mid) 1
          (aref *mv-playing* mid) play)
    (return-from mv-goto-now nil))
  (let ((total (aref *mv-total* mid)) (now (aref *mv-frame* mid)))
    (declare (type u16 total now))
    (when (< total 1) (return-from mv-goto-now nil))
    (when (< target 1) (setq target 1))
    (when (> target total) (setq target total))
    (setf (aref *mv-playing* mid) play)
    (when (= target now)
      (return-from mv-goto-now nil))
    (let ((to (mv-frame-start mid target)) (old-dict *mv-cur-dict*))
      (declare (type u32 to old-dict))
      (setq *mv-cur-dict* (aref *mv-dict* mid))
      (cond
        ((> target now)
         (mv-replay mid (mv-frame-start mid now) target 0))
        ((< target now)
         (mv-rewind mid target)
         (setf (aref *mv-frame* mid) 0)
         (mv-replay mid (aref *mv-start* mid) target 0)))
      (setf (aref *mv-cursor* mid) to
            (aref *mv-frame* mid) target)
      (setq *mv-goto-pending* 0)
      (mv-prime-children mid 0)
      (hle-movie-frame *rt-avm1* mid)
      (mv-run-frame-actions mid target)
      (setq *mv-cur-dict* old-dict)))
  nil)

(defun mv-goto-stop (mid target)
  "seek MID to 1-based TARGET, apply its display list tags without re-entering movie-step, and stop"
  (declare (type u16 mid target))
  (mv-goto-now mid target 0))

(defun mv-show-frame (mid target play)
  "seek MID to 1-based TARGET, apply its frame tags and leave it stopped or playing"
  (declare (type u16 mid target) (type u8 play))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (< (aref *mv-total* mid) 1))
    (return-from mv-show-frame nil))
  ;; a jump to the frame that shows changes no display list [RUFFLE]
  (when (= target (aref *mv-frame* mid))
    (setf (aref *mv-playing* mid) play)
    (return-from mv-show-frame nil))
  (setf (aref *mv-playing* mid) 1)
  (mv-goto mid target 1)
  (movie-step mid 0)
  (setf (aref *mv-playing* mid) play)
  nil)

(defparameter *mv-label-ea* 0)
(defparameter *mv-label-len* 0)

(defun mv-movie-label (mid want exact)
  "find the frame label of 1-based frame WANT, or the latest one up to WANT
   when EXACT is 0; sets *MV-LABEL-EA* and *MV-LABEL-LEN* -> 1 or 0"
  (declare (type u16 mid want) (type u8 exact))
  (setq *mv-label-ea* 0 *mv-label-len* 0)
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (= (aref *mv-start* mid) 0))
    (return-from mv-movie-label 0))
  (let ((p (aref *mv-start* mid))
        (end (aref *mv-end* mid))
        (frame 1)
        (found 0)
        (done 0))
    (declare (type u32 p end frame) (type u8 found done))
    (loop while (and (= done 0) (< p end)) do
      (let* ((cl (le16 p))
             (tt (ash cl -6))
             (tl (logand cl #x3F))
             (hdr 2))
        (declare (type u32 cl tt tl hdr))
        (when (= tl #x3F)
          (setq tl (le32 (+ p 2)) hdr 6))
        (let ((pay (+ p hdr)))
          (declare (type u32 pay))
          (cond
            ((= tt swf-tag-end) (setq done 1))
            ((= tt swf-tag-show-frame)
             (setq frame (+ frame 1))
             (when (> frame want) (setq done 1)))
            ((= tt swf-tag-frame-label)
             (let ((n 0))
               (declare (type u32 n))
               (loop while (and (< n tl) (/= (mem-read 8 (+ pay n)) 0)) do
                 (setq n (+ n 1)))
               (when (and (> n 0)
                          (if (= exact 1) (= frame want) (<= frame want)))
                 (setq *mv-label-ea* pay *mv-label-len* n found 1)))
             nil)
            (t nil))
          (setq p (+ pay tl)))))
    found))

(defun flash-stage-size ()
  "the stage size of the loaded SWF into *FLASH-STAGE-W* and *FLASH-STAGE-H*"
  (setq *flash-stage-w* (wrap 32 (floor (- (sext 32 (mem-read 32 (+ +rt-swfix+ swf-ix-xmax)))
                                          (sext 32 (mem-read 32 (+ +rt-swfix+ swf-ix-xmin))))
                                      20))
        *flash-stage-h* (wrap 32 (floor (- (sext 32 (mem-read 32 (+ +rt-swfix+ swf-ix-ymax)))
                                          (sext 32 (mem-read 32 (+ +rt-swfix+ swf-ix-ymin))))
                                      20)))
  1)

(defparameter *mv-fb-alloc-p* 1)

(defun movie-reset ()
  "clear the dictionary and display lists, and start the root movie"
  (setq *ch-count* 0 *mv-overflow* 0 *mv-insns* 0 *mv-cur-dict* 0)
  (video-reset)
  ;; the glyph scratch lives in the guest heap that the VM reset reuses
  (setq *fg-buf* 0)
  (dotimes (i +mv-max+)
    (setf (aref *mv-cxform-on* i) 0
          (aref *mv-sync-on* i) 0))
  (dotimes (i +mv-level-max+) (setf (aref *mv-level-mid* i) #xFFFF))
  (setf (aref *mv-level-mid* 0) 0)
  (dotimes (i (* +mv-dict-max+ 65536)) (setf (aref *ch-slot* i) 0))
  (dotimes (i +ch-max+) (setf (aref *ch-data* i) 0 (aref *ch-dict* i) 0))
  (dotimes (i +mv-dict-max+)
    (setf (aref *ld-body* i) 0 (aref *ld-raw-len* i) 0 (aref *ld-blen* i) 0
          (aref *ld-ix* i) 0 (aref *ld-frames* i) 0 (aref *ld-ver* i) 0
          (aref *ld-fps* i) 0 (aref *ld-bg* i) 0 (aref *ld-has-bg* i) 0
          (aref *ld-exp-n* i) 0 (aref *ld-jt-len* i) 0))
  (dotimes (i +mv-max+)
    (setf (aref *mv-used* i) 0 (aref *mv-playing* i) 0 (aref *mv-count* i) 0
          (aref *hle-fs-last-clip* i) 0
          (aref *mv-dict* i) 0 (aref *mv-dict-own* i) 0
          (aref *mv-pic* i) 0 (aref *mv-pic-w* i) 0 (aref *mv-pic-h* i) 0
          (aref *mv-act-ea* i) 0 (aref *mv-act-len* i) 0
          (aref *mv-act-state* i) 0))
  (draw-reset-all)
  (btn-spr-clear-all)
  (movie-mask-reset)
  (setq *flash-bg* (if (= (mem-read 32 (+ +rt-swfix+ swf-ix-has-bg)) 1)
                       (mem-read 32 (+ +rt-swfix+ swf-ix-bg))
                       #xFFFFFF))
  (let* ((body (mem-read 32 (+ +rt-swfix+ swf-ix-body)))
         (blen (mem-read 32 (+ +rt-swfix+ swf-ix-blen)))
         (frames (mem-read 32 (+ +rt-swfix+ swf-ix-frames)))
         (nbits (ash (mem-read 8 body) -3))
         (hdr (ash (+ 5 (* 4 nbits) 7) -3)))
    (declare (type u32 body blen frames nbits hdr))
    (flash-stage-size)
    ;; the root picture, for a run that draws it
    (when (>= *fmt-verbose* 1)
      (host-write-string "flash: stage ") (host-write-udec *flash-stage-w*)
      (host-write-string "x") (host-write-udec *flash-stage-h*)
      (host-write-string " frames ") (host-write-udec frames)
      (host-newline))
    (when (and (= *mv-fb-alloc-p* 1)
               (> *flash-stage-w* 0) (> *flash-stage-h* 0))
      (fb-alloc *flash-stage-w* *flash-stage-h*))
    (mov-scan (+ body hdr 4) (+ body blen) 0 0)
    (setf (aref *mv-used* 0) 1
          (aref *mv-parent* 0) +mv-none+
          (aref *mv-depth* 0) 0
          (aref *mv-char* 0) 0
          (aref *mv-start* 0) (+ body hdr 4)
          (aref *mv-cursor* 0) (+ body hdr 4)
          (aref *mv-end* 0) (+ body blen)
          (aref *mv-frame* 0) 0
          (aref *mv-total* 0) (wrap 16 frames)
          (aref *mv-playing* 0) 1
          (aref *mv-obj* 0) 0
          (aref *mv-seq* 0) 1)
    (setq *mv-seq-next* 2)
    (mv-clear 0))
  nil)

(defun mv-unload-contents (mid)
  "remove the loaded or placed content of movie MID, keeping the clip itself"
  (declare (type u16 mid))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0))
    (return-from mv-unload-contents nil))
  (hle-avm1-fire-unload-tree mid)
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid)))
    (declare (type u16 n) (type u32 base))
    (dotimes (i n)
      (let ((child (aref *dl* (+ base (* i +dl-size+) +dl-child+))))
        (declare (type u32 child))
        (when (and (/= child +mv-none+) (< child +mv-max+))
          (mv-free (wrap 16 child)))
        (dl-obj-free (+ base (* i +dl-size+)) 0))))
  (mv-clear mid)
  (draw-clear mid)
  (mv-dict-release mid)
  (let ((par (aref *mv-parent* mid)))
    (declare (type u16 par))
    (setf (aref *mv-dict* mid)
          (if (and (/= mid 0) (/= par +mv-none+) (< par +mv-max+)
                   (= (aref *mv-used* par) 1))
              (aref *mv-dict* par)
              0)))
  (setf (aref *mv-pic* mid) 0
        (aref *mv-pic-w* mid) 0
        (aref *mv-pic-h* mid) 0
        (aref *mv-start* mid) 0
        (aref *mv-cursor* mid) 0
        (aref *mv-end* mid) 0
        (aref *mv-frame* mid) 0
        (aref *mv-total* mid) 1
        (aref *mv-playing* mid) 0
        (aref *hle-fs-last-clip* mid) 0)
  nil)

(defun mv-load-slot-alloc ()
  "a free loaded-movie dictionary slot, or 0"
  (let ((res 1))
    (declare (type u32 res))
    (loop while (and (< res +mv-dict-max+) (/= (aref *ld-body* res) 0)) do
      (setq res (+ res 1)))
    (if (< res +mv-dict-max+) res 0)))

(defun mv-load-exports (slot ix)
  "record ExportAssets names for loaded dictionary SLOT from SWF index IX -> nil"
  (declare (type u32 slot ix))
  (when (or (<= slot 0) (>= slot +mv-dict-max+) (= ix 0))
    (return-from mv-load-exports nil))
  (let ((base (* slot +ld-exp-max+))
        (n 0)
        (tags (mem-read 32 (+ ix swf-ix-tags)))
        (nt (mem-read 32 (+ ix swf-ix-ntags))))
    (declare (type u32 base n tags nt))
    (dotimes (k nt)
      (let ((rec (+ tags (* k swf-tag-size))))
        (declare (type u32 rec))
        (when (= (mem-read 32 (+ rec swf-t-type)) 56)
          (let ((pay (mem-read 32 (+ rec swf-t-ea)))
                (tlen (mem-read 32 (+ rec swf-t-len))))
            (declare (type u32 pay tlen))
            (when (>= tlen 2)
              (let ((cnt (le16 pay))
                    (p (+ pay 2))
                    (left (- tlen 2)))
                (declare (type u32 cnt p left))
                (dotimes (j cnt)
                  (when (< left 2) (return))
                  (let ((cid (le16 p)))
                    (declare (type u16 cid))
                    (setq p (+ p 2) left (- left 2))
                    (let ((nl (cstr-len p left)))
                      (declare (type u32 nl))
                      (when (> nl left) (return))
                      (when (< n +ld-exp-max+)
                        (let ((idx (+ base n)))
                          (declare (type u32 idx))
                          (setf (aref *ld-exp-cid* idx) cid
                                (aref *ld-exp-ea* idx) p
                                (aref *ld-exp-len* idx) nl)
                          (setq n (+ n 1))))
                      (when (>= nl left) (return))
                      (setq p (+ p nl 1) left (- left nl 1)))))))))))
    (setf (aref *ld-exp-n* slot) n))
  nil)

(defun mv-body-start (ix)
  "the address of the first tag of the SWF index IX, after the stage size, the rate and the count"
  (declare (type u32 ix))
  (let ((body (mem-read 32 (+ ix swf-ix-body))))
    (declare (type u32 body))
    (wrap 32 (+ body (ash (+ 5 (* 4 (ash (mem-read 8 body) -3)) 7) -3) 4))))

(defun mv-dict-fill (slot ix rawlen)
  "make the dictionary SLOT that of the SWF index IX, whose file has RAWLEN bytes -> 1, or 0"
  (declare (type u32 slot ix rawlen))
  (let ((body (mem-read 32 (+ ix swf-ix-body))) (blen (mem-read 32 (+ ix swf-ix-blen))))
    (declare (type u32 body blen))
    (when (or (= slot 0) (= body 0) (> (mv-body-start ix) (+ body blen))) (return-from mv-dict-fill 0))
    (dotimes (id 65536) (setf (aref *ch-slot* (+ (* slot 65536) id)) 0))
    (setf (aref *ld-jt-len* slot) 0
          (aref *ld-body* slot) body
          (aref *ld-raw-len* slot) rawlen
          (aref *ld-blen* slot) blen
          (aref *ld-ix* slot) ix
          (aref *ld-frames* slot) (mem-read 32 (+ ix swf-ix-frames))
          (aref *ld-ver* slot) (mem-read 32 (+ ix swf-ix-ver))
          (aref *ld-fps* slot) (mem-read 32 (+ ix swf-ix-fps))
          (aref *ld-bg* slot) (mem-read 32 (+ ix swf-ix-bg))
          (aref *ld-has-bg* slot) (mem-read 32 (+ ix swf-ix-has-bg)))
    (mov-scan (mv-body-start ix) (wrap 32 (+ body blen)) 0 slot)
    1))

(defun mv-dict-start (mid slot)
  "movie MID plays the timeline of the SWF of dictionary SLOT from its start"
  (declare (type u16 mid) (type u32 slot))
  (let ((start (mv-body-start (aref *ld-ix* slot))))
    (declare (type u32 start))
    (setf (aref *mv-dict* mid) (wrap 8 slot)
          (aref *mv-start* mid) start
          (aref *mv-cursor* mid) start
          (aref *mv-end* mid) (wrap 32 (+ (aref *ld-body* slot) (aref *ld-blen* slot)))
          (aref *mv-frame* mid) 0
          (aref *mv-total* mid) (wrap 16 (aref *ld-frames* slot))
          (aref *mv-playing* mid) 1
          (aref *hle-fs-last-clip* mid) 0))
  nil)

(defun mv-load-install (mid raw rawlen)
  "parse the SWF at RAW/RAWLEN into dictionary slot and attach its timeline to MID
   -> 1 when installed, or 0 when refused"
  (declare (type u16 mid) (type u32 raw rawlen))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (< rawlen 8) (> rawlen +mv-load-raw-max+))
    (return-from mv-load-install 0))
  (let ((b0 (mem-read 8 raw))
        (b1 (mem-read 8 (+ raw 1)))
        (b2 (mem-read 8 (+ raw 2)))
        (flen (le32 (+ raw 4))))
    (declare (type u32 b0 b1 b2 flen))
    (when (or (/= b1 87) (/= b2 83)
              (not (or (= b0 70) (= b0 67) (= b0 90)))
              (< flen 8) (> flen +mv-load-body-max+))
      (return-from mv-load-install 0))
    (let* ((ixroom (wrap 32 (+ swf-ix-size
                               (* swf-tag-size (+ 1 (floor rawlen 4))))))
           (dst-room (if (or (= b0 67) (= b0 90))
                         (wrap 32 (if (> flen 8) (- flen 8) 1))
                         8))
           (ix (isa.avm1:avm1-alloc *rt-avm1* ixroom))
           (dst (isa.avm1:avm1-alloc *rt-avm1* dst-room)))
      (declare (type u32 ixroom dst-room ix dst))
      (when (or (= ix 0) (= dst 0))
        (return-from mv-load-install 0))
      (let ((rc (lib:swf-parse raw rawlen dst dst-room ix ixroom)))
        (declare (type s32 rc))
        (when (or (/= rc fmt-ok)
                  (> (mem-read 32 (+ ix swf-ix-abc-cnt)) 0))
          (return-from mv-load-install 0)))
      (mv-unload-contents mid)
      (let ((slot (mv-load-slot-alloc)))
        (declare (type u32 slot))
        (when (= (mv-dict-fill slot ix rawlen) 0) (return-from mv-load-install 0))
        (mv-dict-start mid slot)
        (setf (aref *mv-dict-own* mid) (wrap 8 slot)
              (aref *mv-act-state* mid) 0)
        (mv-load-exports (wrap 32 slot) ix)
        (when (and (= mid 0) (= (mem-read 32 (+ ix swf-ix-has-bg)) 1))
          (setq *flash-bg* (mem-read 32 (+ ix swf-ix-bg))))
        1))))

(defun mv-load-install-image (mid pic w h)
  "attach the decoded W x H picture PIC to movie MID without a timeline -> 1 or 0"
  (declare (type u16 mid) (type u32 pic w h))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (= pic 0) (= w 0) (= h 0))
    (return-from mv-load-install-image 0))
  (mv-unload-contents mid)
  (setf (aref *mv-pic* mid) pic
        (aref *mv-pic-w* mid) w
        (aref *mv-pic-h* mid) h
        (aref *mv-act-state* mid) 0)
  1)

(defun movie-heap-check ()
  "warn once when AVM1 heap usage passes 75% or 90% of its ceiling"
  (let* ((cap (- +rt-heap-end+ +rt-heap+))
         (used (- (isa.avm1:avm1-heap *rt-avm1*) +rt-heap+)))
    (declare (type u32 cap used))
    (when (and (= (logand *rt-heap-warn* 1) 0) (>= used (* 3 (ash cap -2))))
      (setq *rt-heap-warn* (logior *rt-heap-warn* 1))
      (host-write-string "flash: warning: AVM1 heap at ")
      (host-write-udec (ash used -20))
      (host-write-string " / ")
      (host-write-udec (ash cap -20))
      (host-write-string " MiB (75%)")
      (host-newline))
    (when (and (= (logand *rt-heap-warn* 2) 0) (>= used (* 9 (floor cap 10))))
      (setq *rt-heap-warn* (logior *rt-heap-warn* 2))
      (host-write-string "flash: warning: AVM1 heap at ")
      (host-write-udec (ash used -20))
      (host-write-string " / ")
      (host-write-udec (ash cap -20))
      (host-write-string " MiB (90%)")
      (host-newline)))
  nil)

(defun movie-run ()
  "one frame of the root movie and each AVM1 level -> 1, or 0 when it does not run"
  (audio-frame (movie-dict-fps))
  (if (= *rt-vm* +vm-avm1+)
      (progn
        (hle-movie-pre *rt-avm1*)
        (let ((r 0) (level 0))
          (declare (type u32 r level))
          (loop while (< level +mv-level-max+) do
            (let ((m (mv-level-get level)))
              (declare (type u16 m))
              (when (/= m +mv-none+)
                (let ((rr (movie-step m 0)))
                  (declare (type u32 rr))
                  (when (/= rr 0) (setq r 1)))))
            (setq level (+ level 1)))
          (hle-movie-tick *rt-avm1*)
          (btn-spr-step-all)
          (movie-heap-check)
          r))
      (let ((r (movie-step 0 0)))
        (btn-spr-step-all)
        (when (= *rt-vm* +vm-avm2+)
          (hle-avm2-loose-step)
          (hle-avm2-loader-tick))
        r)))

;;; ---- buttons -----------------------------------------------------------
;;; A button character [SWF19] holds button records (state flags, a character,
;;; a matrix, a cxform) and, for DefineButton2, conditional actions. The
;;; pointer comes from the presenter or a test, and a state change runs the
;;; matching action list. State records holding a DefineSprite allocate a child
;;; movie slot that starts on frame 1 when entered and resets on state change.

(defconstant +btn-spr-max+ 64)
(defparameter *btn-spr-ent* (make-array +btn-spr-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *btn-spr-st* (make-array +btn-spr-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *btn-spr-rec* (make-array +btn-spr-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *btn-spr-mid* (make-array +btn-spr-max+ :element-type '(unsigned-byte 16) :initial-element #xFFFF))
(defparameter *btn-draw-ent* 0)
(declaim (type u32 *btn-draw-ent*))

(defun btn-spr-clear-all ()
  "forget all active button-state sprite instances"
  (dotimes (i +btn-spr-max+)
    (setf (aref *btn-spr-ent* i) 0
          (aref *btn-spr-st* i) 0
          (aref *btn-spr-rec* i) 0
          (aref *btn-spr-mid* i) +mv-none+))
  (setq *btn-draw-ent* 0)
  nil)

(defun btn-spr-free-ent (e)
  "release all button-state sprites belonging to display entry E"
  (declare (type u32 e))
  (dotimes (i +btn-spr-max+)
    (when (= (aref *btn-spr-ent* i) e)
      (let ((smid (aref *btn-spr-mid* i)))
        (declare (type u16 smid))
        (when (and (/= smid +mv-none+) (< smid +mv-max+)
                   (= (aref *mv-used* smid) 1))
          (mv-free smid)))
      (setf (aref *btn-spr-ent* i) 0
            (aref *btn-spr-mid* i) +mv-none+)))
  nil)

(defun btn-spr-ensure (parent e st rec cid)
  "find or create the child movie for button entry E, state ST, record REC, sprite CID"
  (declare (type u16 parent cid) (type u32 e rec) (type u8 st))
  (when (= e 0) (return-from btn-spr-ensure +mv-none+))
  (let ((free #xFFFFFFFF))
    (declare (type u32 free))
    (dotimes (i +btn-spr-max+)
      (let ((ei (aref *btn-spr-ent* i)))
        (declare (type u32 ei))
        (cond ((= ei 0)
               (when (= free #xFFFFFFFF) (setq free i)))
              ((and (= ei e)
                    (= (aref *btn-spr-st* i) st)
                    (= (aref *btn-spr-rec* i) (wrap 8 rec)))
               (let ((smid (aref *btn-spr-mid* i)))
                 (declare (type u16 smid))
                 (if (and (/= smid +mv-none+) (< smid +mv-max+)
                          (= (aref *mv-used* smid) 1)
                          (= (aref *mv-char* smid) cid))
                     (return-from btn-spr-ensure smid)
                     (setf (aref *btn-spr-ent* i) 0
                           (aref *btn-spr-mid* i) +mv-none+
                           free i)))))))
    (when (= free #xFFFFFFFF) (return-from btn-spr-ensure +mv-none+))
    (let ((s (dict-find cid)))
      (declare (type u32 s))
      (when (or (= s #xFFFFFFFF) (/= (aref *ch-type* s) swf-tag-define-sprite))
        (return-from btn-spr-ensure +mv-none+))
      (let* ((ea (aref *ch-ea* s))
             (len (aref *ch-len* s))
             (total (le16 (+ ea 2)))
             (smid (mv-alloc parent (wrap 16 rec) cid (+ ea 4) (+ ea len) (wrap 16 total))))
        (declare (type u32 ea len total) (type u16 smid))
        (when (= smid +mv-none+) (return-from btn-spr-ensure +mv-none+))
        (setf (aref *btn-spr-ent* free) e
              (aref *btn-spr-st* free) st
              (aref *btn-spr-rec* free) (wrap 8 rec)
              (aref *btn-spr-mid* free) smid)
        (movie-step smid 0)
        smid))))

(defun btn-spr-step-all ()
  "advance all active button-state sprites by one frame"
  (dotimes (i +btn-spr-max+)
    (let ((ei (aref *btn-spr-ent* i)))
      (declare (type u32 ei))
      (when (/= ei 0)
        (let ((smid (aref *btn-spr-mid* i)))
          (declare (type u16 smid))
          (if (and (/= smid +mv-none+) (< smid +mv-max+)
                   (= (aref *mv-used* smid) 1))
              (movie-step smid 0)
              (setf (aref *btn-spr-ent* i) 0
                    (aref *btn-spr-mid* i) +mv-none+))))))
  nil)

(defconstant +dl-scratch+ (* +mv-max+ +mv-dl-max+ +dl-size+))
(defconstant +btn-max+ 256)

(defparameter *ptr-x* 0)
(defparameter *ptr-seen* 0)             ; 1 once the mouse had a place
(defparameter *key-char* 0)             ; the character of the key that changes now, 0 for none
(defparameter *ptr-y* 0)
(defparameter *ptr-down* 0)

(defparameter *btn-n* 0)
(defparameter *btn-flags* (make-array +btn-max+ :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *btn-char* (make-array +btn-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *btn-mat* (make-array (* +btn-max+ 6) :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *btn-an* 0)
(defparameter *btn-cond* (make-array +btn-max+ :element-type '(unsigned-byte 16) :initial-element 0))
(defparameter *btn-aea* (make-array +btn-max+ :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *btn-alen* (make-array +btn-max+ :element-type '(unsigned-byte 32) :initial-element 0))

(defun button-parse (s)
  "read button character S into the *BTN-* arrays -> 1, or 0"
  (declare (type u32 s))
  (let ((ea (aref *ch-ea* s))
        (tt (aref *ch-type* s))
        (len (aref *ch-len* s)))
    (declare (type u32 ea len) (type u16 tt))
    (setq *btn-n* 0 *btn-an* 0)
    (when (< len 5) (return-from button-parse 0))
    (let ((p (if (= tt swf-tag-define-button2) (+ ea 5) (+ ea 2))))
      (declare (type u32 p))
      ;; the button records end at a zero flag
      (loop
        (let ((flags (mem-read 8 p)))
          (declare (type u32 flags))
          (setq p (+ p 1))
          (when (= flags 0) (return))
          (when (< *btn-n* +btn-max+)
            (let ((k *btn-n*))
              (declare (type u32 k))
              (setf (aref *btn-flags* k) flags
                    (aref *btn-char* k) (le16 p))
              (setq p (sh-mat-skip (+ p 4)))
              ;; the reader's scratch holds the record matrix: keep it
              (dotimes (j 6)
                (setf (aref *btn-mat* (+ (* k 6) j)) (aref *sf-mat* (+ +sf-mat-scratch+ j))))
              (when (= tt swf-tag-define-button2)
                (setq p (cx-parse p +dl-scratch+ 1)))
              (setq *btn-n* (+ k 1))))))
      ;; the conditional actions: length, condition, then the action bytes
      (when (= tt swf-tag-define-button2)
        (loop
          (when (>= (+ p 4) (+ ea len)) (return))
          (let ((blen (le16 p))
                (cond2 (le16 (+ p 2))))
            (declare (type u32 blen cond2))
            ;; a nonzero record size includes its four-byte header
            (when (and (/= blen 0) (< blen 4)) (return))
            (let* ((end (+ ea len))
                   (rem (if (>= end (+ p 4)) (- end (+ p 4)) 0))
                   (al (if (= blen 0)
                           rem
                           (let ((n (- blen 4)))
                             (declare (type u32 n))
                             (if (> n rem) rem n)))))
              (declare (type u32 end rem al))
              (when (and (> al 0) (< *btn-an* +btn-max+))
                (setf (aref *btn-cond* *btn-an*) cond2
                      (aref *btn-aea* *btn-an*) (+ p 4)
                      (aref *btn-alen* *btn-an*) al)
                (setq *btn-an* (+ *btn-an* 1))))
            (if (= blen 0) (return) (setq p (+ p blen)))))))
    1))

;;; ---- character bounds --------------------------------------------------
;;; The bounds of a character under the current matrix, for a hit test: a
;;; shape or text has its RECT, a bitmap its pixel size, and a sprite the
;;; union of its display list.

(defparameter *cb-any* 0)
(defparameter *cb-minx* 0)
(defparameter *cb-maxx* 0)
(defparameter *cb-miny* 0)
(defparameter *cb-maxy* 0)
(declaim (type u32 *cb-any*) (type s32 *cb-minx* *cb-maxx* *cb-miny* *cb-maxy*))

(defun cb-reset ()
  (setq *cb-any* 0 *cb-minx* 0 *cb-maxx* 0 *cb-miny* 0 *cb-maxy* 0))

(defun cb-add (x y)
  "take the point (X, Y), 16.16 pixels, into the union"
  (declare (type s32 x y))
  (if (= *cb-any* 0)
      (setq *cb-any* 1 *cb-minx* x *cb-maxx* x *cb-miny* y *cb-maxy* y)
      (progn (when (< x *cb-minx*) (setq *cb-minx* x))
             (when (> x *cb-maxx*) (setq *cb-maxx* x))
             (when (< y *cb-miny*) (setq *cb-miny* y))
             (when (> y *cb-maxy*) (setq *cb-maxy* y)))))

(defun cb-rect (x0 x1 y0 y1)
  "take the rectangle (X0, Y0)-(X1, Y1) in twips through the current matrix"
  (declare (type s32 x0 x1 y0 y1))
  (shape-pt x0 y0) (cb-add *pt-x* *pt-y*)
  (shape-pt x1 y0) (cb-add *pt-x* *pt-y*)
  (shape-pt x1 y1) (cb-add *pt-x* *pt-y*)
  (shape-pt x0 y1) (cb-add *pt-x* *pt-y*))

(defun char-bounds (cid)
  "take character CID's bounds through the current matrix into the union -> 1, or 0"
  (declare (type u16 cid))
  (let ((s (dict-find cid)))
    (declare (type u32 s))
    (when (>= s #xFFFFFFFF) (return-from char-bounds 0))
    (let ((tt (aref *ch-type* s))
          (ea (aref *ch-ea* s)))
      (declare (type u16 tt) (type u32 ea))
      (cond ((or (= tt swf-tag-define-shape) (= tt swf-tag-define-shape2)
                 (= tt swf-tag-define-shape3) (= tt swf-tag-define-shape4)
                 (= tt swf-tag-define-text) (= tt swf-tag-define-text2)
                 (= tt swf-tag-define-edit-text))
             ;; a shape's ShapeBounds and a text's TextBounds follow the id
             (let ((p (+ ea 2)))
               (declare (type u32 p))
               (let ((nb (logand (swf-read-sbits p 0 5) 31)))
                 (declare (type u32 nb))
                 (let ((x0 (sext 32 (swf-read-sbits p 5 nb)))
                       (x1 (sext 32 (swf-read-sbits p (+ 5 nb) nb)))
                       (y0 (sext 32 (swf-read-sbits p (+ 5 (* 2 nb)) nb)))
                       (y1 (sext 32 (swf-read-sbits p (+ 5 (* 3 nb)) nb))))
                   (declare (type s32 x0 x1 y0 y1))
                   (cb-rect x0 x1 y0 y1))))
             1)
            ((or (= tt swf-tag-define-morph-shape) (= tt swf-tag-define-morph-shape2))
             ;; StartBounds and EndBounds follow the id; interpolate by *MORPH-RATIO*
             (let* ((p0 (+ ea 2))
                    (nb0 (logand (swf-read-sbits p0 0 5) 31))
                    (rb0 (ash (+ 5 (* 4 nb0) 7) -3))
                    (sx0 (sext 32 (swf-read-sbits p0 5 nb0)))
                    (sx1 (sext 32 (swf-read-sbits p0 (+ 5 nb0) nb0)))
                    (sy0 (sext 32 (swf-read-sbits p0 (+ 5 (* 2 nb0)) nb0)))
                    (sy1 (sext 32 (swf-read-sbits p0 (+ 5 (* 3 nb0)) nb0))))
               (declare (type u32 p0 nb0 rb0) (type s32 sx0 sx1 sy0 sy1))
               (if (= *morph-ratio* 0)
                   (cb-rect sx0 sx1 sy0 sy1)
                   (let* ((p1 (+ p0 rb0))
                          (nb1 (logand (swf-read-sbits p1 0 5) 31))
                          (ex0 (sext 32 (swf-read-sbits p1 5 nb1)))
                          (ex1 (sext 32 (swf-read-sbits p1 (+ 5 nb1) nb1)))
                          (ey0 (sext 32 (swf-read-sbits p1 (+ 5 (* 2 nb1)) nb1)))
                          (ey1 (sext 32 (swf-read-sbits p1 (+ 5 (* 3 nb1)) nb1)))
                          (r *morph-ratio*))
                     (declare (type u32 p1 nb1 r) (type s32 ex0 ex1 ey0 ey1))
                     (cb-rect (morph-lerp sx0 ex0 r)
                              (morph-lerp sx1 ex1 r)
                              (morph-lerp sy0 ey0 r)
                              (morph-lerp sy1 ey1 r)))))
             1)
            ((= (bitmap-tag-p tt) 1)
             ;; a bitmap is its decoded pixel size, each pixel 20 twips
             (when (/= (bitmap-decode s) 0)
               (let ((w (sext 32 (aref *ch-w* s)))
                     (h (sext 32 (aref *ch-h* s))))
                 (declare (type s32 w h))
                 (cb-rect 0 (* w 20) 0 (* h 20)))
               1))
            (t 0)))))

(defun movie-of-char (cid)
  "the child movie of character CID in the root display list -> its number, or #XFFFF"
  (declare (type u16 cid))
  (let ((n (aref *mv-count* 0))
        (base (dl-base 0)))
    (declare (type u16 n) (type u32 base))
    (dotimes (i n #xFFFF)
      (let ((e (+ base (* i +dl-size+))))
        (declare (type u32 e))
        (when (= (aref *dl* (+ e +dl-char+)) cid)
          (return (aref *dl* (+ e +dl-child+))))))))

(defun movie-bounds (mid level)
  "take the bounds of the display list of MID under matrix LEVEL into the union"
  (declare (type u16 mid level))
  (when (or (>= mid +mv-max+) (> level (- +mx-levels+ 2)) (= (aref *mv-used* mid) 0))
    (return-from movie-bounds nil))
  (let ((old-dict *mv-cur-dict*))
    (declare (type u32 old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (let ((pw (aref *mv-pic-w* mid))
          (ph (aref *mv-pic-h* mid)))
      (declare (type u32 pw ph))
      (when (and (/= (aref *mv-pic* mid) 0) (> pw 0) (> ph 0))
        (setq *mx-base* (wrap 32 (* (sext 32 level) 6)))
        (cb-rect 0 (wrap 32 (* pw 20)) 0 (wrap 32 (* ph 20)))))
    (let ((n (aref *mv-count* mid))
          (base (dl-base mid)))
      (declare (type u16 n) (type u32 base))
      (dotimes (i n)
        (let* ((e (+ base (* i +dl-size+)))
               (child (aref *dl* (+ e +dl-child+)))
               (cid (aref *dl* (+ e +dl-char+)))
               (vis 0))
          (declare (type u32 e child cid vis))
          (when (= *rt-vm* +vm-avm1+)
            (hle-movie-sync *rt-avm1* mid e))
          (setq vis (aref *dl* (+ e +dl-visible+)))
          (when (or (/= vis 0) (= *rt-vm* +vm-avm1+))
            (mx-compose (wrap 32 (+ level 1)) (+ e +dl-mat+))
            (if (and (/= child +mv-none+) (< child +mv-max+))
                (movie-bounds (wrap 16 child) (wrap 16 (+ level 1)))
                (let ((old-mr *morph-ratio*))
                  (declare (type u32 old-mr))
                  (setq *mx-base* (wrap 32 (* (+ level 1) 6))
                        *morph-ratio* (aref *dl* (+ e +dl-ratio+)))
                  (char-bounds (wrap 16 cid))
                  (setq *morph-ratio* old-mr)))))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun button-record-hit-at (s k px py level)
  "the point (PX, PY), 16.16 pixels, inside record K's character bounds under matrix LEVEL -> 1, or 0"
  (declare (type u32 s k level) (type s32 px py))
  (when (>= (+ level 1) +mx-levels+) (return-from button-record-hit-at 0))
  (let ((cid (aref *btn-char* k))
        (rlvl (+ level 1)))
    (declare (type u16 cid) (type u32 rlvl))
    (mx-compose-vals rlvl
                     (sext 32 (aref *btn-mat* (* k 6)))
                     (sext 32 (aref *btn-mat* (+ (* k 6) 1)))
                     (sext 32 (aref *btn-mat* (+ (* k 6) 2)))
                     (sext 32 (aref *btn-mat* (+ (* k 6) 3)))
                     (sext 32 (aref *btn-mat* (+ (* k 6) 4)))
                     (sext 32 (aref *btn-mat* (+ (* k 6) 5))))
    (let ((old *mx-base*))
      (declare (type u32 old))
      (setq *mx-base* (* rlvl 6))
      (cb-reset)
      (let ((ch (movie-of-char cid)))
        (declare (type u32 ch))
        (if (< ch +mv-max+)
            (movie-bounds (wrap 16 ch) rlvl)
            (char-bounds cid)))
      (setq *mx-base* old)
      (if (and (= *cb-any* 1) (>= px *cb-minx*) (<= px *cb-maxx*)
               (>= py *cb-miny*) (<= py *cb-maxy*))
          1 0))))

(defun button-record-hit (s k px py)
  "the point (PX, PY), 16.16 pixels, inside record K's character bounds -> 1, or 0"
  (declare (type u32 s k) (type s32 px py))
  (button-record-hit-at s k px py 1))

(defun button-hit-at-pt (s e level px py)
  "the point (PX, PY), 16.16 pixels, over button S at display entry E under matrix LEVEL -> 1, or 0"
  (declare (type u32 s e level) (type s32 px py))
  (when (>= (+ level 2) +mx-levels+) (return-from button-hit-at-pt 0))
  (button-parse s)
  (mx-compose (+ level 1) (+ e +dl-mat+))
  (dotimes (k *btn-n* 0)
    (let ((flags (aref *btn-flags* k)))
      (declare (type u32 flags))
      (when (/= (logand flags 8) 0)
        (when (= (button-record-hit-at s k px py (+ level 1)) 1) (return 1))))))

(defun button-hit-at (s e level)
  "the pointer over button S at display entry E under matrix LEVEL -> 1, or 0"
  (declare (type u32 s e level))
  (button-hit-at-pt s e level (* *ptr-x* 65536) (* *ptr-y* 65536)))

(defun button-hit (s e)
  "the pointer over button S at display entry E -> 1, or 0"
  (declare (type u32 s e))
  (setf (aref *mx-stack* 0) #x10000 (aref *mx-stack* 1) 0
        (aref *mx-stack* 2) 0 (aref *mx-stack* 3) #x10000
        (aref *mx-stack* 4) 0 (aref *mx-stack* 5) 0)
  (button-hit-at s e 0))

(defun button-action (s cond2)
  "run the action lists of button S whose condition has COND2 on root"
  (declare (type u32 s cond2))
  (button-parse s)
  (dotimes (k *btn-an* 1)
    (when (/= (logand (aref *btn-cond* k) cond2) 0)
      (mv-action 0 (aref *btn-aea* k) (aref *btn-alen* k)))))

(defun button-action-at (mid s cond2)
  "run the action lists of button S whose condition has COND2 on movie MID"
  (declare (type u16 mid) (type u32 s cond2))
  (button-parse s)
  (dotimes (k *btn-an* 1)
    (when (/= (logand (aref *btn-cond* k) cond2) 0)
      (mv-action mid (aref *btn-aea* k) (aref *btn-alen* k)))))

(defun button-update-at (mid s e level)
  "move button S at entry E in movie MID under matrix LEVEL to its pointer state"
  (declare (type u16 mid) (type u32 s e level))
  (let ((hit (button-hit-at s e level))
        (old (aref *dl* (+ e +dl-bstate+))))
    (declare (type u32 hit) (type u8 old))
    (let ((new (if (= hit 1) (if (/= *ptr-down* 0) 2 1) 0)))
      (declare (type u32 new))
      (when (/= new old)
        (btn-spr-free-ent e)
        (setf (aref *dl* (+ e +dl-bstate+)) new)
        ;; ButtonActionCondition bits [RUFFLE core/src/display_object/avm1_button.rs]:
        ;; idle to over up 1, over up to idle 2, over up to over down 4,
        ;; over down to over up 8
        (cond ((and (= old 0) (= new 1)) (button-action-at mid s #x0001))
              ((and (= old 1) (= new 2)) (button-action-at mid s #x0004))
              ((and (= old 2) (= new 1)) (button-action-at mid s #x0008))
              ((and (= old 1) (= new 0)) (button-action-at mid s #x0002))))))
  nil)

(defun button-update (s e)
  "move button S at entry E to its pointer state, and run its actions"
  (declare (type u32 s e))
  (setf (aref *mx-stack* 0) #x10000 (aref *mx-stack* 1) 0
        (aref *mx-stack* 2) 0 (aref *mx-stack* 3) #x10000
        (aref *mx-stack* 4) 0 (aref *mx-stack* 5) 0)
  (button-update-at 0 s e 0))

(defun button-input-movie (mid level)
  "update the buttons of movie MID and its visible child clips under matrix LEVEL"
  (declare (type u16 mid) (type u32 level))
  (when (or (>= mid +mv-max+) (= (aref *mv-used* mid) 0)
            (>= (+ level 3) +mx-levels+))
    (return-from button-input-movie nil))
  (let ((n (aref *mv-count* mid))
        (base (dl-base mid))
        (old-dict *mv-cur-dict*))
    (declare (type u16 n) (type u32 base old-dict))
    (setq *mv-cur-dict* (aref *mv-dict* mid))
    (dotimes (i n)
      (let* ((e (+ base (* i +dl-size+)))
             (cid (aref *dl* (+ e +dl-char+)))
             (vis (aref *dl* (+ e +dl-visible+)))
             (child (aref *dl* (+ e +dl-child+))))
        (declare (type u32 e cid vis child))
        (when (= *rt-vm* +vm-avm1+)
          (hle-movie-sync *rt-avm1* mid e))
        (setq vis (aref *dl* (+ e +dl-visible+)))
        (when (/= vis 0)
          (if (and (/= child +mv-none+) (< child +mv-max+))
              (progn
                (mx-compose (+ level 1) (+ e +dl-mat+))
                (button-input-movie (wrap 16 child) (+ level 1)))
              (let ((s (dict-find cid)))
                (declare (type u32 s))
                (when (< s #xFFFFFFFF)
                  (let ((tt (aref *ch-type* s)))
                    (declare (type u16 tt))
                    (when (or (= tt swf-tag-define-button) (= tt swf-tag-define-button2))
                      (button-update-at mid s e level)))))))))
    (setq *mv-cur-dict* old-dict))
  nil)

(defun button-input ()
  "update the buttons of all visible display lists from the pointer"
  (hle-movie-root-matrix 0)
  (button-input-movie 0 0))

;;; ---- keyboard ---------------------------------------------------------

(defparameter *key-down* (make-array 256 :element-type '(unsigned-byte 8) :initial-element 0))
(defparameter *key-obj* 0)
(defparameter *key-str-down* 0)
(defparameter *key-str-up* 0)
(defparameter *key-block-down* 0)
(defparameter *key-block-up* 0)
(defparameter *key-listeners* (make-array 32 :element-type '(unsigned-byte 32) :initial-element 0))
(defparameter *key-n* 0)
;; the register the dispatch block reads its object from
(defconstant +key-reg+ 255)

;; "onKeyDown" and "onKeyUp", each with its terminator
(defparameter *key-lit* (make-array 18 :element-type '(unsigned-byte 8) :initial-contents
                                   '(111 110 75 101 121 68 111 119 110 0
                                     111 110 75 101 121 85 112 0)))

(defun key-make-str (off len)
  "a guest string record for LEN bytes of *KEY-LIT* at OFF -> its EA, or 0"
  (declare (type u32 off len))
  (let ((src (isa.avm1:avm1-alloc *rt-avm1* (wrap 32 len))))
    (declare (type u32 src))
    (when (= src 0) (return-from key-make-str 0))
    (dotimes (i len)
      (mem-write 8 (+ src i) (aref *key-lit* (+ off i))))
    (isa.avm1:avm1-make-str *rt-avm1* src len)))

(defun key-name (which)
  "the property name of key event WHICH: onKeyDown (0) or onKeyUp (1)"
  (declare (type u32 which))
  (if (= which 0)
      (progn (when (= *key-str-down* 0)
               (setq *key-str-down* (key-make-str 0 9)))
             *key-str-down*)
      (progn (when (= *key-str-up* 0)
               (setq *key-str-up* (key-make-str 9 8)))
             *key-str-up*)))

(defun key-is-down (code)
  "1 if key CODE is down, or 0"
  (declare (type u32 code))
  (if (and (< code 256) (= (aref *key-down* code) 1)) 1 0))

(defun key-block (which)
  "the action block that calls register 255's handler for WHICH -> its EA, or 0"
  (declare (type u32 which))
  (let ((cached (if (= which 0) *key-block-down* *key-block-up*)))
    (declare (type u32 cached))
    (when (/= cached 0) (return-from key-block cached))
    (let ((ea (isa.avm1:avm1-alloc *rt-avm1* 32)))
      (declare (type u32 ea))
      (when (= ea 0) (return-from key-block 0))
      (let ((p ea))
        (declare (type u32 p))
        ;; push 0 (the argument count) and register 255
        (mem-write 8 p #x96) (mem-write 8 (+ p 1) 7) (mem-write 8 (+ p 2) 0) (setq p (+ p 3))
        (mem-write 8 p 7) (setq p (+ p 1))            ; push type: i32
        (dotimes (i 4) (mem-write 8 (+ p i) 0))
        (setq p (+ p 4))
        (mem-write 8 p 4) (mem-write 8 (+ p 1) +key-reg+) (setq p (+ p 2))
        ;; push the handler name
        (mem-write 8 p #x96) (mem-write 8 (+ p 1) 11) (mem-write 8 (+ p 2) 0) (setq p (+ p 3))
        (mem-write 8 p 0) (setq p (+ p 1))
        (dotimes (i 10)
          (mem-write 8 (+ p i) (aref *key-lit* (+ (if (= which 0) 0 9) i))))
        (setq p (+ p 10))
        (mem-write 8 p #x52) (mem-write 8 (+ p 1) 0))  ; call-method, end
      (if (= which 0) (setq *key-block-down* ea) (setq *key-block-up* ea))
      ea)))

(defun key-run-handler (which o)
  "run object O's handler for key event WHICH through the action runner"
  (declare (type u32 which o))
  (let ((blk (key-block which)))
    (declare (type u32 blk))
    (when (/= blk 0)
      (let ((ri (isa.avm1:avm1-reg-index *rt-avm1* +key-reg+)))
        (declare (type u32 ri))
        (setf (aref (isa.avm1:avm1-rtags *rt-avm1*) ri) isa.avm1:+t-obj+
              (aref (isa.avm1:avm1-rvals *rt-avm1*) ri) (wrap 64 o)))
      (mv-action 0 blk 26))))

(defun key-run-if (which o)
  "run object O's handler for event WHICH if it has one -> 1, or 0"
  (declare (type u32 which o))
  (let ((nm (key-name which)))
    (declare (type u32 nm))
    (when (= (isa.avm1:avm1-obj-get o nm) 1)
      (when (= isa.avm1:*avm1-res-tag* isa.avm1:+t-fn+)
        (key-run-handler which o)
        (return-from key-run-if 1))))
  0)

(defun key-dispatch (which)
  "run the Key object's handler for event WHICH, and each listener's"
  (declare (type u32 which))
  (when (/= *key-obj* 0) (key-run-if which *key-obj*))
  (dotimes (i *key-n*)
    (key-run-if which (aref *key-listeners* i)))
  nil)

(defun flash-key-down (code)
  "the presenter's key CODE went down"
  (declare (type u32 code))
  (when (< code 256) (setf (aref *key-down* code) 1))
  (hle-avm1-key-input 1 code)
  (key-dispatch 0)
  (hle-avm2-input-key 1 code)
  nil)

(defun flash-key-up (code)
  "the presenter's key CODE went up"
  (declare (type u32 code))
  (when (< code 256) (setf (aref *key-down* code) 0))
  (hle-avm1-key-input 0 code)
  (key-dispatch 1)
  (hle-avm2-input-key 0 code)
  nil)

(defun flash-pointer-move (x y)
  "the presenter's pointer moved to (X, Y) pixels"
  (declare (type u32 x y))
  (setq *ptr-x* x *ptr-y* y)
  (button-input)
  (hle-avm1-pointer 0)
  (hle-avm2-input-pointer 0 x y)
  nil)

(defun flash-pointer-down ()
  (setq *ptr-down* 1)
  (button-input)
  (hle-avm1-pointer 1)
  (hle-avm2-input-pointer 1 *ptr-x* *ptr-y*)
  nil)

(defun flash-pointer-up ()
  (setq *ptr-down* 0)
  (button-input)
  (hle-avm1-pointer 2)
  (hle-avm2-input-pointer 2 *ptr-x* *ptr-y*)
  nil)

(defun movies-playing ()
  "1 if any movie is still playing, else 0"
  (let ((r 0))
    (dotimes (i +mv-max+)
      (when (and (= (aref *mv-used* i) 1) (/= (aref *mv-playing* i) 0))
        (setq r 1)))
    r))
