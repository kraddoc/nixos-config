{ config, pkgs, ... }:

{
  programs.retroarch = {
    enable = true;
    cores = {
      mgba.enable = true;
    };
    settings = {
      input_max_users = "2";
      menu_scale_factor = "0.950000";
      netplay_nickname = "kraddoc";
      video_driver = "vulkan";
    };
  };
}
