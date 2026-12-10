;;;; cond-var.lisp - the nn functions of the family cond-var with no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;; Copyright 2026 the ScarletNX contributors
;;;;
;;;; Each function a DEFHOOK with no body (../hook.lisp): its prototype, and the versions it holds for; its own
;;;; code runs. First taken from ScarletNX's .hook files ([SCARLETNX]).

(in-package :sys.horizon.nn)

(defhook sync-recursive-lock "_ZNSt3__115recursive_mutex4lockEv"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-recursive-unlock "_ZNSt3__115recursive_mutex6unlockEv"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-recursive-try-lock "_ZNSt3__115recursive_mutex8try_lockEv"
  :family cond-var :ret :bool :args ((m :addr)))

(defhook sync-recursive-init "_ZNSt3__115recursive_mutexC1Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-recursive-init "_ZNSt3__115recursive_mutexC2Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-drop "_ZNSt3__115recursive_mutexD1Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-drop "_ZNSt3__115recursive_mutexD2Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-drop "_ZNSt3__118condition_variableD1Ev"
  :family cond-var :ret :void :args ((cv :addr)))

(defhook sync-drop "_ZNSt3__118condition_variableD2Ev"
  :family cond-var :ret :void :args ((cv :addr)))

(defhook sync-drop "_ZNSt3__15mutexD1Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-drop "_ZNSt3__15mutexD2Ev"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-cond-notify-all "_ZNSt3__118condition_variable10notify_allEv"
  :family cond-var :ret :void :args ((cv :addr)))

(defhook sync-cond-notify-one "_ZNSt3__118condition_variable10notify_oneEv"
  :family cond-var :ret :void :args ((cv :addr)))

(defhook sync-cond-timed-wait "_ZNSt3__118condition_variable15__do_timed_waitERNS_11unique_lockINS_5mutexEEENS_6chrono10time_pointINS5_12system_clockENS5_8durationIxNS_5ratioILl1ELl1000000000EEEEEEE"
  :family cond-var :ret :void :args ((cv :addr) (lock :addr) (ns :i64)))

(defhook sync-cond-wait "_ZNSt3__118condition_variable4waitERNS_11unique_lockINS_5mutexEEE"
  :family cond-var :ret :void :args ((cv :addr) (lock :addr)))

(defhook sync-mutex-lock "_ZNSt3__15mutex4lockEv"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-mutex-unlock "_ZNSt3__15mutex6unlockEv"
  :family cond-var :ret :void :args ((m :addr)))

(defhook sync-mutex-try-lock "_ZNSt3__15mutex8try_lockEv"
  :family cond-var :ret :bool :args ((m :addr)))

(defhook sync-pthread-cond-clockwait "pthread_cond_clockwait"
  :family cond-var :ret :i32 :args ((cv :addr) (m :addr) (clock :i32) (abstime :addr)))

(defhook sync-pthread-cond-timedwait "pthread_cond_timedwait"
  :family cond-var :ret :i32 :args ((cv :addr) (m :addr) (abstime :addr)))

(defhook sync-pthread-cond-wait "pthread_cond_wait"
  :family cond-var :ret :i32 :args ((cv :addr) (m :addr)))
