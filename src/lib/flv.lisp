;;;; flv.lisp - FLV container: header, tag index, audio/video tag headers.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Adobe Flash Video (FLV) v1 container in guest memory, big-endian:
;;;;
;;;;   +0  signature: 'FLV' (#x46 #x4C #x56)
;;;;   +3  version (u8, usually 1)
;;;;   +4  TypeFlags (u8): bit 2 = audio present, bit 0 = video present
;;;;   +5  DataOffset (u32 BE, header size, >= 9)
;;;;
;;;; Followed by PreviousTagSize0 (u32 BE, 0) and a sequence of tags:
;;;;   +0  TagType (u8): 8 audio, 9 video, 18 script data
;;;;   +1  DataSize (u24 BE)
;;;;   +4  Timestamp (u24 BE, milliseconds)
;;;;   +7  TimestampExtended (u8, upper 8 bits of 32-bit timestamp)
;;;;   +8  StreamID (u24 BE, always 0)
;;;;   +11 Data (DataSize bytes)
;;;;   +11+DataSize PreviousTagSizeN (u32 BE, 11 + DataSize)

(in-package :lib)

;;; FLV tag types
(defconstant flv-tag-audio 8)
(defconstant flv-tag-video 9)
(defconstant flv-tag-script 18)

;;; FLV audio SoundFormat codes
(defconstant flv-aud-pcm-be 0)
(defconstant flv-aud-adpcm 1)
(defconstant flv-aud-mp3 2)
(defconstant flv-aud-pcm-le 3)
(defconstant flv-aud-nelly16 4)
(defconstant flv-aud-nelly8 5)
(defconstant flv-aud-nelly 6)
(defconstant flv-aud-g711a 7)
(defconstant flv-aud-g711u 8)
(defconstant flv-aud-aac 10)
(defconstant flv-aud-speex 11)
(defconstant flv-aud-mp3-8k 14)

;;; FLV video CodecID codes
(defconstant flv-vid-sorenson 2)
(defconstant flv-vid-screen 3)
(defconstant flv-vid-vp6 4)
(defconstant flv-vid-vp6-alpha 5)
(defconstant flv-vid-screen2 6)
(defconstant flv-vid-avc 7)

;;; FLV video FrameType codes
(defconstant flv-frame-key 1)
(defconstant flv-frame-inter 2)
(defconstant flv-frame-disposable 3)
(defconstant flv-frame-generated 4)
(defconstant flv-frame-info 5)

;;; FLV index words (u32 each)
(defconstant flv-ix-ver 0)
(defconstant flv-ix-flags 4)          ; header TypeFlags (bit 2 audio, bit 0 video)
(defconstant flv-ix-data-off 8)       ; header DataOffset
(defconstant flv-ix-duration 12)      ; max tag timestamp (ms)
(defconstant flv-ix-acodec 16)        ; first audio SoundFormat, or #xFFFFFFFF
(defconstant flv-ix-vcodec 20)        ; first video CodecID, or #xFFFFFFFF
(defconstant flv-ix-naudio 24)        ; audio tag count
(defconstant flv-ix-nvideo 28)        ; video tag count
(defconstant flv-ix-nscript 32)       ; script tag count
(defconstant flv-ix-ntags 36)         ; total tags indexed
(defconstant flv-ix-tags 40)          ; tag records table addr
(defconstant flv-ix-size 44)

;;; tag record (16 bytes each)
(defconstant flv-rec-size 16)
(defconstant flv-r-type 0)
(defconstant flv-r-ts 4)              ; 32-bit timestamp (ms)
(defconstant flv-r-ea 8)              ; guest address of tag payload
(defconstant flv-r-len 12)            ; DataSize

;;; decoded header scratch globals (avoids heap allocation)
(defparameter *flv-tag-type* 0)
(defparameter *flv-tag-ts* 0)
(defparameter *flv-tag-ea* 0)
(defparameter *flv-tag-len* 0)

(defparameter *flv-aud-fmt* 0)
(defparameter *flv-aud-rate* 0)
(defparameter *flv-aud-bits* 0)
(defparameter *flv-aud-ch* 0)
(defparameter *flv-aud-aac-type* 0)
(defparameter *flv-aud-pay-ea* 0)
(defparameter *flv-aud-pay-len* 0)

(defparameter *flv-vid-ftype* 0)
(defparameter *flv-vid-codec* 0)
(defparameter *flv-vid-avc-type* 0)
(defparameter *flv-vid-cts* 0)
(defparameter *flv-vid-pay-ea* 0)
(defparameter *flv-vid-pay-len* 0)
(defparameter *flv-avc-nal-len-size* 4)

(declaim (type u32 *flv-tag-type* *flv-tag-ts* *flv-tag-ea* *flv-tag-len*
               *flv-aud-fmt* *flv-aud-rate* *flv-aud-bits* *flv-aud-ch*
               *flv-aud-aac-type* *flv-aud-pay-ea* *flv-aud-pay-len*
               *flv-vid-ftype* *flv-vid-codec* *flv-vid-avc-type*
               *flv-vid-pay-ea* *flv-vid-pay-len* *flv-avc-nal-len-size*)
         (type s32 *flv-vid-cts*))

(defun flv-be24 (ea)
  "read big-endian unsigned 24-bit integer at EA"
  (declare (type u32 ea))
  (logior (ash (mem-read 8 ea) 16)
          (ash (mem-read 8 (+ ea 1)) 8)
          (mem-read 8 (+ ea 2))))

(defun flv-be32 (ea)
  "read big-endian unsigned 32-bit integer at EA"
  (declare (type u32 ea))
  (logior (ash (mem-read 8 ea) 24)
          (ash (mem-read 8 (+ ea 1)) 16)
          (ash (mem-read 8 (+ ea 2)) 8)
          (mem-read 8 (+ ea 3))))

(defun flv-rate-hz (code)
  "sample rate in Hz for FLV audio SoundRate CODE (0..3)"
  (declare (type u32 code))
  (cond ((= code 0) 5512)
        ((= code 1) 11025)
        ((= code 2) 22050)
        (t 44100)))

(defun flv-parse-header (ea size ix)
  "validate FLV header at EA (SIZE bytes) and store version, flags and data offset at IX"
  (declare (type u32 ea size ix))
  (when (< size 9) (return-from flv-parse-header fmt-e-format))
  (when (or (/= (mem-read 8 ea) #x46)
            (/= (mem-read 8 (+ ea 1)) #x4C)
            (/= (mem-read 8 (+ ea 2)) #x56))
    (return-from flv-parse-header fmt-e-format))
  (let ((ver (mem-read 8 (+ ea 3)))
        (flags (mem-read 8 (+ ea 4)))
        (doff (flv-be32 (+ ea 5))))
    (declare (type u32 ver flags doff))
    (when (or (< doff 9) (> doff size))
      (return-from flv-parse-header fmt-e-format))
    (mem-write 32 (+ ix flv-ix-ver) ver)
    (mem-write 32 (+ ix flv-ix-flags) flags)
    (mem-write 32 (+ ix flv-ix-data-off) doff)
    fmt-ok))

(defun flv-read-tag (pos end)
  "read one FLV tag at POS (bounded by END) into *FLV-TAG-* -> next tag offset or 0 on error/EOF"
  (declare (type u32 pos end))
  (when (> (+ pos 11) end) (return-from flv-read-tag 0))
  (let* ((tt (mem-read 8 pos))
         (dsz (flv-be24 (+ pos 1)))
         (ts-lo (flv-be24 (+ pos 4)))
         (ts-hi (mem-read 8 (+ pos 7)))
         (ts (logior (ash ts-hi 24) ts-lo))
         (pay (+ pos 11))
         (after (+ pay dsz)))
    (declare (type u32 tt dsz ts-lo ts-hi ts pay after))
    (when (or (< after pay) (> after end))
      (return-from flv-read-tag 0))
    (setq *flv-tag-type* tt
          *flv-tag-ts* ts
          *flv-tag-ea* pay
          *flv-tag-len* dsz)
    (if (<= (+ after 4) end)
        (+ after 4)
        after)))

(defun flv-parse-audio-hdr (ea len)
  "parse FLV audio tag header at EA (LEN bytes) into *FLV-AUD-* -> FMT-OK or FMT-E-FORMAT"
  (declare (type u32 ea len))
  (when (< len 1) (return-from flv-parse-audio-hdr fmt-e-format))
  (let* ((b (mem-read 8 ea))
         (fmt (ash b -4))
         (rate (flv-rate-hz (logand (ash b -2) 3)))
         (bits (if (/= (logand b 2) 0) 16 8))
         (ch (if (/= (logand b 1) 0) 2 1)))
    (declare (type u32 b fmt rate bits ch))
    (setq *flv-aud-fmt* fmt
          *flv-aud-rate* rate
          *flv-aud-bits* bits
          *flv-aud-ch* ch
          *flv-aud-aac-type* 0)
    (if (= fmt flv-aud-aac)
        (progn
          (when (< len 2) (return-from flv-parse-audio-hdr fmt-e-format))
          (setq *flv-aud-aac-type* (mem-read 8 (+ ea 1))
                *flv-aud-pay-ea* (+ ea 2)
                *flv-aud-pay-len* (- len 2)))
        (setq *flv-aud-pay-ea* (+ ea 1)
              *flv-aud-pay-len* (- len 1)))
    fmt-ok))

(defun flv-parse-video-hdr (ea len)
  "parse FLV video tag header at EA (LEN bytes) into *FLV-VID-* -> FMT-OK or FMT-E-FORMAT"
  (declare (type u32 ea len))
  (when (< len 1) (return-from flv-parse-video-hdr fmt-e-format))
  (let* ((b (mem-read 8 ea))
         (ft (ash b -4))
         (cid (logand b 15)))
    (declare (type u32 b ft cid))
    (setq *flv-vid-ftype* ft
          *flv-vid-codec* cid
          *flv-vid-avc-type* 0
          *flv-vid-cts* 0)
    (if (= cid flv-vid-avc)
        (progn
          (when (< len 5) (return-from flv-parse-video-hdr fmt-e-format))
          (let ((pkt (mem-read 8 (+ ea 1)))
                (cts-u (flv-be24 (+ ea 2))))
            (declare (type u32 pkt cts-u))
            (setq *flv-vid-avc-type* pkt
                  *flv-vid-cts* (sext 32 (if (/= (logand cts-u #x800000) 0)
                                             (logior cts-u #xFF000000)
                                             cts-u))
                  *flv-vid-pay-ea* (+ ea 5)
                  *flv-vid-pay-len* (- len 5))))
        (setq *flv-vid-pay-ea* (+ ea 1)
              *flv-vid-pay-len* (- len 1)))
    fmt-ok))

(defun flv-index (ea size ix ix-room)
  "index FLV container at EA (SIZE bytes) into IX (IX-ROOM bytes) -> FMT-OK or error"
  (declare (type u32 ea size ix ix-room))
  (when (< ix-room flv-ix-size) (return-from flv-index fmt-e-space))
  (let ((rc (flv-parse-header ea size ix)))
    (declare (type s32 rc))
    (when (/= rc fmt-ok) (return-from flv-index rc)))
  (let* ((doff (mem-read 32 (+ ix flv-ix-data-off)))
         (end (+ ea size))
         (pos (+ ea doff))
         (tbl (+ ix flv-ix-size))
         (tbl-end (+ ix ix-room))
         (ntags 0) (naudio 0) (nvideo 0) (nscript 0)
         (dur 0)
         (acodec #xFFFFFFFF)
         (vcodec #xFFFFFFFF))
    (declare (type u32 doff end pos tbl tbl-end ntags naudio nvideo nscript dur acodec vcodec))
    (when (<= (+ pos 4) end)
      (setq pos (+ pos 4)))   ; skip PreviousTagSize0
    (loop while (< pos end) do
      (let ((next (flv-read-tag pos end)))
        (declare (type u32 next))
        (when (= next 0) (return))
        (when (> (+ tbl flv-rec-size) tbl-end)
          (return-from flv-index fmt-e-space))
        (let ((tt *flv-tag-type*)
              (ts *flv-tag-ts*)
              (pea *flv-tag-ea*)
              (plen *flv-tag-len*))
          (declare (type u32 tt ts pea plen))
          (mem-write 32 (+ tbl flv-r-type) tt)
          (mem-write 32 (+ tbl flv-r-ts) ts)
          (mem-write 32 (+ tbl flv-r-ea) pea)
          (mem-write 32 (+ tbl flv-r-len) plen)
          (setq tbl (+ tbl flv-rec-size)
                ntags (+ ntags 1))
          (when (> ts dur) (setq dur ts))
          (cond
            ((= tt flv-tag-audio)
             (setq naudio (+ naudio 1))
             (when (and (= acodec #xFFFFFFFF) (>= plen 1))
               (setq acodec (ash (mem-read 8 pea) -4))))
            ((= tt flv-tag-video)
             (setq nvideo (+ nvideo 1))
             (when (and (= vcodec #xFFFFFFFF) (>= plen 1))
               (setq vcodec (logand (mem-read 8 pea) 15))))
            ((= tt flv-tag-script)
             (setq nscript (+ nscript 1)))))
        (setq pos next)))
    (mem-write 32 (+ ix flv-ix-duration) dur)
    (mem-write 32 (+ ix flv-ix-acodec) acodec)
    (mem-write 32 (+ ix flv-ix-vcodec) vcodec)
    (mem-write 32 (+ ix flv-ix-naudio) naudio)
    (mem-write 32 (+ ix flv-ix-nvideo) nvideo)
    (mem-write 32 (+ ix flv-ix-nscript) nscript)
    (mem-write 32 (+ ix flv-ix-ntags) ntags)
    (mem-write 32 (+ ix flv-ix-tags) (+ ix flv-ix-size))
    fmt-ok))

(defun flv-tag-at (ix i)
  "address of FLV tag record I in index IX, or 0 if out of range"
  (declare (type u32 ix i))
  (if (>= i (mem-read 32 (+ ix flv-ix-ntags)))
      0
      (+ (mem-read 32 (+ ix flv-ix-tags)) (* i flv-rec-size))))

(defun flv-write-start-code (dst)
  "write 4-byte Annex B start code 00 00 00 01 at DST"
  (declare (type u32 dst))
  (mem-write 8 dst 0)
  (mem-write 8 (+ dst 1) 0)
  (mem-write 8 (+ dst 2) 0)
  (mem-write 8 (+ dst 3) 1)
  4)

(defun flv-avc-config-to-annexb (ea len dst dst-cap)
  "convert AVCDecoderConfigurationRecord at EA (LEN bytes) to Annex B SPS/PPS at DST -> bytes written or negative FMT-E-*"
  (declare (type u32 ea len dst dst-cap))
  (when (< len 7) (return-from flv-avc-config-to-annexb fmt-e-format))
  (when (/= (mem-read 8 ea) 1) (return-from flv-avc-config-to-annexb fmt-e-format))
  (let* ((nls (+ 1 (logand (mem-read 8 (+ ea 4)) 3)))
         (nsps (logand (mem-read 8 (+ ea 5)) #x1F))
         (p (+ ea 6))
         (end (+ ea len))
         (out 0))
    (declare (type u32 nls nsps p end out))
    (setq *flv-avc-nal-len-size* nls)
    (dotimes (i nsps)
      (when (> (+ p 2) end) (return-from flv-avc-config-to-annexb fmt-e-format))
      (let ((slen (logior (ash (mem-read 8 p) 8) (mem-read 8 (+ p 1)))))
        (declare (type u32 slen))
        (setq p (+ p 2))
        (when (or (= slen 0) (> (+ p slen) end))
          (return-from flv-avc-config-to-annexb fmt-e-format))
        (when (> (+ out 4 slen) dst-cap)
          (return-from flv-avc-config-to-annexb fmt-e-space))
        (flv-write-start-code (+ dst out))
        (setq out (+ out 4))
        (dotimes (j slen)
          (mem-write 8 (+ dst out j) (mem-read 8 (+ p j))))
        (setq out (+ out slen)
              p (+ p slen))))
    (when (>= p end) (return-from flv-avc-config-to-annexb fmt-e-format))
    (let ((npps (mem-read 8 p)))
      (declare (type u32 npps))
      (setq p (+ p 1))
      (dotimes (i npps)
        (when (> (+ p 2) end) (return-from flv-avc-config-to-annexb fmt-e-format))
        (let ((plen (logior (ash (mem-read 8 p) 8) (mem-read 8 (+ p 1)))))
          (declare (type u32 plen))
          (setq p (+ p 2))
          (when (or (= plen 0) (> (+ p plen) end))
            (return-from flv-avc-config-to-annexb fmt-e-format))
          (when (> (+ out 4 plen) dst-cap)
            (return-from flv-avc-config-to-annexb fmt-e-space))
          (flv-write-start-code (+ dst out))
          (setq out (+ out 4))
          (dotimes (j plen)
            (mem-write 8 (+ dst out j) (mem-read 8 (+ p j))))
          (setq out (+ out plen)
                p (+ p plen)))))
    (sext 32 out)))

(defun flv-avc-nalus-to-annexb (ea len nal-len-size dst dst-cap)
  "convert length-prefixed AVCC NALUs at EA (LEN bytes) to Annex B at DST -> bytes written or negative FMT-E-*"
  (declare (type u32 ea len nal-len-size dst dst-cap))
  (when (or (= nal-len-size 0) (> nal-len-size 4))
    (return-from flv-avc-nalus-to-annexb fmt-e-format))
  (let ((p ea)
        (end (+ ea len))
        (out 0))
    (declare (type u32 p end out))
    (loop while (< p end) do
      (when (> (+ p nal-len-size) end)
        (return-from flv-avc-nalus-to-annexb fmt-e-format))
      (let ((nlen 0))
        (declare (type u32 nlen))
        (dotimes (k nal-len-size)
          (setq nlen (logior (ash nlen 8) (mem-read 8 (+ p k)))))
        (setq p (+ p nal-len-size))
        (when (or (= nlen 0) (> (+ p nlen) end))
          (return-from flv-avc-nalus-to-annexb fmt-e-format))
        (when (> (+ out 4 nlen) dst-cap)
          (return-from flv-avc-nalus-to-annexb fmt-e-space))
        (flv-write-start-code (+ dst out))
        (setq out (+ out 4))
        (dotimes (j nlen)
          (mem-write 8 (+ dst out j) (mem-read 8 (+ p j))))
        (setq out (+ out nlen)
              p (+ p nlen))))
    (sext 32 out)))
