;;;; sys.lisp - properties of flash.system, flash.ui and other API objects that no stage state backs.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :sys.flash)

(defun sys-keep (cpu o a tag val)
  "store (TAG, VAL) as the native property named A of O, so that each read gives the same object"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a) (type u8 tag) (type u64 val))
  (isa.avm2:avm2-ent-put cpu o a (logior tag isa.avm2:+ent-hidden+) val)
  (hle-avm2-get-ret cpu tag val))

(defun sys-make (cpu o a rec)
  "the property A of O is a new instance of the class REC"
  (declare (type isa.avm2:avm2 cpu) (type u32 o a rec))
  (sys-keep cpu o a isa.avm2:+t-obj+ (wrap 64 (avm2-make-instance cpu rec))))

(defun sys-child-of (rec sup)
  "1 if the class REC is SUP or extends it"
  (declare (type u32 rec sup))
  (loop
    (when (= rec 0) (return 0))
    (when (= rec sup) (return 1))
    (setq rec (cls-word rec isa.avm2:+avm2-cls-sup+))))

(defun sys-capability (cpu a)
  "the string or number that Capabilities gives for A; the values are those of [RUFFLE] on a desktop
   -> 1, or 0"
  (declare (type isa.avm2:avm2 cpu) (type u32 a))
  (let ((s (cond ((= a (lit "language")) (lit "en"))
                 ((= a (lit "manufacturer")) (lit "Adobe Windows"))
                 ((= a (lit "os")) (lit "Windows 8"))
                 ((= a (lit "cpuArchitecture")) (lit "x86"))
                 ((= a (lit "screenColor")) (lit "color"))
                 ((= a (lit "touchscreenType")) (lit "none"))
                 ((= a (lit "maxLevelIDC")) (lit "5.1"))
                 (t 0))))
    (declare (type u32 s))
    (cond
      ((/= s 0) (hle-avm2-get-ret cpu isa.avm2:+t-str+ (wrap 64 s)))
      ((= a (lit "pixelAspectRatio")) (hle-avm2-get-ret cpu isa.avm2:+t-num+ (fconst :f64 1.0)))
      ((= a (lit "screenDPI")) (hle-avm2-get-ret cpu isa.avm2:+t-num+ (fconst :f64 72.0)))
      ((= a (lit "screenResolutionX"))
       (hle-avm2-get-ret cpu isa.avm2:+t-num+ (int-to-f :f64 :rne *flash-stage-w*)))
      ((= a (lit "screenResolutionY"))
       (hle-avm2-get-ret cpu isa.avm2:+t-num+ (int-to-f :f64 :rne *flash-stage-h*)))
      ((or (= a (lit "hasAudio")) (= a (lit "hasMP3")) (= a (lit "hasEmbeddedVideo"))
           (= a (lit "hasStreamingAudio")) (= a (lit "hasStreamingVideo")) (= a (lit "hasAudioEncoder"))
           (= a (lit "hasVideoEncoder")) (= a (lit "hasIME")) (= a (lit "hasTLS"))
           (= a (lit "supports32BitProcesses")) (= a (lit "supports64BitProcesses")))
       (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 1))
      ((or (= a (lit "playerType")) (= a (lit "version"))) 0)
      (t (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 0)))))

