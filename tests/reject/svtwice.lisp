;; SPDX-License-Identifier: GPL-3.0-or-later
;; one struct twice in a global vector: an array element is the struct's storage, so the two would part
(in-package :core)
(defstruct sv-pt (x 0 :type (unsigned-byte 8)))
(defvar *sv-one* (make-sv-pt))
(defvar *sv-pts* (vector *sv-one* *sv-one*))
(define-entry main "main" () (host-write-dec (sv-pt-x (svref *sv-pts* 0))) (host-newline))
