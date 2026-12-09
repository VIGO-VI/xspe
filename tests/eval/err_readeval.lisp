;; SPDX-License-Identifier: GPL-3.0-or-later
;; #. under *read-eval* nil: the reader refuses it
(let ((*read-eval* nil)) (read-from-string "#.(+ 1 2)"))
