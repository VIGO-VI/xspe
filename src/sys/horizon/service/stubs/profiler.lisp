;;;; profiler.lisp - the IPC declarations of profiler's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::profiler::IProfiler" :fallback "stub_ok")

(defipc-command "nn::profiler::IProfiler" 0 "GetSystemEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::profiler::IProfiler" 1 "StartSignalingEvent"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::profiler::IProfiler" 2 "StopSignalingEvent"
  :unserved t :nosig t :firmware "0.0.0+")
