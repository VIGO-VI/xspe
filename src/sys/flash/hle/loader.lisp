;;;; loader.lisp - what flash.display.Loader loads: a SWF with its timeline and classes, or a picture.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; A load is a job in the queue of the load events, so a script sees its content only with
;;;; the events that end the load [RUFFLE]. A loaded AVM2 SWF runs in the same machine as its
;;;; parent: it has its own character dictionary, its code is in an ApplicationDomain that
;;;; begins with the definitions of the parent's, or in the domain that the LoaderContext
;;;; names, and its content is an object of its document class with a timeline. A SWF with
;;;; AVM1 code runs in a machine of its own (loadswf.lisp).

(in-package :sys.flash)

;;; ---- application domains --------------------------------------------------------------------

(defun loader-domain-object (cpu dom)
  "a new ApplicationDomain for the domain DOM"
  (declare (type isa.avm2:avm2 cpu) (type u32 dom))
  (let ((o (avm2-make-instance cpu (api-class "ApplicationDomain"))))
    (declare (type u32 o))
    (when (/= o 0) (hle-obj-set-int cpu o (lit "dom") dom))
    o))

(defun loader-parent-domain (o)
  "the domain above that of the ApplicationDomain O, or 0"
  (declare (type u32 o))
  (let ((cpu *rt-avm2*) (dom 0))
    (declare (type isa.avm2:avm2 cpu) (type u32 dom))
    (setq dom (hle-obj-get-int o (lit "dom")))
    (dotimes (d +mv-dict-max+)
      (when (and (/= dom 0) (= (aref *ld-dom* d) dom)) (return-from loader-parent-domain (aref *ld-pdom* d))))
    (hle-obj-get-int o (lit "pdom"))))

(defun hle-loader-construct (cpu o ridx nargs)
  "set up the ApplicationDomain or LoaderContext O -> 1, or 0 for another class"
  (declare (type isa.avm2:avm2 cpu) (type u32 o nargs) (type u16 ridx))
  (cond
    ((= (sys-child-of (avm2-obj-cls o) (api-class "ApplicationDomain")) 1)
     (let* ((p (if (and (> nargs 0) (= (tag-at (+ ridx 1)) isa.avm2:+t-obj+)) (wrap 32 (val-at (+ ridx 1))) 0))
            (pdom (if (= p 0) 0 (hle-obj-get-int p (lit "dom")))))
       (declare (type u32 p pdom))
       (hle-obj-set-int cpu o (lit "pdom") pdom)
       (hle-obj-set-int cpu o (lit "dom") (vm2-dom-copy cpu (if (= pdom 0) *vm2-native-dom* pdom))))
     1)
    ((= (sys-child-of (avm2-obj-cls o) (api-class "LoaderContext")) 1)
     (isa.avm2:avm2-obj-set cpu o (lit "checkPolicyFile") isa.avm2:+t-bool+
                            (if (> nargs 0) (wrap 64 (isa.avm2:avm2-to-bool (tag-at (+ ridx 1)) (val-at (+ ridx 1)))) 0))
     (isa.avm2:avm2-obj-set cpu o (lit "allowCodeImport") isa.avm2:+t-bool+ 1)
     (isa.avm2:avm2-obj-set cpu o (lit "parameters") isa.avm2:+t-null+ 0)
     (if (and (> nargs 1) (= (tag-at (+ ridx 2)) isa.avm2:+t-obj+))
         (isa.avm2:avm2-obj-set cpu o (lit "applicationDomain") isa.avm2:+t-obj+ (val-at (+ ridx 2)))
         (isa.avm2:avm2-obj-set cpu o (lit "applicationDomain") isa.avm2:+t-null+ 0))
     1)
    (t 0)))

;;; ---- the movie that an object belongs to ----------------------------------------------------

(defun loader-content-of (o)
  "the content of a Loader that the display object O is or is below, or 0 for the main movie"
  (declare (type u32 o))
  (let ((cpu *rt-avm2*) (n 0))
    (declare (type isa.avm2:avm2 cpu) (type u32 n))
    (loop
      (when (or (= o 0) (> n 255)) (return 0))
      (when (/= (hle-obj-ref o (lit "own info")) 0) (return o))
      (setq o (hle-obj-ref o *hle-parent-str*) n (+ n 1)))))

(defun hle-loader-get (cpu tag val a)
  "root or loaderInfo of an object of a loaded movie -> 1, or 0 for the main movie"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a))
  (when (and (= tag isa.avm2:+t-obj+) (or (= a (lit "root")) (= a (lit "loaderInfo"))))
    (let ((c (loader-content-of (wrap 32 val))))
      (declare (type u32 c))
      (when (/= c 0)
        (return-from hle-loader-get
          (hle-avm2-get-ret cpu isa.avm2:+t-obj+
                            (wrap 64 (if (= a (lit "root")) c (hle-obj-ref c (lit "own info")))))))))
  0)

