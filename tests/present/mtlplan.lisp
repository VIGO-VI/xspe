;;;; mtlplan.lisp - the Metal buffer plan: guest memory import by the contiguous/pinned fact.
;;;; SPDX-License-Identifier: GPL-3.0-or-later

(in-package :present)

(defun mtlplan-way (n)
  (declare (type u32 n))
  (bufplan-copy-case (:mtl guest-up n) (:import "import") (:copy "copy")))

(bufplan-set-class :mtl :guest-import 0)
(format t "import off 128: ~A imported ~A wait ~A~%"
        (mtlplan-way 128)
        (if (bufplan-imported (:mtl guest)) 1 0)
        (if (bufplan-copy-obliged (:mtl guest-up) :wait-before-cpu-write) 1 0))
(bufplan-set-class :mtl :guest-import 1)
(format t "import on 128: ~A imported ~A wait ~A~%"
        (mtlplan-way 128)
        (if (bufplan-imported (:mtl guest)) 1 0)
        (if (bufplan-copy-obliged (:mtl guest-up) :wait-before-cpu-write) 1 0))
(format t "import on 4096: ~A~%" (mtlplan-way 4096))
