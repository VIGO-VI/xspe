;;;; ssl.lisp - the IPC declarations of ssl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::ssl::sf::ISslContextForSystem" :fallback "stub_ok")

(defipc-command "nn::ssl::sf::ISslConnection" 24 "GetVerifyCertErrors"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 28 "SetDtlsSocketDescriptor"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 29 "GetDtlsHandshakeTimeout"
  :buffers ((buf0 #x6))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 30 "SetPrivateOption"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 31 "SetSrtpCiphers"
  :buffers ((buf0 #x5))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 32 "GetSrtpCipher"
  :outs ((out-raw (bytes #x2 2)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 33 "ExportKeyingMaterial"
  :buffers ((buf0 #x6) (buf1 #x5) (buf2 #x5))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 34 "SetIoTimeout"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 35 "GetIoTimeout"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 36 "GetSessionTicket"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslConnection" 37 "SetSessionTicket"
  :buffers ((buf0 #x5))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 6 "RemoveServerPki"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 7 "RemoveClientPki"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 9 "AddPolicyOid"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 10 "ImportCrl"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 11 "RemoveCrl"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 12 "ImportClientCertKeyPki"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContext" 13 "GeneratePrivateKeyAndCert"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x6) (buf2 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 0 "SetOption"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 1 "GetOption"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 2 "CreateConnection"
  :out-objects ((out-obj0 "nn::ssl::sf::ISslConnection"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 3 "GetConnectionCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 4 "ImportServerPki"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 5 "ImportClientPki"
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 6 "RemoveServerPki"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 7 "RemoveClientPki"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 8 "RegisterInternalPki"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 9 "AddPolicyOid"
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 10 "ImportCrl"
  :buffers ((buf0 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 11 "RemoveCrl"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 12 "ImportClientCertKeyPki"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 13 "GeneratePrivateKeyAndCert"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x6) (buf2 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "16.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslContextForSystem" 100 "CreateConnectionEx"
  :out-objects ((out-obj0 "nn::ssl::sf::ISslConnection"))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 4 "DebugIoctl"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 7 "SetDebugOption"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 8 "GetDebugOption"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 9 "ClearTls12FallbackFlag"
  :unserved t :firmware "14.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 10 "GetCertificateByIndex"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x6))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslService" 11 "GetTrustedCertificateCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 4 "DebugIoctl"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 7 "SetDebugOption"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 8 "GetDebugOption"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 9 "ClearTls12FallbackFlag"
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 10 "GetCertificateByIndex"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x6) (buf1 #x6))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 11 "GetTrustedCertificateCount"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 100 "CreateContextForSystem"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :out-objects ((out-obj0 "nn::ssl::sf::ISslContextForSystem"))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 101 "SetThreadCoreMask"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 102 "GetThreadCoreMask"
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::ssl::sf::ISslServiceForSystem" 103 "VerifySignature"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x5) (buf1 #x5) (buf2 #x5))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")