;;; ---- a load ---------------------------------------------------------------------------------

(defconstant +ld-parse+ 1)              ; events of the queue that do a part of a load
(defconstant +ld-make+ 2)

(defun loader-info (o)
  "the LoaderInfo of the Loader O"
  (declare (type u32 o))
  (hle-obj-ref o *hle-cli-str*))

(defun loader-set (cpu o key tag val)
  "give the Loader O and its LoaderInfo the property KEY"
  (declare (type isa.avm2:avm2 cpu) (type u32 o key) (type u8 tag) (type u64 val))
  (let ((li (loader-info o)))
    (declare (type u32 li))
    (isa.avm2:avm2-obj-set cpu o key tag val)
    (when (/= li 0) (isa.avm2:avm2-obj-set cpu li key tag val)))
  nil)

(defun hle-loader-unload (cpu o)
  "the Loader O lets its content go"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((c (hle-obj-ref o *hle-content-str*)))
    (declare (type u32 c))
    (loader-set cpu o *hle-content-str* isa.avm2:+t-null+ 0)
    (when (and (/= c 0) (= (hle-obj-ref c *hle-parent-str*) o)) (hle-avm2-tree-remove cpu o c)))
  nil)

(defun hle-loader-start (cpu o buf len url ctx)
  "queue the load of the LEN bytes at BUF, a block that no script writes, into the Loader O with
   the LoaderContext CTX or 0, from the address URL or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o buf len url ctx))
  (let ((li (loader-info o)) (dobj (if (= ctx 0) 0 (hle-obj-ref ctx (lit "applicationDomain"))))
        (params (if (= ctx 0) 0 (hle-obj-ref ctx (lit "parameters")))))
    (declare (type u32 li dobj params))
    (hle-loader-unload cpu o)
    (hle-obj-set-int cpu o (lit "job buf") buf)
    (hle-obj-set-int cpu o (lit "job len") len)
    (hle-obj-set-int cpu o (lit "job dom") (if (= dobj 0) 0 (hle-obj-get-int dobj (lit "dom"))))
    (hle-obj-set-int cpu o (lit "job from") (isa.avm2:avm2-domain cpu))
    (loader-set cpu o *hle-bloaded-str* isa.avm2:+t-int+ (wrap 64 len))
    (loader-set cpu o *hle-btotal-str* isa.avm2:+t-int+ (wrap 64 len))
    (when (/= li 0)
      (when (/= url 0) (isa.avm2:avm2-obj-set cpu li *hle-url-str* isa.avm2:+t-str+ (wrap 64 url)))
      (when (/= params 0) (isa.avm2:avm2-obj-set cpu li (lit "parameters") isa.avm2:+t-obj+ (wrap 64 params)))
      (hle-avm2-queue-event cpu li o *hle-open-str*)
      (hle-avm2-queue-event cpu li o *hle-progress-str*))
    (hle-avm2-queue-event cpu o 0 +ld-parse+))
  nil)

