;;;; tts2.lisp - libSceTextToSpeech2: speech synthesis that is opened and speaks nothing.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; [KYTYPS5] src/libs/libTextToSpeech2.cpp answers Initialize, Open, GetSpeechStatus and Cancel with
;;;; 0, so a game goes on; [ANYPS5] core/libs/prx/libSceTextToSpeech2/Export.cpp answers every public
;;;; function EOPNOTSUPP (#x8002002D) and the internal ones NOT_INITIALIZED (#x81A10004). KytyPS5's
;;;; answer is taken where it has one; Close and Terminate, the other halves of Open and Initialize,
;;;; answer 0 with them (*unverified*); a speech status is 0, nothing speaking (*unverified*: KytyPS5
;;;; writes none). Speak and GetSystemStatus are AnyPS5's refusals: nothing is said.

(in-package :sys.ps5)

(defconstant +tts2-eopnotsupp+ #x8002002D)
(defconstant +tts2-error-not-initialized+ #x81A10004)

;; (InitParameter *)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Initialize" :ret :i32 :args ((param :addr)) 0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Terminate" :ret :i32 :args () 0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Open" :ret :i32 :args ((param :addr)) 0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Close" :ret :i32 :args () 0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Cancel" :ret :i32 :args () 0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2GetSpeechStatus" :ret :i32 :args ((status :addr))
  (when (/= status 0) (mem-write 32 status 0 :le))
  0)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2Speak" :ret :i32 :args ((param :addr))
  (say 1 "texttospeech2: no speech synthesis: Speak refused")
  +tts2-eopnotsupp+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2GetSystemStatus" :ret :i32 :args ((status :addr)) +tts2-eopnotsupp+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2InitializeInt" :ret :i32 :args () +tts2-eopnotsupp+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2ConvertTextInt" :ret :i32 :args () +tts2-error-not-initialized+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2GetAudioInt" :ret :i32 :args () +tts2-error-not-initialized+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2OpenInt" :ret :i32 :args () +tts2-error-not-initialized+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2RegisterTextConversionItem" :ret :i32 :args () +tts2-error-not-initialized+)
(defhle "libSceTextToSpeech2" "sceTextToSpeech2SynthesizeInt" :ret :i32 :args () +tts2-error-not-initialized+)
