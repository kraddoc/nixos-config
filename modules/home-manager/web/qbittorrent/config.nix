{ config, pkgs, lib, ... }:

let
  xdg = config.xdg.userDirs;
  extra = xdg.extraConfig or {};
  home = config.home.homeDirectory;

  downloadDir = extra.TORRENTS;
  torrentsBase = "${downloadDir}/torrents";
  tempDir = "${torrentsBase}/temp";
  finishedDir = "${torrentsBase}/finished";
  torrentExportTemp = "${torrentsBase}/torrent-files/temp";
  torrentExportFinished = "${torrentsBase}/torrent-files/finished";
in
{
  xdg.configFile."qBittorrent/qBittorrent.conf".text = ''
    [BitTorrent]
    Session\DefaultSavePath=${finishedDir}
    Session\TempPath=${tempDir}
    Session\TempPathEnabled=true
    Session\TorrentExportDirectory=${torrentExportTemp}
    Session\FinishedTorrentExportDirectory=${torrentExportFinished}
    Session\UseUnwantedFolder=true
    Session\GlobalDLSpeedLimit=9216
    Session\GlobalUPSpeedLimit=7168
    Session\AlternativeGlobalDLSpeedLimit=4096
    Session\AlternativeGlobalUPSpeedLimit=4096
    Session\MaxActiveDownloads=20
    Session\MaxActiveUploads=20
    Session\MaxActiveTorrents=20
    Session\MaxConnections=1000
    Session\MaxConnectionsPerTorrent=250
    Session\MaxUploads=100
    Session\MaxUploadsPerTorrent=20
    Session\Port=64426
    Session\SSL\Port=50793
    Session\QueueingSystemEnabled=true
    Session\StartPaused=false
    Session\TorrentContentLayout=Subfolder
    Session\DisableAutoTMMByDefault=false
    Session\IgnoreSlowTorrentsForQueueing=true
    Session\SlowTorrentsDownloadRate=10
    Session\SlowTorrentsUploadRate=10
    Session\AddTrackers=udp://tracker.opentrackr.org:1337/announce,udp://tracker.coppersurfer.tk:6969/announce
    Session\Tags=eng-sub, ru-sub, ru-vo

    [Preferences]
    General\Locale=en
    General\MinimizeToTray=true
    General\PreventFromSuspendWhenDownloading=true
    General\CloseToTrayNotified=true
    General\HideZeroValues=true
    General\TorrentContentDragEnabled=true
    Advanced\TrayIconStyle=MonoDark
    Advanced\useSystemIconTheme=true

    [GUI]
    StartUpWindowState=Hidden
    Qt6\AddNewTorrentDialog\SplitterState=@ByteArray(\0\0\0\xff\0\0\0\x1\0\0\0\x2\0\0\x1\xcd\0\0\x1\x93\0\xff\xff\xff\xff\x1\0\0\0\x1\0)
    Qt6\AddNewTorrentDialog\TreeHeaderState=@ByteArray(\0\0\0\xff\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x6\x34\0\0\0\x3\0\0\0\x4\0\0\0\x64\0\0\0\x2\0\0\0\x64\0\0\0\x5\0\0\0\x64\0\0\x1`\0\0\0\x6\x1\x1\0\x1\0\0\0\0\0\0\0\0\0\0\0\0\x64\xff\xff\xff\xff\0\0\0\x81\0\0\0\0\0\0\0\x6\0\0\0\x64\0\0\0\x1\0\0\0\0\0\0\0\x64\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\x98\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\x3\xe8\0\0\0\0\x64\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\x1)
    Qt6\TorrentProperties\FilesListState=@ByteArray(\0\0\0\xff\0\0\0\0\0\0\0\x1\0\0\0\x1\0\0\0\0\x1\0\0\0\x6\0\0\0\0\0\0\0\x2\0\0\0\x3\0\0\0\x1\0\0\0\x4\0\0\0\x5\0\0\0\x6\0\0\0\0\0\0\0\x3\0\0\0\x1\0\0\0\x2\0\0\0\x4\0\0\0\x5\0\0\0\x6 \0\0\0\x1\0\0\0\x5\0\0\0\x64\0\0\x5\x92\0\0\0\x6\x1\x1\0\x1\0\0\0\0\0\0\0\0\0\0\0\0\x64\xff\xff\xff\xff\0\0\0\x81\0\0\0\0\0\0\0\x6\0\0\x3h\0\0\0\x1\0\0\0\0\0\0\0\xa1\0\0\0\x1\0\0\0\0\0\0\0\x65\0\0\0\x1\0\0\0\0\0\0\0_\0\0\0\x1\0\0\0\0\0\0\0\xc5\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\x3\xe8\0\0\0\0k\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\x1)
    Qt6\TransferList\HeaderState=@ByteArray(\0\0\0\xff\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\r\x1\0\0\0&\0\0\0\0\0\0\0\x2\0\0\0\x3\0\0\0\x4\0\0\0\x5\0\0\0\x6\0\0\0\a\0\0\0\b\0\0\0\t\0\0\0\n\0\0\0\v\0\0\0\f\0\0\0\r\0\0\0\x1\0\0\0\xe\0\0\0\xf\0\0\0\x10\0\0\0\x11\0\0\0\x12\0\0\0\x13\0\0\0\x14\0\0\0\x15\0\0\0\x16\0\0\0\x17\0\0\0\x18\0\0\0\x19\0\0\0\x1a\0\0\0\x1b\0\0\0\x1c\0\0\0\x1d\0\0\0\x1e\0\0\0\x1f\0\0\0 \0\0\0!\0\0\0\"\0\0\0#\0\0\0$\0\0\0%\0\0\0&\0\0\0\0\0\0\0\r\0\0\0\x1\0\0\0\x2\0\0\0\x3\0\0\0\x4\0\0\0\x5\0\0\0\x6\0\0\0\a\0\0\0\b\0\0\0\t\0\0\0\n\0\0\0\v\0\0\0\f\0\0\0\xe\0\0\0\xf\0\0\0\x10\0\0\0\x11\0\0\0\x12\0\0\0\x13\0\0\0\x14\0\0\0\x15\0\0\0\x16\0\0\0\x17\0\0\0\x18\0\0\0\x19\0\0\0\x1a\0\0\0\x1b\0\0\0\x1c\0\0\0\x1d\0\0\0\x1e\0\0\0\x1f\0\0\0 \0\0\0!\0\0\0\"\0\0\0#\0\0\0$\0\0\0%\0\0\0&\x91\xa1\xff\xff?\0\0\0\x1c\0\0\0\x1b\0\0\0\x64\0\0\0\xf\0\0\0\x64\0\0\0 \0\0\0\x64\0\0\0\"\0\0\0\x64\0\0\0%\0\0\0\x64\0\0\0\x16\0\0\0\x64\0\0\0\x11\0\0\0\x64\0\0\0\x10\0\0\0\x64\0\0\0\x6\0\0\0K\0\0\0\x13\0\0\0\x64\0\0\0\f\0\0\0\x64\0\0\0\x3\0\0\0\x64\0\0\0\x1d\0\0\0\x64\0\0\0#\0\0\0\x64\0\0\0$\0\0\0\x64\0\0\0\x1c\0\0\0\x64\0\0\0\x17\0\0\0\x64\0\0\0\0\0\0\0\x64\0\0\0\x1e\0\0\0\x64\0\0\0\x12\0\0\0\x64\0\0\0\x18\0\0\0\x64\0\0\0\x19\0\0\0\x64\0\0\0\x1a\0\0\0\x64\0\0\0\x15\0\0\0\x64\0\0\0!\0\0\0\x64\0\0\0\x14\0\0\0\x64\0\0\0\x1f\0\0\0\x64\0\0\0\a\0\0\0G\0\0\x4\xd8\0\0\0&\x1\x1\0\0\0\0\0\0\0\0\0\0\0\0\0\0\x64\xff\xff\xff\xff\0\0\0\x81\0\0\0\0\0\0\0&\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\x62\0\0\0\x1\0\0\0\0\0\0\x1\xbd\0\0\0\x1\0\0\0\0\0\0\0@\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\x90\0\0\0\x1\0\0\0\0\0\0\0M\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0y\0\0\0\x1\0\0\0\0\0\0\0\x64\0\0\0\x1\0\0\0\0\0\0\0:\0\0\0\x1\0\0\0\0\0\0\0\x43\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\x42\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\0\0\0\0\0\x1\0\0\0\0\0\0\x3\xe8\0\0\0\0\x64\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\x1)

    [MainWindow]
    geometry=@ByteArray(\x1\xd9\xd0\xcb\0\x3\0\0\0\0\x4\xe4\0\0\x1\x85\0\0\v\x18\0\0\x4\xe2\0\0\x4\xef\0\0\x1\xb6\0\0\v\r\0\0\x4\xd7\0\0\0\0\0\0\0\0\rp\0\0\x4\xef\0\0\x1\xb6\0\0\v\r\0\0\x4\xd7)

    [Core]
    AutoDeleteAddedTorrentFile=IfAdded

    [LegalNotice]
    Accepted=true
  '';
  xdg.configFile."qBittorrent/qBittorrent.conf".force = true;
}