(defun loader-slot ()
  "a free dictionary, after that of a content which left its Loader is free -> its number, or 0"
  (let ((slot (mv-load-slot-alloc)) (cpu *rt-avm2*))
    (declare (type u32 slot) (type isa.avm2:avm2 cpu))
    (dotimes (d +mv-dict-max+)
      (when (and (= slot 0) (/= (aref *ld-doc* d) 0) (= (hle-obj-get-int (aref *ld-doc* d) (lit "left")) 1))
        (let ((m (avm2-mov-of-obj (aref *ld-doc* d))))
          (declare (type u16 m))
          (when (/= m #xFFFF) (mv-free m)))
        (setf (aref *ld-doc* d) 0 (aref *ld-dom* d) 0 (aref *ld-pdom* d) 0 (aref *ld-body* d) 0)
        (rt-sym-drop (wrap 32 d))
        (setq slot d)))
    slot))

(defun loader-units (cpu ix dom)
  "parse the code of the SWF index IX into units of the domain DOM, whose scripts run next
   -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 ix dom))
  (let ((tags (mem-read 32 (+ ix swf-ix-tags))) (nt (mem-read 32 (+ ix swf-ix-ntags))) (old isa.avm2:*avm2-dom*))
    (declare (type u32 tags nt old))
    (dotimes (i nt)
      (let* ((tag (+ tags (* i swf-tag-size))) (tt (mem-read 32 (+ tag swf-t-type)))
             (ea (mem-read 32 (+ tag swf-t-ea))) (len (mem-read 32 (+ tag swf-t-len))) (off 0) (lazy 0))
        (declare (type u32 tag tt ea len off lazy))
        (when (or (= tt 72) (= tt 82))
          (when (= tt 82)
            (when (< len 5) (return-from loader-units 0))
            (setq lazy (logand (mem-read 8 ea) 1)     ; the flags are little-endian [SWF19]
                  off (wrap 32 (+ 4 (cstr-len (+ ea 4) (- len 4)) 1))))
          (when (or (>= off len) (>= *rt-abc-count* 1024)) (return-from loader-units 0))
          ;; the index has no size of its own to ask for, so the room grows until it fits
          (let ((room (wrap 32 (+ 4096 (* 8 (- len off))))) (rc fmt-e-space) (at 0) (u *rt-abc-count*))
            (declare (type u32 room at u) (type s32 rc))
            (loop while (= rc fmt-e-space) do
              (setq at (if (> room 268435456) 0 (isa.avm2:avm2-alloc cpu room)))
              (when (= at 0) (return-from loader-units 0))
              (setq rc (abc-parse (+ ea off) (- len off) at room))
              (when (= rc fmt-e-space) (setq room (* room 2))))
            (when (/= rc fmt-ok) (return-from loader-units 0))
            (setf (aref *rt-abcs* u) at
                  (aref *rt-abc-end* u) (+ at room)
                  (aref *rt-abc-ea* u) (+ ea off)
                  (aref *rt-abc-len* u) (- len off)
                  (aref *rt-abc-lazy* u) (wrap 8 lazy))
            (setq *rt-abc-count* (+ u 1))))))
    (setq isa.avm2:*avm2-dom* dom)
    (avm2-register-all cpu)
    (setq isa.avm2:*avm2-dom* old)
    1))

(defun loader-parse (cpu o)
  "the first part of the load of O: read a SWF and enter its code"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((buf (hle-obj-get-int o (lit "job buf"))) (len (hle-obj-get-int o (lit "job len")))
        (dom (hle-obj-get-int o (lit "job dom"))) (from (hle-obj-get-int o (lit "job from")))
        (ix 0) (dst 0) (slot 0) (room 0) (flen 0) (b0 0))
    (declare (type u32 buf len dom from ix dst slot room flen b0))
    (hle-obj-set-int cpu o (lit "job dict") 0)
    (hle-obj-set-int cpu o (lit "job ix") 0)
    (when (or (< len 8) (> len +mv-load-raw-max+)) (return-from loader-parse nil))
    (setq b0 (mem-read 8 buf) flen (le32 (+ buf 4)))
    (when (or (/= (mem-read 8 (+ buf 1)) 87) (/= (mem-read 8 (+ buf 2)) 83) ; F, C or Z, then WS
              (not (or (= b0 70) (= b0 67) (= b0 90))) (< flen 8) (> flen +mv-load-body-max+))
      (return-from loader-parse nil))
    (setq room (+ swf-ix-size (* swf-tag-size 4096))
          flen (if (= b0 70) 8 flen)
          dst (isa.avm2:avm2-alloc-bytes cpu flen))
    (when (= dst 0) (return-from loader-parse nil))
    ;; the number of tags is not known before, so the room grows until they fit
    (let ((rc fmt-e-space))
      (declare (type s32 rc))
      (loop while (and (= rc fmt-e-space) (< room 67108864)) do
        (setq room (* room 2) ix (isa.avm2:avm2-alloc cpu room))
        (when (= ix 0) (return-from loader-parse nil))
        (setq rc (swf-parse buf len dst flen ix room)))
      (when (/= rc fmt-ok) (return-from loader-parse nil)))
    (when (= (hle-swf-avm1-swf-p ix) 1)
      (hle-obj-set-int cpu o (lit "job ix") ix)
      (return-from loader-parse nil))
    (setq slot (loader-slot))
    (when (or (= slot 0) (= (mv-dict-fill slot ix len) 0))
      (host-write-string "flash: no dictionary for a loaded movie") (host-newline)
      (return-from loader-parse nil))
    (when (= dom 0) (setq dom (vm2-dom-copy cpu from)))
    (setf (aref *ld-dom* slot) dom
          (aref *ld-pdom* slot) (if (= dom from) 0 from))
    (rt-sym-read slot ix)
    (when (= (loader-units cpu ix dom) 0)
      (host-write-string "flash: the code of a loaded movie is refused") (host-newline)
      (return-from loader-parse nil))
    (hle-obj-set-int cpu o (lit "job dict") slot))
  nil)