(defun hle-sys-get (cpu tag val a)
  "the native property named by the atom A of (TAG, VAL) -> 1, or 0 for one that is not here"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a))
  (let ((o (wrap 32 val)) (rec 0))
    (declare (type u32 o rec))
    (when (= tag isa.avm2:+t-cls+)
      (return-from hle-sys-get
        (cond
          ((= o (api-class "Capabilities")) (sys-capability cpu a))
          ;; no browser page is around the movie
          ((and (= o (api-class "ExternalInterface")) (= a (lit "available")))
           (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 0))
          ((and (= o (api-class "ApplicationDomain")) (= a (lit "MIN_DOMAIN_MEMORY_LENGTH")))
           (hle-avm2-get-ret cpu isa.avm2:+t-uint+ 1024))
          ((and (or (= o (api-class "ApplicationDomain")) (= o (api-class "SecurityDomain")))
                (= a (lit "currentDomain")))
           (sys-make cpu (isa.avm2:avm2-holder cpu tag val) a o))
          (t 0))))
    (when (or (/= tag isa.avm2:+t-obj+) (= o 0)) (return-from hle-sys-get 0))
    (setq rec (avm2-obj-cls o))
    (cond
      ((= (sys-child-of rec (api-class "ContextMenu")) 1)
       (cond ((= a (lit "customItems")) (sys-make cpu o a *hle-array-class*))
             ((= a (lit "builtInItems")) (sys-make cpu o a (api-class "ContextMenuBuiltInItems")))
             ((= a (lit "clipboardItems")) (sys-make cpu o a (api-class "ContextMenuClipboardItems")))
             (t 0)))
      ((= rec (api-class "ContextMenuBuiltInItems")) (hle-avm2-get-ret cpu isa.avm2:+t-bool+ 1))
      ((and (= a (lit "contextMenu")) (= (sys-child-of rec (api-class "InteractiveObject")) 1))
       (hle-avm2-get-ret cpu isa.avm2:+t-null+ 0))
      ((and (= a (lit "uncaughtErrorEvents"))
            (or (= rec (api-class "Loader")) (= rec (api-class "LoaderInfo"))))
       (sys-make cpu o a (api-class "UncaughtErrorEvents")))
      ((and (= a (lit "applicationDomain")) (= rec (api-class "LoaderInfo")))
       (sys-make cpu o a (api-class "ApplicationDomain")))
      ((and (= a (lit "sharedEvents")) (= rec (api-class "LoaderInfo")))
       (sys-make cpu o a *hle-event-class*))
      ((and (= a (lit "domain")) (= rec (api-class "LocalConnection")))
       (hle-avm2-get-ret cpu isa.avm2:+t-str+ (wrap 64 (lit "localhost"))))
      (t 0))))

(defun hle-sys-call (cpu tag val a nargs retp)
  "the native method named by the atom A of (TAG, VAL) -> 1, or 0 for one that is not here"
  (declare (type isa.avm2:avm2 cpu) (type u8 tag) (type u64 val) (type u32 a nargs retp))
  (let ((o (wrap 32 val)) (rec 0) (base (wrap 16 (- (isa.avm2:avm2-sp cpu) nargs 1))) (r 0)
        (rt isa.avm2:+t-undef+) (rv 0))
    (declare (type u32 o rec r) (type u16 base) (type u8 rt) (type u64 rv))
    (when (or (/= tag isa.avm2:+t-obj+) (= o 0)) (return-from hle-sys-call 0))
    (setq rec (avm2-obj-cls o))
    (cond
      ((and (= rec (api-class "ApplicationDomain")) (>= nargs 1)
            (or (= a (lit "getDefinition")) (= a (lit "hasDefinition"))))
       (let ((s (hle-avm2-val-to-str cpu (tag-at (+ base 1)) (val-at (+ base 1)))))
         (declare (type u32 s))
         (setq r (if (= s 0) 0 (avm2-class-by-name cpu (+ s isa.avm2:+avm2-str-data+) (hle-str-len s))))
         (when (= *vm2-err* 1) (return-from hle-sys-call 1))
         (cond ((= a (lit "hasDefinition")) (setq rt isa.avm2:+t-bool+ rv (if (= r 0) 0 1)))
               ((= r 0) (setf (isa.avm2:avm2-sp cpu) base)
                (return-from hle-sys-call (throw-ref 1065 "Variable " s " is not defined.")))
               (t (setq rt isa.avm2:+t-cls+ rv (wrap 64 r))))))
      ((and (= rec (api-class "ContextMenu")) (= a (lit "hideBuiltInItems"))) nil)
      ((and (= rec *hle-stage-class*) (= a (lit "invalidate"))) nil)
      (t (return-from hle-sys-call 0)))
    (setf (isa.avm2:avm2-sp cpu) base)
    (when (/= retp 0) (avm2-push-rt cpu rt rv))
    1))
