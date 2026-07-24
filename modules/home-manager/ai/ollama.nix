{ pkgs, inputs, ... }:

{
  programs.ollama = {
    enable = true;
    acceleration = "rocm";
    port = 11434;
    
  };
}
