;;;; eupld.lisp - the IPC declarations of eupld's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::eupld::sf::IControl" :services ("eupld:c") :fallback "stub_ok")
(defipc-interface "nn::eupld::sf::IRequest" :services ("eupld:r") :fallback "stub_ok")

(defipc-command "nn::eupld::sf::IControl" 0 "SetUrl"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/22.5.0")

(defipc-command "nn::eupld::sf::IControl" 1 "ImportCrt"
  :unserved t :nosig t :firmware "1.0.0-9.2.0")

(defipc-command "nn::eupld::sf::IControl" 2 "ImportPki"
  :unserved t :nosig t :firmware "1.0.0-9.2.0")

(defipc-command "nn::eupld::sf::IControl" 3 "SetAutoUpload"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IControl" 4 "GetAutoUpload"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 0 "Initialize"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 1 "UploadAll"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 2 "UploadSelected"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 3 "GetUploadStatus"
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 4 "CancelUpload"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::eupld::sf::IRequest" 5 "GetResult"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")
