;;;; bsdsocke.lisp - the IPC declarations of bsdsocket's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 0 "SetIfUp"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 1 "SetIfUpWithEvent"
  :args ((pid pid))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 2 "CancelIf"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 3 "SetIfDown"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 4 "GetIfState"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 5 "DhcpRenew"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 6 "AddStaticArpEntry"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 7 "RemoveArpEntry"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 8 "LookupArpEntry"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 9 "LookupArpEntry2"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 10 "ClearArpEntries"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 11 "ClearArpEntries2"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 12 "PrintArpEntries"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 13 "Cmd13"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 14 "Cmd14"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :unsorted t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 15 "Cmd15"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 16 "Cmd16"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 17 "Cmd17"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 18 "Cmd18"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x6) (buf2 #x6) (buf3 #x6))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 19 "Cmd19"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 20 "Cmd20"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 21 "Cmd21"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 22 "Cmd22"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x6) (buf2 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 23 "Cmd23"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 24 "Cmd24"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 50 "Cmd50"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 51 "Cmd51"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 52 "Cmd52"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 53 "Cmd53"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 54 "Cmd54"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 55 "Cmd55"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 56 "Cmd56"
  :args ((pid pid))
  :buffers ((buf0 #x5) (buf1 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 57 "Cmd57"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 58 "Cmd58"
  :args ((pid pid))
  :buffers ((buf0 #x5))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::bsdsocket::cfg::ServerInterface" 100 "Cmd100"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")
