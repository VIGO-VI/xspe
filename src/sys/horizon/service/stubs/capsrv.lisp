;;;; capsrv.lisp - the IPC declarations of capsrv's interfaces that have no body here yet.
;;;; SPDX-License-Identifier: GPL-3.0-or-later
;;;;
;;;; Imported once from the user's all_ipc.json ([ALLIPC]) and Switch-Ghidra-Guides' IPC dumps
;;;; ([SWGHIDRA]); edited here from then on (README.md in this folder).

(in-package :sys.horizon.service)

(defipc-interface "nn::capsrv::sf::IAlbumAccessorApplicationSession" :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IAlbumAccessorService" :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IAlbumAccessorSession" :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IAlbumControlSession" :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::ICaptureControllerService" :services ("caps:c") :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IDecoderControlService" :services ("caps:dc") :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IScreenShotControlService" :services ("caps:sc") :fallback "stub_ok")
(defipc-interface "nn::capsrv::sf::IScreenShotService" :fallback "stub_ok")

(defipc-command "nn::capsrv::sf::IAlbumAccessorApplicationSession" 2001 "OpenAlbumMovieReadStream"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorApplicationSession" 2002 "CloseAlbumMovieReadStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorApplicationSession" 2003 "GetAlbumMovieReadStreamMovieDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorApplicationSession" 2004 "ReadMovieDataFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorApplicationSession" 2005 "GetAlbumMovieReadStreamBrokenReason"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 0 "GetAlbumFileCount"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 1 "GetAlbumFileList"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 2 "LoadAlbumFile"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 3 "DeleteAlbumFile"
  :args ((in-raw (bytes #x18 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 4 "StorageCopyAlbumFile"
  :args ((in-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 5 "IsAlbumMounted"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 6 "GetAlbumUsage"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x30 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 7 "GetAlbumFileSize"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8 "LoadAlbumFileThumbnail"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 9 "LoadAlbumScreenShotImage"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 10 "LoadAlbumScreenShotThumbnailImage"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 11 "GetAlbumEntryFromApplicationAlbumEntry"
  :args ((in-raw (bytes #x28 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 12 "LoadAlbumScreenShotImageEx"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 13 "LoadAlbumScreenShotThumbnailImageEx"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 14 "LoadAlbumScreenShotImageEx0"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x50 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 15 "GetAlbumUsage3"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x48 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 16 "GetAlbumMountResult"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 17 "GetAlbumUsage16"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 18 "GetAppletProgramIdTable"
  :buffers ((buf0 #x46))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 19 "GetAlbumFileName"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "11.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 20 "Cmd20"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 100 "GetAlbumFileCountEx0"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 101 "GetAlbumFileListEx0"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 110 "GetAlbumFileListEx1"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "15.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 120 "GetAlbumFileListEx2"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6) (buf1 #x21))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 121 "Cmd121"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 122 "Cmd122"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 123 "Cmd123"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 130 "LoadAlbumFileRawData"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 140 "GetAlbumFileCreatedEvent"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 141 "Cmd141"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 150 "LoadAlbumSystemReservedInfo"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x16))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 151 "Cmd151"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x16))
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 160 "Cmd160"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 170 "Cmd170"
  :out-handles ((out-handle0 copy))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 171 "Cmd171"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 172 "Cmd172"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 202 "SaveEditedScreenShot"
  :unserved t :nosig t :firmware "1.0.0-2.3.0")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 301 "GetLastOverlayScreenShotThumbnail"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 302 "GetLastOverlayMovieThumbnail"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 401 "GetAutoSavingStorage"
  :outs ((out-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 501 "GetRequiredStorageSpaceSizeToCopyAll"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 502 "Cmd502"
  :args ((in-raw (bytes #x2 2)))
  :buffers ((buf0 #x5) (buf1 #x6))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 600 "Cmd600"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 1001 "LoadAlbumScreenShotThumbnailImageEx0"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x46) (buf1 #x6))
  :outs ((out-raw (bytes #x50 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 1002 "LoadAlbumScreenShotImageEx1"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x16) (buf1 #x46) (buf2 #x6))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 1003 "LoadAlbumScreenShotThumbnailImageEx1"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x16) (buf1 #x46) (buf2 #x6))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8001 "ForceAlbumUnmounted"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8002 "ResetAlbumMountStatus"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8011 "RefreshAlbumCache"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8012 "GetAlbumCache"
  :args ((in-raw (bytes #x1 1)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8013 "GetAlbumCacheEx"
  :args ((in-raw (bytes #x2 2)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8021 "GetAlbumEntryFromApplicationAlbumEntryAruid"
  :args ((pid pid) (in-raw (bytes #x20 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :unsorted t :firmware "2.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8022 "Cmd8022"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8031 "Cmd8031"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 8032 "Cmd8032"
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 10011 "SetInternalErrorConversionEnabled"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50000 "LoadMakerNoteInfoForDebug"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50001 "Cmd50001"
  :args ((in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50010 "Cmd50010"
  :unserved t :firmware "21.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50011 "GetAlbumAccessResultForDebug"
  :outs ((out-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50012 "SetAlbumAccessResultForDebug"
  :args ((in-raw (bytes #x4 4)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50021 "Cmd50021"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50022 "Cmd50022"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50023 "Cmd50023"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50024 "Cmd50024"
  :args ((in-raw (bytes #x1 1)))
  :buffers ((buf0 #x45))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50031 "Cmd50031"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 50032 "Cmd50032"
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorService" 60002 "OpenAccessorSession"
  :args ((pid pid))
  :out-objects ((out-obj0 "nn::capsrv::sf::IAlbumAccessorSession"))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2001 "OpenAlbumMovieReadStream"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2002 "CloseAlbumMovieReadStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2003 "GetAlbumMovieReadStreamMovieDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2004 "ReadMovieDataFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2005 "GetAlbumMovieReadStreamBrokenReason"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2006 "GetAlbumMovieReadStreamImageDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2007 "ReadImageDataFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2008 "ReadFileAttributeFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 2009 "Cmd2009"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumAccessorSession" 5000 "Cmd5000"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 32 "SetShimLibraryVersion"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 102 "GetAlbumFileList0AafeAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 103 "DeleteAlbumFileByAruid"
  :args ((pid pid) (in-raw (bytes #x38 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 104 "GetAlbumFileSizeByAruid"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 105 "DeleteAlbumFileByAruidForDebug"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 110 "LoadAlbumScreenShotImageByAruid"
  :args ((pid pid) (in-raw (bytes #x50 8)))
  :buffers ((buf0 #x16) (buf1 #x46) (buf2 #x6))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 120 "LoadAlbumScreenShotThumbnailImageByAruid"
  :args ((pid pid) (in-raw (bytes #x50 8)))
  :buffers ((buf0 #x16) (buf1 #x46) (buf2 #x6))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 130 "PrecheckToCreateContentsByAruid"
  :args ((pid pid) (in-raw (bytes #x10 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 140 "GetAlbumFileList1AafeAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 141 "GetAlbumFileList2AafeUidAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x28 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 142 "GetAlbumFileList3AaeAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "GetAlbumFileList3AaeAruid 7.0.0-16.1.0; GetAlbumFileList3AaeAruidDeprecated 17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 143 "GetAlbumFileList4AaeUidAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x28 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "GetAlbumFileList4AaeUidAruid 7.0.0-16.1.0; GetAlbumFileList4AaeUidAruidDeprecated 17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 144 "GetAllAlbumFileList3AaeAruidDeprecated"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "GetAllAlbumFileList3AaeAruid 11.0.0-16.1.0; GetAllAlbumFileList3AaeAruidDeprecated 17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 145 "GetAlbumFileList5AaeAruid"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 146 "GetAlbumFileList6AaeUidAruid"
  :args ((pid pid) (in-raw (bytes #x28 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 147 "GetAllAlbumFileList5AaeAruid"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 148 "Cmd148"
  :args ((pid pid) (in-raw (bytes #x18 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :unsorted t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumApplicationService" 60002 "OpenAccessorSessionForApplication"
  :args ((pid pid) (in-raw (bytes #x30 8)))
  :out-objects ((out-obj0 "nn::capsrv::sf::IAlbumAccessorApplicationSession"))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2001 "OpenAlbumMovieReadStream"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2002 "CloseAlbumMovieReadStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2003 "GetAlbumMovieReadStreamMovieDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2004 "ReadMovieDataFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2005 "GetAlbumMovieReadStreamBrokenReason"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2006 "GetAlbumMovieReadStreamImageDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2007 "ReadImageDataFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2008 "ReadFileAttributeFromAlbumMovieReadStream"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x40 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2009 "Cmd2009"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x10 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2345 "Cmd2345"
  :unserved t :nosig t :firmware "18.0.0+")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2401 "OpenAlbumMovieWriteStream"
  :args ((in-raw (bytes #x18 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2402 "FinishAlbumMovieWriteStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2403 "CommitAlbumMovieWriteStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2404 "DiscardAlbumMovieWriteStream"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2405 "DiscardAlbumMovieWriteStreamNoDelete"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2406 "CommitAlbumMovieWriteStreamEx"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "7.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2411 "StartAlbumMovieWriteStreamDataSection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2412 "EndAlbumMovieWriteStreamDataSection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2413 "StartAlbumMovieWriteStreamMetaSection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2414 "EndAlbumMovieWriteStreamMetaSection"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2421 "ReadDataFromAlbumMovieWriteStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2422 "WriteDataToAlbumMovieWriteStream"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2424 "WriteMetaToAlbumMovieWriteStream"
  :args ((in-raw (bytes #x20 8)))
  :buffers ((buf0 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2431 "GetAlbumMovieWriteStreamBrokenReason"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2433 "GetAlbumMovieWriteStreamDataSize"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2434 "SetAlbumMovieWriteStreamDataSize"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 2436 "Cmd2436"
  :args ((in-raw (bytes #x48 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IAlbumControlSession" 5000 "Cmd5000"
  :args ((in-raw (bytes #x8 8)))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 1 "CaptureRawImage"
  :unserved t :nosig t :firmware "CaptureRawImage 0.0.0+; [1.0.0] CaptureRawImage 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2 "CaptureRawImageWithTimeout"
  :unserved t :nosig t :firmware "CaptureRawImageWithTimeout 0.0.0+; [1.0.0] CaptureRawImageWithTimeout 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 33 "SetApplicationShimLibraryVersion"
  :unserved t :nosig t :firmware "#SetApplicationShimLibraryVersion 0.0.0+; SetApplicationShimLibraryVersion 7.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 1001 "RequestTakingScreenShot"
  :unserved t :nosig t :firmware "RequestTakingScreenShot 0.0.0+; [1.0.0] RequestTakingScreenShot 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 1002 "RequestTakingScreenShotWithTimeout"
  :unserved t :nosig t :firmware "RequestTakingScreenShotWithTimeout 0.0.0+; [1.0.0] RequestTakingScreenShotWithTimeout 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 1011 "NotifyTakingScreenShotRefused"
  :unserved t :nosig t :firmware "NotifyTakingScreenShotRefused 0.0.0+; [1.0.0] NotifyTakingScreenShotRefused 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2001 "NotifyAlbumStorageIsAvailable"
  :unserved t :nosig t :firmware "NotifyAlbumStorageIsAvailable 0.0.0+; NotifyAlbumStorageIsAvailable 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2002 "NotifyAlbumStorageIsUnavailable"
  :unserved t :nosig t :firmware "NotifyAlbumStorageIsUnavailable 0.0.0+; NotifyAlbumStorageIsUnavailable 0.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2011 "RegisterAppletResourceUserId"
  :unserved t :nosig t :firmware "#RegisterAppletResourceUserId 0.0.0+; RegisterAppletResourceUserId 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2012 "UnregisterAppletResourceUserId"
  :unserved t :nosig t :firmware "#UnregisterAppletResourceUserId 0.0.0+; UnregisterAppletResourceUserId 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2013 "GetApplicationIdFromAruid"
  :unserved t :nosig t :firmware "#GetApplicationIdFromAruid 0.0.0+; GetApplicationIdFromAruid 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2014 "CheckApplicationIdRegistered"
  :unserved t :nosig t :firmware "CheckApplicationIdRegistered 0.0.0+; CheckApplicationIdRegistered 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2015 "Cmd2015"
  :unserved t :nosig t :firmware "20.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2016 "Cmd2016"
  :unserved t :nosig t :firmware "20.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2101 "GenerateCurrentAlbumFileId"
  :unserved t :nosig t :firmware "#GenerateCurrentAlbumFileId 0.0.0+; GenerateCurrentAlbumFileId 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2102 "GenerateApplicationAlbumEnrty"
  :unserved t :nosig t :firmware "GenerateApplicationAlbumEnrty 0.0.0+; GenerateApplicationAlbumEnrty 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2103 "Cmd2103"
  :unserved t :nosig t :firmware "19.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2104 "Cmd2104"
  :unserved t :nosig t :firmware "19.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2201 "SaveAlbumScreenShotFile"
  :unserved t :nosig t :firmware "SaveAlbumScreenShotFile 0.0.0+; SaveAlbumScreenShotFile 2.0.0-3.0.2")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2202 "SaveAlbumScreenShotFileEx"
  :unserved t :nosig t :firmware "SaveAlbumScreenShotFileEx 0.0.0+; SaveAlbumScreenShotFileEx 4.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2301 "SetOverlayScreenShotThumbnailData"
  :unserved t :nosig t :firmware "SetOverlayScreenShotThumbnailData 0.0.0+; SetOverlayScreenShotThumbnailData 2.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2302 "SetOverlayMovieThumbnailData"
  :unserved t :nosig t :firmware "SetOverlayMovieThumbnailData 0.0.0+; SetOverlayMovieThumbnailData 4.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2401 "Cmd2401"
  :unserved t :nosig t :firmware "19.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 2501 "GetAlbumAccessResultForDebug"
  :unserved t :nosig t :firmware "GetAlbumAccessResultForDebug 0.0.0+; GetAlbumAccessResultForDebug 19.0.0+")

(defipc-command "nn::capsrv::sf::ICaptureControllerService" 60001 "OpenControlSession"
  :unserved t :nosig t :firmware "#OpenControlSession 0.0.0+; OpenControlSession 4.0.0+")

(defipc-command "nn::capsrv::sf::IDecoderControlService" 3001 "DecodeJpeg"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x46) (buf1 #x5))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IDecoderControlService" 4001 "ShrinkJpeg"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x46) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "17.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IDecoderControlService" 4002 "ShrinkJpegEx"
  :args ((in-raw (bytes #x30 8)))
  :buffers ((buf0 #x46) (buf1 #x5))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotApplicationService" 201 "SaveScreenShot"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :unsorted t :firmware "SaveScreenShot 0.0.0+; SaveScreenShot 0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1 "CaptureRawImageRgba32IntoArray"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x46))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 2 "CaptureRawImageRgba32IntoArrayWithTimeout"
  :args ((in-raw (bytes #x30 8)))
  :buffers ((buf0 #x46))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 3 "AttachSharedBufferToCaptureModule"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 5 "CaptureRawImageToAttachedSharedBuffer"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 210 "SaveScreenShotEx2ViaAm"
  :args ((in-raw (bytes #x50 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "6.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1001 "RequestTakingScreenShot"
  :unserved t :nosig t :firmware "2.0.0-4.1.0")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1002 "RequestTakingScreenShotWithTimeout"
  :unserved t :nosig t :firmware "2.0.0-4.1.0")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1003 "RequestTakingScreenShotEx"
  :unserved t :nosig t :firmware "3.0.0-4.1.0")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1004 "RequestTakingScreenShotEx1"
  :args ((in-raw (bytes #x70 8)))
  :buffers ((buf0 #x15) (buf1 #x15))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1009 "CancelTakingScreenShot"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1010 "SetTakingScreenShotCancelState"
  :args ((in-raw (bytes #x10 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1011 "NotifyTakingScreenShotRefused"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1012 "NotifyTakingScreenShotFailed"
  :args ((in-raw (bytes #x8 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1100 "Cmd1100"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x45))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1101 "SetupOverlayMovieThumbnail"
  :args ((in-raw (bytes #x28 8)))
  :buffers ((buf0 #x46) (buf1 #x46))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1106 "CreateProtoMovieMetaDataNv12Ex2"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x15) (buf3 #x6) (buf4 #x46) (buf5 #x46))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1107 "CreateProtoMovieMetaDataRgbaEx2"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x15) (buf3 #x6) (buf4 #x45))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1108 "Cmd1108"
  :args ((in-raw (bytes #x80 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x15) (buf3 #x6))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "18.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1109 "Cmd1109"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x15) (buf3 #x6) (buf4 #x45) (buf5 #x45))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1110 "Cmd1110"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6) (buf1 #x45) (buf2 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1111 "Cmd1111"
  :args ((in-raw (bytes #x80 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x6) (buf3 #x46) (buf4 #x46))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1112 "Cmd1112"
  :args ((in-raw (bytes #x80 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x6) (buf3 #x45))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1113 "Cmd1113"
  :args ((in-raw (bytes #x88 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x6))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1114 "Cmd1114"
  :args ((in-raw (bytes #x80 8)))
  :buffers ((buf0 #x15) (buf1 #x15) (buf2 #x6) (buf3 #x45) (buf4 #x45))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "19.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1201 "OpenRawScreenShotReadStream"
  :args ((in-raw (bytes #x10 8)))
  :outs ((out-raw (bytes #x18 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1202 "CloseRawScreenShotReadStream"
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1203 "ReadRawScreenShotReadStream"
  :args ((in-raw (bytes #x8 8)))
  :buffers ((buf0 #x6))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 1204 "CaptureCrashScreenShot"
  :args ((in-raw (bytes #x10 8)))
  :buffers ((buf0 #x46))
  :outs ((out-raw (bytes #x8 8)))
  :unserved t :firmware "9.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotControlService" 9000 "Cmd9000"
  :args ((in-raw (bytes #x1 1)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 201 "SaveScreenShot"
  :args ((pid pid) (in-raw (bytes #x8 8)))
  :buffers ((buf0 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :unsorted t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 202 "SaveEditedScreenShot"
  :args ((in-raw (bytes #x38 8)))
  :buffers ((buf0 #x45) (buf1 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "0.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 203 "SaveScreenShotEx0"
  :args ((pid pid) (in-raw (bytes #x48 8)))
  :buffers ((buf0 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :unsorted t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 204 "SaveEditedScreenShotEx0"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x45) (buf1 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "3.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 206 "SaveEditedScreenShotEx1"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x15) (buf1 #x45) (buf2 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "4.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 208 "SaveScreenShotOfMovieEx1"
  :args ((in-raw (bytes #x78 8)))
  :buffers ((buf0 #x15) (buf1 #x45) (buf2 #x45))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "5.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 1000 "RequestTakingScreenShotForApplet"
  :args ((in-raw (bytes #x70 8)))
  :buffers ((buf0 #x15) (buf1 #x15))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "13.0.0+" :layout "ns1/23.0.1")

(defipc-command "nn::capsrv::sf::IScreenShotService" 2000 "Cmd2000"
  :args ((in-raw (bytes #x70 8)))
  :buffers ((buf0 #x15) (buf1 #x15))
  :outs ((out-raw (bytes #x20 8)))
  :unserved t :firmware "20.0.0+" :layout "ns1/23.0.1")
