;;;; flv.lisp - test FLV container header, tag indexer and audio/video header parsing.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :lib)

(defparameter *flv-sample*
  (make-array 90 :element-type '(unsigned-byte 8)
    :initial-contents
    '(;; Header: 'FLV', version 1, flags=5 (audio+video), DataOffset=9
      #x46 #x4C #x56 #x01 #x05 #x00 #x00 #x00 #x09
      ;; PreviousTagSize0 = 0
      #x00 #x00 #x00 #x00
      ;; Tag 0: script (18), DataSize=3, ts=0, ext=0, streamId=0, payload=[#x02 #x00 #x00], prev=14
      #x12 #x00 #x00 #x03 #x00 #x00 #x00 #x00 #x00 #x00 #x00
      #x02 #x00 #x00
      #x00 #x00 #x00 #x0E
      ;; Tag 1: audio (8), DataSize=4, ts=1000 (0x0003E8), ext=0, streamId=0
      ;; AAC (10 << 4 | 3 << 2 | 1 << 1 | 1 = 0xAF), pktType=0 (seq hdr), payload=[#x12 #x10]
      #x08 #x00 #x00 #x04 #x00 #x03 #xE8 #x00 #x00 #x00 #x00
      #xAF #x00 #x12 #x10
      #x00 #x00 #x00 #x0F
      ;; Tag 2: video (9), DataSize=7, ts=0x01000500 (lo=0x000500, ext=0x01), streamId=0
      ;; Keyframe (1 << 4) | AVC (7) = 0x17, pktType=1 (NALU), cts=-10 (0xFFFFF6), payload=[#x65 #x88]
      #x09 #x00 #x00 #x07 #x00 #x05 #x00 #x01 #x00 #x00 #x00
      #x17 #x01 #xFF #xFF #xF6 #x65 #x88
      #x00 #x00 #x00 #x12
      ;; Tag 3: video (9), DataSize=3, ts=0x01000600, ext=0x01, streamId=0
      ;; Inter (2 << 4) | VP6 (4) = 0x24, payload=[#x00 #xAA]
      #x09 #x00 #x00 #x03 #x00 #x06 #x00 #x01 #x00 #x00 #x00
      #x24 #x00 #xAA
      #x00 #x00 #x00 #x0E)))

(defun flv-write-sdec (v)
  (declare (type s32 v))
  (if (< v 0)
      (progn (host-write-string "-") (host-write-udec (wrap 32 (- 0 v))))
      (host-write-udec (wrap 32 v))))

(defun flv-test-hdr (name ea len)
  (let ((rc (flv-parse-header ea len #x2000)))
    (declare (type s32 rc))
    (host-write-string name) (host-write-string " ")
    (flv-write-sdec rc) (host-newline)))

(define-entry main "main" ()
  ;; valid sample
  (dotimes (i 90) (mem-write 8 (+ #x1000 i) (aref *flv-sample* i)))
  (let ((rc (flv-index #x1000 90 #x2000 512)))
    (declare (type s32 rc))
    (host-write-string "index ") (flv-write-sdec rc)
    (host-write-string " ver ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-ver)))
    (host-write-string " flags ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-flags)))
    (host-write-string " tags ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-ntags)))
    (host-write-string " a ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-naudio)))
    (host-write-string " v ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-nvideo)))
    (host-write-string " s ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-nscript)))
    (host-write-string " ac ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-acodec)))
    (host-write-string " vc ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-vcodec)))
    (host-write-string " dur ") (host-write-udec (mem-read 32 (+ #x2000 flv-ix-duration)))
    (host-newline))
  ;; audio tag 1: AAC 44100 Hz 16-bit stereo seq hdr
  (let ((rec (flv-tag-at #x2000 1)))
    (declare (type u32 rec))
    (let ((rc (flv-parse-audio-hdr (mem-read 32 (+ rec flv-r-ea)) (mem-read 32 (+ rec flv-r-len)))))
      (declare (type s32 rc))
      (host-write-string "aud ") (flv-write-sdec rc)
      (host-write-string " fmt ") (host-write-udec *flv-aud-fmt*)
      (host-write-string " rate ") (host-write-udec *flv-aud-rate*)
      (host-write-string " bits ") (host-write-udec *flv-aud-bits*)
      (host-write-string " ch ") (host-write-udec *flv-aud-ch*)
      (host-write-string " aac ") (host-write-udec *flv-aud-aac-type*)
      (host-write-string " plen ") (host-write-udec *flv-aud-pay-len*)
      (host-newline)))
  ;; video tag 2: AVC keyframe NALU, negative cts -10, extended timestamp
  (let ((rec (flv-tag-at #x2000 2)))
    (declare (type u32 rec))
    (let ((rc (flv-parse-video-hdr (mem-read 32 (+ rec flv-r-ea)) (mem-read 32 (+ rec flv-r-len)))))
      (declare (type s32 rc))
      (host-write-string "avc ") (flv-write-sdec rc)
      (host-write-string " ft ") (host-write-udec *flv-vid-ftype*)
      (host-write-string " cid ") (host-write-udec *flv-vid-codec*)
      (host-write-string " pkt ") (host-write-udec *flv-vid-avc-type*)
      (host-write-string " cts ") (flv-write-sdec *flv-vid-cts*)
      (host-write-string " plen ") (host-write-udec *flv-vid-pay-len*)
      (host-write-string " ts ") (host-write-udec (mem-read 32 (+ rec flv-r-ts)))
      (host-newline)))
  ;; video tag 3: VP6 inter frame
  (let ((rec (flv-tag-at #x2000 3)))
    (declare (type u32 rec))
    (let ((rc (flv-parse-video-hdr (mem-read 32 (+ rec flv-r-ea)) (mem-read 32 (+ rec flv-r-len)))))
      (declare (type s32 rc))
      (host-write-string "vp6 ") (flv-write-sdec rc)
      (host-write-string " ft ") (host-write-udec *flv-vid-ftype*)
      (host-write-string " cid ") (host-write-udec *flv-vid-codec*)
      (host-write-string " plen ") (host-write-udec *flv-vid-pay-len*)
      (host-newline)))
  ;; out-of-bounds tag lookup
  (host-write-string "oob ") (host-write-udec (flv-tag-at #x2000 4)) (host-newline)
  ;; refusals
  (mem-write 8 #x1000 #x58)
  (flv-test-hdr "badmagic" #x1000 90)
  (flv-test-hdr "short" #x1000 5)
  ;; AVCDecoderConfigurationRecord: ver=1, profile=0x42, compat=0, level=0x1E, nls-1=3 (4 bytes),
  ;; 1 SPS [0x67 0x42 0x00], 1 PPS [0x68 0xCE]
  (let ((cfg #x3000) (out #x3100))
    (declare (type u32 cfg out))
    (mem-write 8 cfg 1) (mem-write 8 (+ cfg 1) #x42) (mem-write 8 (+ cfg 2) 0)
    (mem-write 8 (+ cfg 3) #x1E) (mem-write 8 (+ cfg 4) #xFF)
    (mem-write 8 (+ cfg 5) #xE1) (mem-write 8 (+ cfg 6) 0) (mem-write 8 (+ cfg 7) 3)
    (mem-write 8 (+ cfg 8) #x67) (mem-write 8 (+ cfg 9) #x42) (mem-write 8 (+ cfg 10) 0)
    (mem-write 8 (+ cfg 11) 1) (mem-write 8 (+ cfg 12) 0) (mem-write 8 (+ cfg 13) 2)
    (mem-write 8 (+ cfg 14) #x68) (mem-write 8 (+ cfg 15) #xCE)
    (let ((n (flv-avc-config-to-annexb cfg 16 out 64)))
      (declare (type s32 n))
      (host-write-string "avcc ") (flv-write-sdec n)
      (host-write-string " nls ") (host-write-udec *flv-avc-nal-len-size*)
      (host-write-string " sps ") (host-write-hex (mem-read 8 (+ out 4)) 2)
      (host-write-string " pps ") (host-write-hex (mem-read 8 (+ out 11)) 2)
      (host-newline)))
  ;; two 4-byte length-prefixed NALUs: [0x65 0x88] and [0x41 0x9A 0x22]
  (let ((src #x3200) (out #x3300))
    (declare (type u32 src out))
    (mem-write 8 src 0) (mem-write 8 (+ src 1) 0) (mem-write 8 (+ src 2) 0) (mem-write 8 (+ src 3) 2)
    (mem-write 8 (+ src 4) #x65) (mem-write 8 (+ src 5) #x88)
    (mem-write 8 (+ src 6) 0) (mem-write 8 (+ src 7) 0) (mem-write 8 (+ src 8) 0) (mem-write 8 (+ src 9) 3)
    (mem-write 8 (+ src 10) #x41) (mem-write 8 (+ src 11) #x9A) (mem-write 8 (+ src 12) #x22)
    (let ((n (flv-avc-nalus-to-annexb src 13 4 out 64))
          (bad (flv-avc-nalus-to-annexb src 5 4 out 64)))
      (declare (type s32 n bad))
      (host-write-string "nalus ") (flv-write-sdec n)
      (host-write-string " n0 ") (host-write-hex (mem-read 8 (+ out 4)) 2)
      (host-write-string " n1 ") (host-write-hex (mem-read 8 (+ out 10)) 2)
      (host-write-string " bad ") (flv-write-sdec bad)
      (host-newline)))
  0)
#-ctil (main)
