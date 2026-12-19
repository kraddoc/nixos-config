{
  imports = [
    ./backup.nix
  ];

  services.rusticBackup = {
    enable = true;
    timer.enable = true;
  };
}
