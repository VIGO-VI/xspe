;;;; formats.lisp - Mali pixel formats: Mesa's pan_format.c tables evaluated per architecture, and the core's texel formats.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; gen/formats.lisp (its forms: defformats.lisp) holds lib/pan_format.c's two tables as the generator read them ([MESAPAN]): each entry the
;;;; macro and arguments Mesa writes (FMT, FMTC, FMT_YUV; BFMT, BFMT2, BFMT_SRGB, BFMT_FLOAT) with the
;;;; architectures it is on, the defines those macros read, and u_format.yaml's description of every Gallium
;;;; format the tables name. Here the macros are expanded the way the C preprocessor expands them, over
;;;; genxml's enums (gen/genxml.lisp) on the architecture asked for:
;;;;
;;;;   pixel format  FMT:      order | Format<<12 | SRGB<<20, the order on v6 and before four Channel values
;;;;                           at 3-bit steps (PAN_V6_SWIZZLE), from v7 an RGB Component Order (R001 and RG01
;;;;                           are RGB1, GBAR ARGB, GBA1 1RGB, ABG1 1BGR: pan_format.h's aliases)
;;;;                 FMTC:     the same of the texture-feature format (v6, v7) or the interchange one (v9 on:
;;;;                           the plane descriptor names the compression)
;;;;                 FMT_YUV:  YUV Swizzle | swap<<3 | YUV Cr Siting<<9 | Format<<12 (v7 on)
;;;;   bind          the FLAGS_ letters: _Z depth/stencil 1, _R render target 2, _T sampler 4, _V vertex 8,
;;;;                 _I storage 16, _B texel buffer 32 (FMTC: sampler)
;;;;   blendable     (internal writeback pu au): Color Buffer Internal Format, Color Format (Float Color Format
;;;;                 for BFMT_FLOAT), and the tilebuffer's pixel formats, (Format<<12) | order | sRGB<<20,
;;;;                 0 0 on v5 and before
;;;;
;;;; tests/isa/mali/formats.lisp checks every entry of every architecture against the tables Mesa's compiler
;;;; makes of the same file (formats-mesa.lisp, tests/isa/mali/oracle/formats-oracle.sh).
;;;;
;;;;   (mali-pixel-formats-ct [arch])      ((pipe hw bind) ...): pan_pipe_format's entries
;;;;   (mali-blendable-formats-ct [arch])  ((pipe internal writeback pu au) ...): pan_blendable_formats'
;;;;   (mali-pixel-format "R8G8B8A8_UNORM") the pixel format word, a constant (an error if the model has none)
;;;;   (mali-format-code "R8G8B8A8_UNORM")  the core texel format's code, a constant
;;;;   (mali-formats-not-described)        ((pipe . why) ...): the model's formats with no texel format
;;;;   (mali-pipe-canonical pipe)          u_format.yaml's own name of PIPE, an alias's entry's
;;;;
;;;; The texel formats. Each Gallium format of pan_pipe_format on the model's architecture is a host texel format
;;;; (texfmt.lisp), named MALI-<pipe>, coded #x1C000 + its place in gen/formats.lisp's defpipe-format list, its
;;;; layout u_format.yaml's: channels listed from bit 0 (little-endian) are one word per channel when all have
;;;; one width of whole bytes (an array format), else words of 32 bits (or one word of 8, 16 or 24) with the fields
;;;; most significant first; UN unorm (srgb in an SRGB colourspace but alpha), SN snorm, UP uint, SP sint, U
;;;; uscaled, S sscaled, F sfloat (ufloat below 16 bits), X padding. A field's name is the first of R G B A
;;;; whose swizzle reads it (depth and stencil formats: d and s), else x. The compressed layouts are codecs
;;;; named as vk/format.lisp names Vulkan's classes (adreno/format.lisp's names: ETC1 apart from ETC2_RGB),
;;;; an sRGB one the same codec as its UNORM twin. Usage is the bind flags' (:vertex :texture :color :depth
;;;; :storage :texel-buffer).

