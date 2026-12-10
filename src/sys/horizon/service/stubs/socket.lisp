;;;; socket.lisp - the IPC declarations of socket's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::socket::resolver::IPrivateResolver" :services ("dns:priv") :fallback "stub_ok")

(defipc-command "nn::socket::resolver::IPrivateResolver" 0 "Cmd0"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IPrivateResolver" 1 "Cmd1"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IPrivateResolver" 2 "Cmd2"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IResolver" 0 "SetDnsAddressesPrivateRequest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IResolver" 1 "GetDnsAddressPrivateRequest"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IResolver" 7 "GetNameInfoRequest"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x6) (buf2 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IResolver" 13 "GetNameInfoRequestWithOptions"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5) (buf1 #x6) (buf2 #x6) (buf3 #x21))
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :unsorted t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::resolver::IResolver" 15 "ResolverGetOptionRequest"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :outs ((out-raw (bytes #xC 4)))
  :unserved t :unsorted t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 28 "GetResourceStatistics"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x22) (buf1 #x21))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 29 "RecvMMsg"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 30 "SendMMsg"
  :args ((in-raw (bytes #xC 4)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 34 "GetSocketStatistics"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x22))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 35 "NifIoctl"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x21) (buf1 #x22))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 37 "SetSocketBufferAttribute"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 38 "Cmd38"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 39 "NoSfEventFd"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 40 "ShutdownAllSockets_40"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x21))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 41 "Cmd41"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :out-handles ((out-handle0 copy) (out-handle1 copy) (out-handle2 copy) (out-handle3 copy) (out-handle4 copy) (out-handle5 copy))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 42 "SendMMsgNoMem"
  :buffers ((buf0 #x21) (buf1 #x21) (buf2 #x21) (buf3 #x21) (buf4 #x21) (buf5 #x21) (buf6 #x21) (buf7 #x21))
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 43 "RecvMMsgNoMem"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x21) (buf1 #x22) (buf2 #x22) (buf3 #x22) (buf4 #x22) (buf5 #x22) (buf6 #x22) (buf7 #x22))
  :outs ((out-raw (bytes #x24 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 200 "SetThreadCoreMask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::socket::sf::IClient" 201 "GetThreadCoreMask"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")
