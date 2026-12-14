{ pkgs, ... }:

{
  services.ollama = {
    package = pkgs.ollama-rocm;
    acceleration = "rocm";
    port = 11434;
  };
}
