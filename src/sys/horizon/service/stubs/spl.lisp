;;;; spl.lisp - the IPC declarations of spl's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::spl::detail::ICryptoInterface" :fallback "stub_ok")
(defipc-interface "nn::spl::detail::IEsInterface" :services ("spl:es") :fallback "stub_ok")
(defipc-interface "nn::spl::detail::IFsInterface" :services ("spl:fs") :fallback "stub_ok")
(defipc-interface "nn::spl::detail::ILdnInterface" :services ("spl:ldn") :fallback "stub_ok") ; ounceOnly
(defipc-interface "nn::spl::detail::IManuInterface" :services ("spl:manu") :fallback "stub_ok")
(defipc-interface "nn::spl::detail::ISslInterface" :services ("spl:ssl") :fallback "stub_ok")

(defipc-command "nn::spl::detail::ICryptoInterface" 0 "GetConfig"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 2 "GenerateAesKek"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 3 "LoadAesKey"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 4 "GenerateAesKey"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 7 "GenerateRandomBytes"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 14 "DecryptAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 15 "ComputeCtr"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 16 "ComputeCmac"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 21 "AllocateAesKeySlot"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 22 "DeallocateAesKeySlot"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 23 "GetAesKeySlotAvailableEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ICryptoInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 0 "GetConfig"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 2 "GenerateAesKek"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 3 "LoadAesKey"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 4 "GenerateAesKey"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 7 "GenerateRandomBytes"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 13 "DecryptDeviceUniqueData"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #xA) (buf1 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 14 "DecryptAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 15 "ComputeCtr"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 16 "ComputeCmac"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 17 "LoadEsDeviceKey"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 18 "PrepareEsTitleKey"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9) (buf1 #x9) (buf2 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 20 "PrepareCommonEsTitleKey"
  :args ((in-raw (bytes #x14 4)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 21 "AllocateAesKeySlot"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 22 "DeallocateAesKeySlot"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 23 "GetAesKeySlotAvailableEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 28 "DecryptAndStoreDrmDeviceCertKey"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 29 "ModularExponentiateWithDrmDeviceCertKey"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 31 "PrepareEsArchiveKey"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9) (buf1 #x9) (buf2 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 32 "LoadPreparedAesKey"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IEsInterface" 33 "Cmd33"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9) (buf1 #x9) (buf2 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 0 "GetConfig"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 2 "GenerateAesKek"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 3 "LoadAesKey"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 4 "GenerateAesKey"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 7 "GenerateRandomBytes"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 9 "DecryptAndStoreGcKey"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 10 "DecryptGcMessage"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 12 "GenerateSpecificAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 14 "DecryptAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 15 "ComputeCtr"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 16 "ComputeCmac"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 19 "LoadPreparedAesKey"
  :args ((in-raw (bytes #x14 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 21 "AllocateAesKeySlot"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 22 "DeallocateAesKeySlot"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 23 "GetAesKeySlotAvailableEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IFsInterface" 31 "GetPackage2Hash"
  :buffers ((buf0 #xA))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IGeneralInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IGeneralInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IGeneralInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IGeneralInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IGeneralInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ILdnInterface" 0 "GenerateRandomBytes"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 1 "GetConfig"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 2 "Cmd2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 3 "Cmd3"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 4 "Cmd4"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 5 "GetConfigWithBuffer"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7000 "GenerateNxAdvertiseKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7001 "GenerateNxSessionKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7002 "GenerateNxLp2pKeyIndex1"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7003 "GenerateNxLp2pKeyIndex2"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7004 "GenerateOunceAdvertiseKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::ILdnInterface" 7005 "GenerateOunceSessionKey"
  :unserved t :nosig t :firmware "0.0.0+")

(defipc-command "nn::spl::detail::IManuInterface" 0 "GetConfig"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 2 "GenerateAesKek"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 3 "LoadAesKey"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 4 "GenerateAesKey"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 7 "GenerateRandomBytes"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 13 "DecryptDeviceUniqueData"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #xA) (buf1 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 14 "DecryptAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 15 "ComputeCtr"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 16 "ComputeCmac"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 21 "AllocateAesKeySlot"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 22 "DeallocateAesKeySlot"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 23 "GetAesKeySlotAvailableEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::IManuInterface" 30 "ReencryptDeviceUniqueData"
  :args ((in-raw (bytes #x44 4)))
  :buffers ((buf0 #xA) (buf1 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 0 "GetConfig"
  :args ((in-raw (bytes #x4 4)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 1 "ModularExponentiate"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9) (buf3 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 2 "GenerateAesKek"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 3 "LoadAesKey"
  :args ((in-raw (bytes #x24 4)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 4 "GenerateAesKey"
  :args ((in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 5 "SetConfig"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 7 "GenerateRandomBytes"
  :buffers ((buf0 #xA))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 11 "IsDevelopment"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 13 "DecryptDeviceUniqueData"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #xA) (buf1 #x9))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 14 "DecryptAesKey"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 15 "ComputeCtr"
  :args ((in-raw (bytes #x14 4)))
  :buffers ((buf0 #x46) (buf1 #x45))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 16 "ComputeCmac"
  :args ((in-raw (bytes #x4 4)))
  :buffers ((buf0 #x9))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 21 "AllocateAesKeySlot"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 22 "DeallocateAesKeySlot"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 23 "GetAesKeySlotAvailableEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 24 "SetBootReason"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 25 "GetBootReason"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 26 "DecryptAndStoreSslClientCertKey"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::spl::detail::ISslInterface" 27 "ModularExponentiateWithSslClientCertKey"
  :buffers ((buf0 #xA) (buf1 #x9) (buf2 #x9))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")