(in-package :isa.mali)

;;; ---- the macros expanded -------------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defun mali-c-name (name)
    "genxml value NAME as gen_pack.py spells it in C (to_alphanum, upper case)"
    (let ((out (make-string-output-stream)))
      (loop for c across name
            do (cond ((find c " /-") (write-char #\_ out))
                     ((find c "[]():.,=>#&%*\"+'") nil)
                     (t (write-char (char-upcase c) out))))
      (get-output-stream-string out)))

  (defun mali-enum-c (enum cname arch)
    "the number of ENUM's value whose C name is CNAME on ARCH"
    (let ((v (find cname (cddr (mali-enum-spec enum arch)) :key (lambda (v) (mali-c-name (first v)))
                   :test #'string=)))
      (unless v
        (error "pan_format.c: MALI_~A is no value of the enum ~S on v~D" cname enum arch))
      (second v)))

  (defun mali-format-define (kind name arch)
    "the value of the define KIND NAME on ARCH (gen/formats.lisp), or nil"
    (let ((d (find-if (lambda (d) (and (eq (first d) kind) (string= (second d) name) (member arch (fourth d))))
                      *mali-format-defines*)))
      (and d (values (third d) t))))

  (defun mali-format-define! (kind name arch)
    (multiple-value-bind (v found) (mali-format-define kind name arch)
      (unless found (error "pan_format.c: no define ~(~A~) ~A on v~D" kind name arch))
      v))

  (defun mali-v6-channels (chs arch)
    "PAN_V6_SWIZZLE of the four channel names CHS"
    (loop for c in chs for i from 0 sum (ash (mali-enum-c "Channel" c arch) (* 3 i))))

  (defun mali-format-order (swizzle arch)
    "MALI_PACK_FMT's order: MALI_V6_<swizzle> (v6 and before) or the RGB Component Order (its aliases read)"
    (if (<= arch 6)
        (mali-v6-channels (mali-format-define! :v6 swizzle arch) arch)
        (mali-enum-c "RGB Component Order" (or (mali-format-define :order-alias swizzle arch) swizzle) arch)))

  (defun mali-pack-fmt (mali swizzle srgb arch)
    (logior (mali-format-order swizzle arch) (ash (mali-enum-c "Format" mali arch) 12)
            (ash (mali-format-define! :srgb srgb arch) 20)))

  (defun mali-bind (flags arch)
    "FLAGS_<flags>: the PAN_BIND_ bits of its letters"
    (loop for l in (mali-format-define! :flags flags arch)
          sum (ash 1 (mali-format-define! :bind (mali-format-define! :bind-letter l arch) arch))))

  (defun mali-blend-swizzle (name arch)
    "MALI_<name>_SWIZZLE (RGBA, RGB1): PAN_V6_SWIZZLE's channels on v6, an RGB Component Order after"
    (multiple-value-bind (chs v6) (mali-format-define :swizzle-v6 name arch)
      (if v6 (mali-v6-channels chs arch)
          (mali-enum-c "RGB Component Order" (mali-format-define! :swizzle name arch) arch))))

  (defun mali-blend-define (name arch)
    "MALI_BLEND_<name>: (Format<<12) | swizzle"
    (let ((d (mali-format-define! :blend name arch)))
      (logior (ash (mali-enum-c "Format" (first d) arch) 12) (mali-blend-swizzle (second d) arch))))

  (defun mali-pipe-canonical (pipe)
    "PIPE's own name in u_format.yaml: the entry's when PIPE is an alias (R8G8_R8B8_UNORM is R8G8_R8B8_422_UNORM)"
    (or (getf (cdr (assoc pipe *mali-pipe-formats* :test #'string=)) :alias-of) pipe))

  (defun mali-entries-on (arch)
    (unless (<= 5 arch 14) (error "pan_format.c is compiled for v5 to v14 (v4 takes v5's), not v~D" arch))
    (remove-if-not (lambda (e) (member arch (third e))) *mali-format-entries*))

  (defun mali-pixel-formats-ct (&optional (arch (mali-arch)))
    "((pipe hw bind) ...): pan_pipe_format's entries on ARCH, in the file's order"
    (let ((arch (if (= arch 4) 5 arch)) (out nil))
      (dolist (e (mali-entries-on arch) (nreverse out))
        (let ((a (second e)))
          (cond
            ((string= (first e) "FMT")
             (push (list (first a) (mali-pack-fmt (second a) (third a) (fourth a) arch) (mali-bind (fifth a) arch))
                   out))
            ((string= (first e) "FMTC")
             (push (list (first a) (mali-pack-fmt (if (< arch 9) (second a) (third a)) (fourth a) (fifth a) arch)
                         (ash 1 (mali-format-define! :bind "SAMPLER_VIEW" arch)))
                   out))
            ((string= (first e) "FMT_YUV")
             (destructuring-bind (pipe mali swizzle swap siting flags) a
               (push (list pipe
                           (logior (mali-enum-c "YUV Swizzle" swizzle arch)
                                   (ash (mali-format-define! :yuv-swap swap arch) 3)
                                   (ash (mali-enum-c "YUV Cr Siting"
                                                     (or (mali-format-define :siting-alias siting arch) siting) arch)
                                        9)
                                   (ash (mali-enum-c "Format" mali arch) 12))
                           (mali-bind flags arch))
                     out))))))))

  (defun mali-bfmt2 (pipe internal writeback srgb arch)
    (list pipe (mali-enum-c "Color Buffer Internal Format" internal arch) (mali-enum-c "Color Format" writeback arch)
          (if (<= arch 5) 0 (logior (mali-blend-define (format nil "PU_~A" internal) arch) (ash srgb 20)))
          (if (<= arch 5) 0 (logior (mali-blend-define (format nil "AU_~A" internal) arch) (ash srgb 20)))))

  (defun mali-blendable-formats-ct (&optional (arch (mali-arch)))
    "((pipe internal writeback pu au) ...): pan_blendable_formats' entries on ARCH, in the file's order"
    (let ((arch (if (= arch 4) 5 arch)) (out nil))
      (dolist (e (mali-entries-on arch) (nreverse out))
        (let ((a (second e)) (m (first e)))
          (cond
            ((string= m "BFMT") (push (mali-bfmt2 (first a) (second a) (second a) 0 arch) out))
            ((string= m "BFMT2")
             (push (mali-bfmt2 (first a) (second a) (third a) (parse-integer (fourth a)) arch) out))
            ((string= m "BFMT_SRGB")
             (push (mali-bfmt2 (format nil "~A_UNORM" (first a)) "R8G8B8A8" (second a) 0 arch) out)
             (push (mali-bfmt2 (format nil "~A_SRGB" (first a)) "R8G8B8A8" (second a) 1 arch) out))
            ((string= m "BFMT_FLOAT")
             (let ((b (mali-blend-define (second a) arch)))
               (push (list (first a) (mali-enum-c "Color Buffer Internal Format" (second a) arch)
                           (mali-enum-c "Float Color Format" (second a) arch) b b)
                     out)))))))))

(defmacro mali-pixel-format (pipe)
  "the pixel format word of Gallium format PIPE on the model (pan_pipe_format's .hw), a constant"
  (let ((e (assoc pipe (mali-pixel-formats-ct) :test #'string=)))
    (unless e (error "the Mali v~D has no pixel format for ~A (pan_pipe_format)" (mali-arch) pipe))
    (second e)))

;;; ---- the core's texel formats --------------------------------------------------------------------------

(eval-when (:compile-toplevel :load-toplevel :execute)
  (defparameter *mali-format-codecs*
    '(("DXT1_RGB" "BC1_RGB") ("DXT1_RGBA" "BC1_RGBA") ("DXT1_SRGB" "BC1_RGB") ("DXT1_SRGBA" "BC1_RGBA")
      ("DXT3_RGBA" "BC2") ("DXT3_SRGBA" "BC2") ("DXT5_RGBA" "BC3") ("DXT5_SRGBA" "BC3")
      ("RGTC1_UNORM" "BC4") ("RGTC1_SNORM" "BC4_SNORM") ("RGTC2_UNORM" "BC5") ("RGTC2_SNORM" "BC5_SNORM")
      ("BPTC_RGBA_UNORM" "BC7") ("BPTC_SRGBA" "BC7") ("BPTC_RGB_FLOAT" "BC6H_SF16") ("BPTC_RGB_UFLOAT" "BC6H_UF16")
      ("ETC1_RGB8" "ETC1") ("ETC2_RGB8" "ETC2_RGB") ("ETC2_SRGB8" "ETC2_RGB") ("ETC2_RGB8A1" "ETC2_RGBA")
      ("ETC2_SRGB8A1" "ETC2_RGBA") ("ETC2_RGBA8" "ETC2_EAC_RGBA") ("ETC2_SRGBA8" "ETC2_EAC_RGBA")
      ("ETC2_R11_UNORM" "EAC_R") ("ETC2_R11_SNORM" "EAC_R_SNORM") ("ETC2_RG11_UNORM" "EAC_RG")
      ("ETC2_RG11_SNORM" "EAC_RG_SNORM") ("R9G9B9E5_FLOAT" "E5B9G9R9"))
    "(pipe codec): the compressed (and shared-exponent) Gallium formats and the codec vk/format.lisp names")

  (defun mali-split (s c)
    (let ((out nil) (start 0))
      (loop for p = (position c s :start start)
            do (push (subseq s start p) out)
               (if p (setq start (1+ p)) (return)))
      (nreverse out)))

  (defun mali-channel-kind (ch srgb alpha)
    "u_format.yaml's channel CH (UN8, F32, X24 ...): (bits kind), kind nil for padding, :fixed for H"
    (let* ((p (position-if #'digit-char-p ch)) (ty (subseq ch 0 p)) (bits (parse-integer ch :start p)))
      (list bits
            (cond ((string= ty "UN") (if (and srgb (not alpha)) 'srgb 'unorm))
                  ((string= ty "SN") 'snorm) ((string= ty "UP") 'uint) ((string= ty "SP") 'sint)
                  ((string= ty "U") 'uscaled) ((string= ty "S") 'sscaled)
                  ((string= ty "F") (if (< bits 16) 'ufloat 'sfloat))
                  ((string= ty "X") nil) ((string= ty "H") :fixed)
                  (t (error "u_format.yaml channel ~A: the type ~A" ch ty))))))

  (defun mali-pipe-texfmt (name plist)
    "(:words words channels) or (:codec codec block channels) of Gallium format NAME, or (:none why)"
    (let* ((layout (getf plist :layout)) (cs (getf plist :colorspace)) (block (getf plist :block))
           (sw (getf plist :swizzles)) (zs (string= cs "ZS")) (codec (assoc name *mali-format-codecs* :test #'string=))
           (pos (mapcar (lambda (s) (position s '("X" "Y" "Z" "W") :test #'string=)) sw)))
      (flet ((channels (names)
               (if zs (list (if (find 'd names) 'd 0) (if (find 's names) 's 0) 0 1)
                   (mapcar (lambda (s p) (cond (p (nth p names)) ((string= s "1") 1) (t 0))) sw pos))))
        (cond
          (codec
           (list :codec (second codec)
                 (list (first block) (second block)
                       (/ (reduce #'+ (mapcar (lambda (c) (first (mali-channel-kind c nil nil))) (getf plist :channels))) 8))
                 (channels '(r g b a))))
          ((string= layout "astc")
           (cond ((/= (third block) 1) (list :none "a 3D ASTC block: texfmt's blocks are 2D"))
                 ((search "FLOAT" name) (list :none "HDR ASTC: the core's ASTC codecs are LDR (vk/format.lisp)"))
                 (t (list :codec (format nil "ASTC_~Dx~D" (first block) (second block)) (list (first block) (second block) 16)
                          (channels '(r g b a))))))
          ((not (member layout '("plain" "other") :test #'string=))
           (list :none (format nil "the layout ~A (u_format.yaml): subsampled or in planes, no texel format" layout)))
          (t
           (let* ((chs (getf plist :channels))
                  (fields (loop for c in chs for i from 0
                                for k = (mali-channel-kind c (string= cs "SRGB") (eql (position i pos) 3))
                                collect (list (cond ((null (second k)) 'x)
                                                    (zs (case (position i pos) (0 'd) (1 's) (t 'x)))
                                                    (t (let ((p (position i pos))) (if p (nth p '(r g b a)) 'x))))
                                              (first k)
                                              (or (second k) 'unorm))))
                  (w (second (first fields))))
             (cond
               ((find :fixed fields :key #'third) (list :none "fixed point: texfmt has no fixed-point kind"))
               ((and (= (mod w 8) 0) (every (lambda (f) (= (second f) w)) fields) (not zs))
                (list :words (mapcar (lambda (f) (list w f)) fields) (channels (mapcar #'first fields))))
               (t
                (let ((words nil) (cur nil) (sum 0) (total (reduce #'+ (mapcar #'second fields))))
                  (dolist (f fields)
                    (push f cur) (incf sum (second f))
                    (when (= sum 32) (push (cons 32 cur) words) (setq cur nil sum 0)))
                  (when cur
                    (unless (and (null words) (member sum '(8 16 24)))
                      (error "u_format.yaml ~A: channels ~S are no words of 32 bits (~D in all)" name chs total))
                    (push (cons sum cur) words))
                  (list :words (nreverse words) (channels (mapcar #'first fields))))))))))))

  (defun mali-format-rows ()
    "((pipe code texfmt usage) ...) of the model's pan_pipe_format, and ((pipe . why) ...) of those left out"
    (let ((rows nil) (none nil))
      (dolist (e (mali-pixel-formats-ct))
        (let* ((pipe (first e)) (bind (third e)) (p (assoc pipe *mali-pipe-formats* :test #'string=)))
          (unless (string= pipe "NONE")
            (unless p (error "gen/formats.lisp has no u_format.yaml entry of ~A" pipe))
            (let ((tf (mali-pipe-texfmt pipe (cdr p))))
              (if (eq (first tf) :none)
                  (push (cons pipe (second tf)) none)
                  (push (list pipe (+ +mali-format-base+ (position p *mali-pipe-formats*)) tf
                              (loop for (bit u) in '((3 :vertex) (2 :texture) (1 :color) (0 :depth) (4 :storage)
                                                     (5 :texel-buffer))
                                    when (logbitp bit bind) collect u))
                        rows))))))
      (values (nreverse rows) (nreverse none))))

  (defun mali-formats-not-described () (nth-value 1 (mali-format-rows)))

  (defun mali-format-sym (pipe) (intern (format nil "MALI-~A" (substitute #\- #\_ pipe)) :isa.mali)))

(defmacro define-mali-formats ()
  `(progn
     ,@(mapcar (lambda (r)
                 (destructuring-bind (pipe code tf usage) r
                   (if (eq (first tf) :codec)
                       `(texfmt-register :name ',(mali-format-sym pipe) :code ,code :host t :codec ,(second tf)
                                         :block ',(third tf) :channels ',(fourth tf) :usage ',usage
                                         :props '(:endian :little))
                       `(texfmt-register :name ',(mali-format-sym pipe) :code ,code :host t :words ',(second tf)
                                         :channels ',(third tf) :usage ',usage :props '(:endian :little)))))
               (mali-format-rows))))

(eval-when (:compile-toplevel :load-toplevel :execute)
  (define-mali-formats))

(defmacro mali-format-code (pipe)
  "the code of Gallium format PIPE's texel format on the model, a constant"
  (let ((r (find pipe (mali-format-rows) :key #'first :test #'string=)))
    (unless r (error "the Mali v~D has no texel format for ~A (mali-formats-not-described)" (mali-arch) pipe))
    (second r)))
