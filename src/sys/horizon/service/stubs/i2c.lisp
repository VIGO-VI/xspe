;;;; i2c.lisp - the IPC declarations of i2c's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::i2c::IManager" :services ("i2c") :fallback "stub_ok")
(defipc-interface "nn::i2c::ISession" :fallback "stub_ok")

(defipc-command "nn::i2c::IManager" 0 "OpenSessionForDev_2"
  :args ((in-raw (bytes #x10 8)))
  :out-objects ((out-obj0 "nn::i2c::ISession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::IManager" 1 "OpenSession_2"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::i2c::ISession"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::IManager" 2 "HasDevice"
  :unserved t :nosig t :firmware "1.0.0-5.1.0")

(defipc-command "nn::i2c::IManager" 3 "HasDeviceForDev"
  :unserved t :nosig t :firmware "1.0.0-5.1.0")

(defipc-command "nn::i2c::IManager" 4 "OpenSession2_2"
  :args ((in-raw (bytes #x4 4)))
  :out-objects ((out-obj0 "nn::i2c::ISession"))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::ISession" 0 "SendOld"
  :unserved t :nosig t :firmware "1.0.0-5.1.0")

(defipc-command "nn::i2c::ISession" 1 "ReceiveOld"
  :unserved t :nosig t :firmware "1.0.0-5.1.0")

(defipc-command "nn::i2c::ISession" 2 "ExecuteCommandListOld"
  :unserved t :nosig t :firmware "1.0.0-5.1.0")

(defipc-command "nn::i2c::ISession" 10 "Send"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::ISession" 11 "Receive"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x22))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::ISession" 12 "ExecuteCommandList"
  :buffers ((buf0 #x22) (buf1 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::i2c::ISession" 13 "SetRetryPolicy_2"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/22.5.0")
