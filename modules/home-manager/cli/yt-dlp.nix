{ config, pkgs, lib, ... }:

{
  programs.yt-dlp = {
    enable = true;
    package = pkgs.yt-dlp;

    settings = {
      # ── Format & Quality ─────────────────────────────────────────────
      # Best video + best audio, fallback to best single file
      format = "bestvideo+bestaudio/best";
      # Prefer mp4/m4a containers when available (better compatibility)
      format-sort = "res:2160,fps,ext:mp4:m4a";

      # ── Metadata & Thumbnails ────────────────────────────────────────
      embed-metadata = true;      # Write title/artist/etc. into the file
      embed-thumbnail = true;     # Embed cover art
      embed-chapters = true;      # Embed chapter markers
      embed-subs = true;          # Embed subtitles into the container
      sub-langs = "en-orig,ru-orig"; # English first, then everything else
      write-auto-subs = true;     # Include auto-generated captions
      write-subs = true;          # Include manually uploaded subs

      # ── SponsorBlock ─────────────────────────────────────────────────
      # Mark (or remove) sponsor segments in the video
      sponsorblock-mark = "all";          # Mark all categories
      sponsorblock-remove = "sponsor";    # Actually remove sponsor segments
      # Categories: sponsor, intro, outro, selfpromo, preview, filler,
      #             interaction, music_offtopic

      # ── Download Behaviour ───────────────────────────────────────────
      # Parallel fragment downloads (speeds up HLS/DASH streams)
      concurrent-fragments = 4;
      # Don't overwrite existing files (safe re-runs)
      no-overwrites = true;
      # Don't resume partially downloaded fragments (avoids corruption)
      no-continue = true;
      # Keep a download archive so already-downloaded videos are skipped
      download-archive = "archive.log";
      # Lazy playlist: fetch playlist entries only as needed (faster for huge lists)
      lazy-playlist = true;
      # Start downloading live streams from the beginning if available
      live-from-start = true;

      # ── Filenames ────────────────────────────────────────────────────
      # Restrict filenames to ASCII (avoids issues on some filesystems)
      restrict-filenames = true;
      # Trim long filenames to 200 chars
      trim-filenames = 200;

      # ── Networking / Geo ─────────────────────────────────────────────
      # Spoof X-Forwarded-For header to bypass some geo-restrictions
      xff = "default";
      # Retry on transient failures
      retries = 10;
      fragment-retries = 10;

      # Download into ~/videos/youtube
      paths = "${config.xdg.userDirs.videos}/youtube";

      # ── Output Template ──────────────────────────────────────────────
      # Organise downloads into folders by uploader, then title
      output = "%(uploader)s/%(title)s.%(ext)s";

    };

    # extraConfig is for short options or options that can appear multiple times
    extraConfig = ''
      --no-mtime
    '';
  };
}
