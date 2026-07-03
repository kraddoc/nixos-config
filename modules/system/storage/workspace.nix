{ config, lib, pkgs, ... }:

let
  # Grab main user to avoid hardcoding UIDs
  mainUser = "nergal";
  mainGroup = config.users.users.${mainUser}.group or "users";
in
{
  # Declare the mount point
  fileSystems."/workspace" = {
    device = "/dev/disk/by-uuid/d61b5f84-de89-43d4-95a0-6e768dabc2dc";
    fsType = "xfs";
    options = [ "noatime" "nodiratime" ];
  };

  # Ensure subdirectories exist with correct permissions
  systemd.tmpfiles.rules = [
    "R /workspace/build/tmp - - - - 0"
    "R /workspace/build/nix-sandbox - - - - 0"
    
    "Z /workspace 0755 root root - -"
    
    # AI zone
    "d /workspace/ai 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/ai/models 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/ai/checkpoints 0750 ${mainUser} ${mainGroup} - -"
    
    # Build zone
    "d /workspace/build 0755 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/tmp 1777 root root - -"  # sticky bit for shared temp
    "d /workspace/build/cargo 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/go 0750 ${mainUser} ${mainGroup} - -"
    
    # Nix sandbox root – must be writable by nixbld group
    "d /workspace/build/nix-sandbox 2775 root nixbld - -"
    
    "d /workspace/ai/ollama 2775 ${mainUser} ${mainGroup} - -"
  
    "d /workspace/build/pip 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/pipenv 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/go/mod 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/go/cache 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/npm-cache 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/pnpm 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/ccache 0750 ${mainUser} ${mainGroup} - -"
    "d /workspace/build/bazel 0750 ${mainUser} ${mainGroup} - -"
  ];

  # Offload Nix build churn
  nix.settings.build-dir = "/workspace/build/nix-sandbox";

  # Enable periodic fstrim
  services.fstrim.enable = true;
  
    # System-wide environment
  environment.variables = {
    # Catch-all for compilers and generic temp
    TMPDIR = "/workspace/build/tmp";
    TMP = "/workspace/build/tmp";   # some tools check this
    TEMP = "/workspace/build/tmp";
    
    # Nix sandbox (already set, but keep here for visibility)
    NIX_BUILD_TOP = "/workspace/build/nix-sandbox";
    
    # ---- AI & ML ----
    HUGGINGFACE_HUB_CACHE = "/workspace/ai/models";
    TRANSFORMERS_CACHE = "/workspace/ai/models";
    OLLAMA_MODELS = "/workspace/ai/ollama";
    PIP_CACHE_DIR = "/workspace/build/pip";
    PIPENV_CACHE_DIR = "/workspace/build/pipenv";

    # ---- Rust ----
    CARGO_HOME = "/workspace/build/cargo";

    # ---- Go ----
    GOMODCACHE = "/workspace/build/go/mod";
    GOCACHE = "/workspace/build/go/cache";

    # ---- Node.js ----
    npm_config_cache = "/workspace/build/npm-cache";
    PNPM_HOME = "/workspace/build/pnpm";

    # ---- Misc build ----
    CCACHE_DIR = "/workspace/build/ccache";
    BAZEL_HOME = "/workspace/build/bazel";
  };

  systemd.services.ollama.environment = {
    OLLAMA_MODELS = "/workspace/ai/ollama";
  };
}
