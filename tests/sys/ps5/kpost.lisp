;;;; kpost.lisp - libkernel's PS5 second names through the HLE: limits, sysconf and sysctl, signals' sets,
;;;; kernel and named semaphores, timers, a barrier and a spin lock of one thread, bytes, a jump.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Each line: the call and RAX (a POSIX call's -1 with errno after it), then what it wrote.

(in-package :sys.orbis)

(defconstant +t-mem+ #x00100000)

(defmacro t-k (nid name a0 &optional (a1 0) (a2 0) (a3 0))
  "run the HLE function of NID (\"#\" and eleven characters) with A0..A3; say NAME and RAX -> RAX"
  (let ((f (intern (format nil "HLE/NID-~16,'0X" (nid-of-string (subseq nid 1))) :sys.orbis)))
    `(let ((c *cpu*))
       (setf (gpr 7) ,a0 (gpr 6) ,a1 (gpr 2) ,a2 (gpr 1) ,a3 (gpr 0) #xDEAD)
       (mem-write 32 (errno-ea) 0 :le)
       (,f c)
       (if (= (gpr 0) #xFFFFFFFFFFFFFFFF)
           (say 0 ,name " -1 errno " (udec (mem-read 32 (errno-ea) :le)))
           (say 0 ,name " " (hex (gpr 0) 1)))
       (gpr 0))))

(defmacro t-cstr (ea s) `(let ((e ,ea)) (mem-write 8 (+ e (put-literal e ,s)) 0) e))

(define-entry main "main" ()
  (stage-reset)
  (let ((a (+ +t-mem+ #x100)) (b (+ +t-mem+ #x200)) (nm (+ +t-mem+ #x300)) (big (+ +t-mem+ #x1000)))
    ;; limits and ids
    (t-k "#b5gKuAEIbZw" "getrlimit" 3 a) (say 0 "  stack " (hex (mem-read 64 a :le) 1) " " (hex (mem-read 64 (+ a 8) :le) 1))
    (mem-write 64 a 16 :le) (mem-write 64 (+ a 8) 32 :le)
    (t-k "#N8pPsewRGVc" "setrlimit" 8 a) (t-k "#55ZaDxTc6I4" "getdtablesize" 0)
    (t-k "#N8pPsewRGVc" "setrlimit" 0 a)
    (t-k "#b5gKuAEIbZw" "getrlimit" 15 a)
    (t-k "#DFGC3efQj7Q" "setuid" 0) (t-k "#DFGC3efQj7Q" "setuid" 5)
    (t-k "#Ss4ptSsFhGY" "getgroups" 0 0)
    (t-k "#+zoOBY1nffw" "getpriority" 0 0) (t-k "#+zoOBY1nffw" "getpriority" 0 7) (t-k "#AKUMyu2XWfQ" "setpriority" 0 0 #xFFFFFFFF)
    (t-k "#Hq6XqZQTPtE" "waitpid" #xFFFFFFFF a 0)
    ;; sysconf and sysctl
    (t-k "#m7q-2YaoLHU" "sysconf" 47) (t-k "#m7q-2YaoLHU" "sysconf" 8) (t-k "#m7q-2YaoLHU" "sysconf" 7) (t-k "#m7q-2YaoLHU" "sysconf" 9999)
    (mem-write 64 b 64 :le)
    (when (= (t-k "#1MJ3BXsaRdQ" "sysctlbyname" (t-cstr nm "kern.ostype") a b) 0)
      (say 0 "  " (text a (cstr-len a 64)) " " (udec (mem-read 64 b :le))))
    (t-k "#1MJ3BXsaRdQ" "sysctlbyname" (t-cstr nm "hw.pagesize") 0 b) (say 0 "  length " (udec (mem-read 64 b :le)))
    (mem-write 64 b 2 :le)
    (t-k "#1MJ3BXsaRdQ" "sysctlbyname" (t-cstr nm "kern.ostype") a b) (say 0 "  " (udec (mem-read 64 b :le)))
    (t-k "#1MJ3BXsaRdQ" "sysctlbyname" (t-cstr nm "kern.nothing") a b)
    (mem-write 64 b 8 :le)
    (t-k "#1MJ3BXsaRdQ" "sysctlbyname" (t-cstr nm "machdep.tsc_freq") a b) (say 0 "  " (udec (mem-read 64 a :le)))
    (mem-write 64 b 4 :le)
    (t-k "#QHAPxuIhPxc" "sysctlnametomib" (t-cstr nm "hw.ncpu") a b)
    (say 0 "  " (udec (mem-read 32 a :le)) "." (udec (mem-read 32 (+ a 4) :le)) " " (udec (mem-read 64 b :le)))
    ;; signals
    (mem-write 128 a 0 :le) (mem-write 32 (+ a 4) 2 :le)
    (t-k "#v1Bq9zuNfH4" "sigismember" a 34) (t-k "#v1Bq9zuNfH4" "sigismember" a 33) (t-k "#v1Bq9zuNfH4" "sigismember" a 0)
    (t-k "#kKxziwcGmGA" "kill" 1 0) (t-k "#kKxziwcGmGA" "kill" 77 15)
    (mem-write 64 a 0 :le) (mem-write 64 (+ a 8) 100 :le) (mem-write 32 (+ a 16) 0 :le)
    (t-k "#KHNyOgc9fKg" "sigaltstack" a 0)
    (mem-write 64 (+ a 8) #x8000 :le)
    (t-k "#KHNyOgc9fKg" "sigaltstack" a b) (say 0 "  old flags " (udec (mem-read 32 (+ b 16) :le)))
    ;; semaphores
    (t-k "#pt-qxqlVG-c" "ksem_init" a 1)
    (let ((id (mem-read 64 a :le)))
      (t-k "#4VFMJp31cOk" "ksem_trywait" id) (t-k "#4VFMJp31cOk" "ksem_trywait" id) (t-k "#mqO6fOOsPGc" "ksem_post" id)
      (t-k "#aQHnviXoRCs" "ksem_getvalue" id b) (say 0 "  " (udec (mem-read 32 b :le)))
      (t-k "#jXTDRQDx5e8" "ksem_destroy" id) (t-k "#mqO6fOOsPGc" "ksem_post" id))
    (t-k "#SJ6TVp8otwE" "sem_open" (t-cstr nm "/s1") 0)
    (let ((s (t-k "#SJ6TVp8otwE" "sem_open" (t-cstr nm "/s1") #x200 0 2)))
      (t-k "#SJ6TVp8otwE" "sem_open" (t-cstr nm "/s1") #xA00 0 2)
      (let ((s2 (t-k "#SJ6TVp8otwE" "sem_open" (t-cstr nm "/s1") 0))) (say 0 "  the same " (udec (if (= s2 s) 1 0)))))
    (t-k "#DsoEYzQidbA" "sem_unlink" (t-cstr nm "/s1")) (t-k "#DsoEYzQidbA" "sem_unlink" (t-cstr nm "/s1"))
    ;; timers
    (t-k "#Xe1ftp58qlM" "ktimer_create" 1 0 a)
    (t-k "#Xe1ftp58qlM" "ktimer_create" 4 0 a)
    (let ((id (mem-read 32 a :le)))
      (guest-zero big 32) (mem-write 64 (+ big 16) 5 :le)
      (t-k "#GY5jxDjP+hs" "ktimer_settime" id 0 big 0)
      (t-k "#XowbUFnZaYg" "ktimer_gettime" id b) (say 0 "  left about " (udec (mem-read 64 (+ b 16) :le)) " s")
      (t-k "#kay6LerKJ7Y" "ktimer_delete" id) (t-k "#kay6LerKJ7Y" "ktimer_delete" id))
    ;; one thread's barrier and spin lock
    (t-k "#g-Nkjng0Bxc" "pthread_barrier_init" a 0 1) (t-k "#z6TQYDBFw0o" "pthread_barrier_wait" a) (t-k "#5+quzghHrio" "pthread_barrier_destroy" a)
    (t-k "#xoKMO0Wil24" "pthread_spin_init" a 0) (t-k "#4vlwSHIcG6Q" "pthread_spin_lock" a) (t-k "#MrEdxipuq0I" "pthread_spin_trylock" a)
    (t-k "#qoQsfG080AY" "pthread_spin_destroy" a) (t-k "#W9AxpeVtHEY" "pthread_spin_unlock" a) (t-k "#qoQsfG080AY" "pthread_spin_destroy" a)
    ;; bytes and addresses
    (t-k "#wCJcyRqo+Tg" "htons" #x1234) (t-k "#MmaYz6IroGU" "htonl" #x12345678)
    (mem-write 32 a #x0100007F :le)
    (when (/= (t-k "#ODvlkW5fEIc" "inet_ntop" 2 a b 16) 0) (say 0 "  " (text b (cstr-len b 16))))
    (t-k "#ODvlkW5fEIc" "inet_ntop" 2 a b 4))
  nil)
#-ctil (main)