(defun loader-movie (cpu o slot)
  "the content of the Loader O: the document of the SWF of dictionary SLOT -> the object, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 o slot))
  (let ((rec (rt-sym-class-rec cpu slot 0)) (li (loader-info o)) (c 0) (m +mv-none+) (ix (aref *ld-ix* slot)))
    (declare (type u32 rec li c ix) (type u16 m))
    (when (= *vm2-err* 1) (setq *vm2-err* 0) (vm2-report-uncaught cpu))
    (when (= rec 0) (setq rec (api-class "MovieClip")))
    (setq c (avm2-make-instance cpu rec))
    (when (= c 0) (return-from loader-movie 0))
    (setf (aref *ld-doc* slot) c)
    (setq m (mv-alloc +mv-none+ 0 0 0 0 1))
    (when (and (= m +mv-none+) (= (tree-loose-slot) 1)) (setq m (mv-alloc +mv-none+ 0 0 0 0 1)))
    (when (= m +mv-none+) (return-from loader-movie 0))
    (mv-dict-start m slot)
    (setf (aref *mv-obj* m) c)
    (hle-obj-set-int cpu c (lit "mid") (+ m 1))
    (when (/= li 0)
      (isa.avm2:avm2-obj-set cpu c (lit "own info") isa.avm2:+t-obj+ (wrap 64 li))
      (hle-obj-set-int cpu li (lit "dom") (aref *ld-dom* slot))
      (hle-obj-set-int cpu li (lit "swfVersion") (aref *ld-ver* slot))
      (hle-obj-set-int cpu li (lit "actionScriptVersion") 3)
      (hle-mtx-setf cpu li (lit "frameRate")
                    (fdiv :f64 :rne (int-to-f :f64 :rne (aref *ld-fps* slot)) (fconst :f64 256.0)))
      (hle-obj-set-int cpu li (lit "width")
                       (wrap 32 (floor (- (sext 32 (mem-read 32 (+ ix swf-ix-xmax)))
                                          (sext 32 (mem-read 32 (+ ix swf-ix-xmin)))) 20)))
      (hle-obj-set-int cpu li (lit "height")
                       (wrap 32 (floor (- (sext 32 (mem-read 32 (+ ix swf-ix-ymax)))
                                          (sext 32 (mem-read 32 (+ ix swf-ix-ymin)))) 20))))
    ;; the constructor of the document runs before those of its children
    (hle-avm2-clip-queue rec c)
    (movie-step m 0)
    (hle-avm2-bind-tree cpu m c 0)
    c))

(defun loader-make (cpu o)
  "the last part of the load of O: make the content and queue the events that end the load"
  (declare (type isa.avm2:avm2 cpu) (type u32 o))
  (let ((buf (hle-obj-get-int o (lit "job buf"))) (len (hle-obj-get-int o (lit "job len")))
        (slot (hle-obj-get-int o (lit "job dict"))) (ix (hle-obj-get-int o (lit "job ix"))) (c 0) (li (loader-info o)))
    (declare (type u32 buf len slot ix c li))
    (setq c (cond ((/= slot 0) (loader-movie cpu o slot))
                  ((/= ix 0) (hle-avm2-loader-avm1 cpu o ix))
                  (t (hle-avm2-loader-png cpu buf len))))
    (when (and (= c 0) (= slot 0) (= ix 0)) (setq c (hle-avm2-loader-jpeg cpu buf len)))
    (hle-obj-set-int cpu o (lit "job buf") 0)
    (hle-obj-set-int cpu o (lit "job ix") 0)
    (when (= li 0) (setq li o))
    (cond
      ((= c 0) (hle-avm2-queue-event cpu li (if (= li o) 0 o) *hle-ioerror-str*))
      (t (loader-set cpu o *hle-content-str* isa.avm2:+t-obj+ (wrap 64 c))
         (hle-avm2-tree-add cpu o c 0)
         (hle-avm2-queue-event cpu li (if (= li o) 0 o) *hle-init-str*)
         (hle-avm2-queue-event cpu li (if (= li o) 0 o) *hle-complete-str*))))
  nil)

(defun hle-loader-work (cpu)
  "do the part of a load that is at the head of the event queue -> 1, or 0 if an event is there"
  (declare (type isa.avm2:avm2 cpu))
  (let ((o (aref *hle-pend-obj* 0)) (typ (aref *hle-pend-typ* 0)))
    (declare (type u32 o typ))
    (cond ((= typ +ld-parse+)
           (setf (aref *hle-pend-typ* 0) +ld-make+)   ; the scripts of the SWF run between the parts
           (loader-parse cpu o)
           1)
          ((= typ +ld-make+)
           (hle-avm2-pend-drop)
           (loader-make cpu o)
           1)
          ((= typ +ld-context+)
           (s3-make cpu o)
           1)
          (t 0))))
