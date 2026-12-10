;;;; imf.lisp - the IPC declarations of imf's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::imf::IClientService" :fallback "stub_ok") ; ounceOnly
(defipc-interface "nn::imf::ISession" :fallback "stub_ok") ; ounceOnly

(defipc-command "nn::imf::IClientService" 0 "CreateSession"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :handles ((handle0 copy))
  :out-objects ((out-obj0 "nn::imf::ISession"))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 0 "ReadMessage"
  :outs ((out-raw (bytes #x38 8)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 4 "SetSelection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 8 "ReadText"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 9 "WriteText"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 10 "Cmd10"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 11 "TerminateComposition"
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 20 "EnableUserWords"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 21 "DisableUserWords"
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 22 "SetUserWords"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 24 "EnableAdditionalDictionaries"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 25 "DisableAdditionalDictionaries"
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 26 "SetAdditionalDictionaries"
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 27 "Cmd27"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :handles ((handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")

(defipc-command "nn::imf::ISession" 44 "PassHidStateSet"
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns2/23.0.1")
