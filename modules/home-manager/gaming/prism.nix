{ pkgs, inputs, ... }:

{
  home.packages = with pkgs; [
    (prismlauncher.override {
      jdks = [
        openjdk25
        openjdk21
        openjdk17
      ];
    })
  ];
}
