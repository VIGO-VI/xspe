;;;; asm.lisp - compile-time AVM2 assembler, ABC v46.16 builder, and SWF builder for tests.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :isa.avm2)

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun avm2-u16le (v) (list (ldb (byte 8 0) v) (ldb (byte 8 8) v)))
  (defun avm2-u32le (v) (loop for s from 0 to 24 by 8 collect (ldb (byte 8 s) v)))
  (defun avm2-s24le (v)
    (let ((u (ldb (byte 24 0) v)))
      (list (ldb (byte 8 0) u) (ldb (byte 8 8) u) (ldb (byte 8 16) u))))
  (defun avm2-u30-bytes (v)
    (let ((x (ldb (byte 32 0) v)) (out nil))
      (loop
        (let ((b (logand x #x7F)))
          (setq x (ash x -7))
          (if (= x 0)
              (progn (push b out) (return (nreverse out)))
              (push (logior b #x80) out))))))
  (defun avm2-str-bytes (s)
    (append (avm2-u30-bytes (length s)) (loop for ch across s collect (char-code ch))))

  (defun avm2-assemble (forms)
    "assemble FORMS (labels or (mnemonic operand...)) into a list of bytes"
    (let ((entries nil) (labels nil) (pc 0))
      (dolist (f forms)
        (if (symbolp f)
            (push (cons f pc) labels)
            (let* ((r (avm2-op (first f)))
                   (op (avm2-op-opcode r))
                   (shape (avm2-op-ops r))
                   (ops (cdr f))
                   (entry
                     (ecase shape
                       (:none (list op))
                       (:u8 (list op (ldb (byte 8 0) (first ops))))
                       (:s8 (list op (ldb (byte 8 0) (first ops))))
                       (:u30 (cons op (avm2-u30-bytes (first ops))))
                       (:u30x2 (append (list op) (avm2-u30-bytes (first ops)) (avm2-u30-bytes (second ops))))
                       (:s24 (list :s24 op (first ops) pc))
                       (:switch
                        (destructuring-bind (def-lbl targets) ops
                          (list :switch op def-lbl targets pc
                                (+ 1 3 (length (avm2-u30-bytes (max 0 (1- (length targets)))))
                                   (* 3 (length targets))))))
                       (:debug
                        (append (list op (ldb (byte 8 0) (first ops)))
                                (avm2-u30-bytes (second ops))
                                (list (ldb (byte 8 0) (third ops)))
                                (avm2-u30-bytes (fourth ops)))))))
              (let ((len (cond ((and (consp entry) (eq (car entry) :s24)) 4)
                               ((and (consp entry) (eq (car entry) :switch)) (sixth entry))
                               (t (length entry)))))
                (push entry entries)
                (incf pc len)))))
      (let ((out nil))
        (dolist (e (nreverse entries))
          (cond ((and (consp e) (eq (car e) :s24))
                 (destructuring-bind (tag op lbl at) e
                   (declare (ignore tag))
                   (let* ((target (if (symbolp lbl)
                                      (or (cdr (assoc lbl labels)) (error "avm2-assemble: missing label ~S" lbl))
                                      (+ at 4 lbl)))
                          (off (- target (+ at 4))))
                     (setq out (nconc out (list op) (avm2-s24le off))))))
                ((and (consp e) (eq (car e) :switch))
                 (destructuring-bind (tag op def-lbl targets at total) e
                   (declare (ignore tag total))
                   (flet ((lbl-off (l)
                            (let ((tpc (if (symbolp l)
                                           (or (cdr (assoc l labels)) (error "avm2-assemble: missing label ~S" l))
                                           (+ at l))))
                              (- tpc at))))
                     (setq out (nconc out (list op)
                                      (avm2-s24le (lbl-off def-lbl))
                                      (avm2-u30-bytes (max 0 (1- (length targets))))
                                      (loop for l in targets append (avm2-s24le (lbl-off l))))))))
                (t (setq out (nconc out (copy-list e))))))
        (values out labels))))

  (defun avm2-trait-bytes (tr)
    "one trait: (:method NAME METHOD [DISP]), (:getter NAME METHOD [DISP]),
     (:setter NAME METHOD [DISP]), (:class NAME CLASS [DISP]),
     (:slot NAME SLOT TYPE VINDEX [VKIND]), (:const ...) as :slot, or
     (:meta (K...) TRAIT), a trait that has the metadata numbered K"
    (when (eq (first tr) :meta)
      (let* ((bytes (avm2-trait-bytes (third tr))) (n (length (avm2-u30-bytes (second (third tr))))))
        (return-from avm2-trait-bytes
          (append (subseq bytes 0 n) (list (logior #x40 (nth n bytes))) (nthcdr (+ n 1) bytes)
                  (avm2-u30-bytes (length (second tr))) (loop for k in (second tr) append (avm2-u30-bytes k))))))
    (append
     (avm2-u30-bytes (second tr))
     (cond ((or (eq (first tr) :method) (eq (first tr) :getter) (eq (first tr) :setter))
            (append (list (cond ((eq (first tr) :method) 1)
                                ((eq (first tr) :getter) 2)
                                (t 3)))
                    (avm2-u30-bytes (if (fourth tr) (fourth tr) 0))
                    (avm2-u30-bytes (third tr))))
           ((eq (first tr) :class)
            (append (list 4) (avm2-u30-bytes (if (fourth tr) (fourth tr) 0))
                    (avm2-u30-bytes (third tr))))
           ((or (eq (first tr) :slot) (eq (first tr) :const))
            (let ((slot (third tr))
                  (type (fourth tr))
                  (vindex (fifth tr))
                  (vkind (if (sixth tr) (sixth tr) 0)))
              (append (list (if (eq (first tr) :const) 6 0)) (avm2-u30-bytes slot) (avm2-u30-bytes type)
                      (avm2-u30-bytes vindex)
                      (if (/= vindex 0) (list vkind) nil))))
           (t (list 0)))))

  (defun avm2-abc-bytes (&key ints uints doubles strings namespaces multinames methods metadata classes straits scripts)
    "build a minimal valid ABC v46.16 binary; METHODS is a list of (:nparams N :types (M...) :ret M :locals L :maxstack S :code FORMS);
     METADATA is a list of (NAME (KEY VALUE)...), all strings by number;
     CLASSES is a list of (:name M :super M :flags F :interfaces (M...) :init M :itraits (...) :cinit M
     :ctraits (...))"
    (let ((out (append (avm2-u16le 16) (avm2-u16le 46))))
      ;; ints
      (setq out (nconc out (avm2-u30-bytes (if ints (1+ (length ints)) 0))
                       (loop for x in ints append (avm2-u30-bytes (ldb (byte 32 0) x)))))
      ;; uints
      (setq out (nconc out (avm2-u30-bytes (if uints (1+ (length uints)) 0))
                       (loop for x in uints append (avm2-u30-bytes (ldb (byte 32 0) x)))))
      ;; doubles
      (setq out (nconc out (avm2-u30-bytes (if doubles (1+ (length doubles)) 0))
                       (loop for d in doubles
                             for bits = (f64-bits d)
                             append (loop for s from 0 to 56 by 8 collect (ldb (byte 8 s) bits)))))
      ;; strings (entry 0 implicit empty)
      (setq out (nconc out (avm2-u30-bytes (if strings (1+ (length strings)) 0))
                       (loop for s in strings append (avm2-str-bytes s))))
      ;; namespaces: list of (kind name-idx)
      (setq out (nconc out (avm2-u30-bytes (if namespaces (1+ (length namespaces)) 0))
                       (loop for (k n) in namespaces append (cons k (avm2-u30-bytes n)))))
      ;; ns_sets (none)
      (setq out (nconc out (avm2-u30-bytes 0)))
      ;; multinames: list of (kind d1 d2) for QName/Multiname
      (setq out (nconc out (avm2-u30-bytes (if multinames (1+ (length multinames)) 0))
                       (loop for mn in multinames
                             for k = (first mn)
                             append (cons k (cond
                                              ((or (= k #x07) (= k #x0d) (= k #x17) (= k #x18))
                                               (append (avm2-u30-bytes (second mn))
                                                       (avm2-u30-bytes (third mn))))
                                              ((or (= k #x0f) (= k #x10) (= k #x1b) (= k #x1c))
                                               (avm2-u30-bytes (second mn)))
                                              ((or (= k #x11) (= k #x12)) nil)
                                              (t (error "avm2-abc-bytes: bad multiname ~S" mn)))))))
      ;; methods
      (let ((nm (length methods)))
        (setq out (nconc out (avm2-u30-bytes nm)))
        (dolist (m methods)
          (let ((np (getf m :nparams 0)))
            (setq out (nconc out (avm2-u30-bytes np) (avm2-u30-bytes (getf m :ret 0))
                             (loop for i below np append (avm2-u30-bytes (or (nth i (getf m :types)) 0)))
                             (avm2-u30-bytes 0) (list 0)))))
        ;; metadata: all the keys come before the values
        (setq out (nconc out (avm2-u30-bytes (length metadata))
                         (loop for (name . items) in metadata
                               append (append (avm2-u30-bytes name) (avm2-u30-bytes (length items))
                                              (loop for x in items append (avm2-u30-bytes (first x)))
                                              (loop for x in items append (avm2-u30-bytes (second x)))))))
        ;; then each class as instance_info and class_info
        (setq out (nconc out (avm2-u30-bytes (length classes))))
        (dolist (c classes)
          (let ((it (getf c :itraits)))
            (setq out (nconc out (avm2-u30-bytes (getf c :name 0))
                                  (avm2-u30-bytes (getf c :super 0))
                                  (list (getf c :flags 0))
                                  (avm2-u30-bytes (length (getf c :interfaces)))
                                  (loop for x in (getf c :interfaces) append (avm2-u30-bytes x))
                                  (avm2-u30-bytes (getf c :init 0))
                                  (avm2-u30-bytes (length it))
                                  (loop for tr in it append (avm2-trait-bytes tr))))))
        ;; every instance_info comes before every class_info
        (dolist (c classes)
          (let ((ct (getf c :ctraits)))
            (setq out (nconc out (avm2-u30-bytes (getf c :cinit 0))
                                  (avm2-u30-bytes (length ct))
                                  (loop for tr in ct append (avm2-trait-bytes tr))))))
        ;; scripts, or one script running method 0
        (let ((ss (if scripts scripts (list (list :init 0 :straits straits)))))
          (setq out (nconc out (avm2-u30-bytes (length ss))))
          (dolist (sc ss)
            (let ((trs (getf sc :straits)))
              (setq out (nconc out (avm2-u30-bytes (getf sc :init 0))
                               (avm2-u30-bytes (length trs))
                               (loop for tr in trs append (avm2-trait-bytes tr)))))))
        ;; method_body_info
        (setq out (nconc out (avm2-u30-bytes nm)))
        (loop for m in methods for i from 0 do
          (multiple-value-bind (code labels) (avm2-assemble (getf m :code))
            (let* ((bt (getf m :traits))
                   (excs (getf m :exceptions))
                   (exoff (lambda (l)
                            (if (symbolp l)
                                (or (cdr (assoc l labels))
                                    (error "avm2-abc-bytes: missing label ~S" l))
                                l))))
              (setq out (nconc out
                               (avm2-u30-bytes i)
                               (avm2-u30-bytes (getf m :maxstack 8))
                               (avm2-u30-bytes (getf m :locals 4))
                               (avm2-u30-bytes 0)
                               (avm2-u30-bytes 4)
                               (avm2-u30-bytes (length code))
                               code
                               (avm2-u30-bytes (length excs))
                               (loop for ex in excs
                                     append (append
                                             (avm2-u30-bytes (funcall exoff (first ex)))
                                             (avm2-u30-bytes (funcall exoff (second ex)))
                                             (avm2-u30-bytes (funcall exoff (third ex)))
                                             (avm2-u30-bytes (fourth ex))
                                             (avm2-u30-bytes (fifth ex))))
                               (avm2-u30-bytes (length bt))
                               (loop for tr in bt append (avm2-trait-bytes tr))))))))
      out))

  (defun avm2-do-abc-tag (abc-bytes)
    "a DoABCDefine tag for ABC-BYTES"
    (let* ((pay (append (avm2-u32le 0) (list 0) abc-bytes))
           (n (length pay)))
      (if (< n #x3F)
          (append (avm2-u16le (logior (ash 82 6) n)) pay)
          (append (avm2-u16le (logior (ash 82 6) #x3F)) (avm2-u32le n) pay))))

  (defun avm2-swf-bytes (abc-bytes &key (ver 9) (fps 25) (frames 1) extra-abcs symbols extra-tags)
    "wrap ABC-BYTES in a minimal uncompressed FWS SWF with FileAttributes (AS3) and DoABCDefine;
     EXTRA-ABCS is a list of further ABC byte lists, each in its own DoABCDefine tag;
     SYMBOLS is a list of (CHARACTER-ID CLASS-NAME) pairs for a SymbolClass tag;
     EXTRA-TAGS is a list of raw SWF tag byte lists"
    (let* ((fa-tag (append (avm2-u16le (logior (ash 69 6) 4)) (avm2-u32le #x00000008)))
           (abc-tag (avm2-do-abc-tag abc-bytes))
           (more-tags (loop for a in extra-abcs append (avm2-do-abc-tag a)))
           (extra-tag-bytes (loop for tg in extra-tags append tg))
           (sym-tag
            (if symbols
                (let* ((pay (append (avm2-u16le (length symbols))
                                    (loop for (id name) in symbols
                                          append (append (avm2-u16le id)
                                                         (loop for ch across name
                                                               collect (char-code ch))
                                                         (list 0)))))
                       (n (length pay)))
                  (if (< n #x3F)
                      (append (avm2-u16le (logior (ash 76 6) n)) pay)
                      (append (avm2-u16le (logior (ash 76 6) #x3F))
                              (avm2-u32le n) pay)))
                nil))
           (rect (list #x00))
           (hdr2 (append rect (list 0 (ldb (byte 8 0) fps)) (avm2-u16le frames)))
           (show-frame (avm2-u16le (logior (ash 1 6) 0)))
           (end-tag (avm2-u16le 0))
           (payload (append hdr2 fa-tag abc-tag more-tags sym-tag extra-tag-bytes show-frame end-tag))
           (flen (+ 8 (length payload))))
      (append (list 70 87 83 (ldb (byte 8 0) ver))
              (avm2-u32le flen)
              payload))))
