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
    Session\MaxActiveDownloads=5
    Session\MaxActiveUploads=5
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

    [Core]
    AutoDeleteAddedTorrentFile=IfAdded

    [LegalNotice]
    Accepted=true
  '';
  xdg.configFile."qBittorrent/qBittorrent.conf".force = true;
}
