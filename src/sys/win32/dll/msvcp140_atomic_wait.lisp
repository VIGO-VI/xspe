;;;; msvcp140_atomic_wait.lisp - msvcp140_atomic_wait.dll, a virtual DLL: its exports, the stubs made from Wine's spec (tools/winspec).
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Patched by tools/winspec (XSPE_REGEN, cmake/win32.cmake): the header and the stubs after the line
;;;; STUBS are made again from Wine 957ac7cfa dlls/msvcp140_atomic_wait/msvcp140_atomic_wait.spec ([WINESRC]: names, ordinals, argument
;;;; kinds, forwards; facts only), the forms between them are kept. Filling a function: its form moved
;;;; above STUBS with its :ret and :args from the documentation and a body (src/sys/win32/README.md).

(in-package :sys.win32)

(defwin32-dll "msvcp140_atomic_wait.dll" :path "C:\\Windows\\System32\\msvcp140_atomic_wait.dll")

;;; STUBS (tools/winspec): 32. A stub says its name at its first call and returns 0.
(defwin32-stdcall "__std_acquire_shared_mutex_for_instance" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "__std_atomic_compare_exchange_128")
(defwin32-stub "__std_atomic_get_mutex")
(defwin32-stub "__std_atomic_has_cmpxchg16b")
(defwin32-stdcall "__std_atomic_notify_all_direct" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "__std_atomic_notify_all_indirect")
(defwin32-stdcall "__std_atomic_notify_one_direct" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "__std_atomic_notify_one_indirect")
(defwin32-stub "__std_atomic_set_api_level")
(defwin32-stdcall "__std_atomic_wait_direct" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (long3 :i64) (long4 :i64)))
(defwin32-stub "__std_atomic_wait_get_deadline")
(defwin32-stub "__std_atomic_wait_get_remaining_timeout")
(defwin32-stub "__std_atomic_wait_indirect")
(defwin32-stdcall "__std_bulk_submit_threadpool_work" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "__std_calloc_crt" :ret :u64 :args ((long1 :i64) (long2 :i64)))
(defwin32-stdcall "__std_close_threadpool_work" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_create_threadpool_work" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr) (ptr3 :addr)))
(defwin32-stdcall "__std_execution_wait_on_uchar" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
(defwin32-stdcall "__std_execution_wake_by_address_all" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_free_crt" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_parallel_algorithms_hw_threads" :ret :u64 :args ())
(defwin32-stdcall "__std_release_shared_mutex_for_instance" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_submit_threadpool_work" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_tzdb_delete_current_zone" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_tzdb_delete_leap_seconds" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stub "__std_tzdb_delete_sys_info")
(defwin32-stdcall "__std_tzdb_delete_time_zones" :ret :u64 :args ((ptr1 :addr)))
(defwin32-stdcall "__std_tzdb_get_current_zone" :ret :u64 :args ())
(defwin32-stdcall "__std_tzdb_get_leap_seconds" :ret :u64 :args ((ptr1 :addr) (ptr2 :addr)))
(defwin32-stub "__std_tzdb_get_sys_info")
(defwin32-stdcall "__std_tzdb_get_time_zones" :ret :u64 :args ())
(defwin32-stdcall "__std_wait_for_threadpool_work_callbacks" :ret :u64 :args ((ptr1 :addr) (long2 :i64)))
