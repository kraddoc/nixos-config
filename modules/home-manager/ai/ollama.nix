{ pkgs, inputs, ... }:

{
  services.ollama = {
    enable = true;
    acceleration = "rocm";
    port = 11434;
    
  };
}
