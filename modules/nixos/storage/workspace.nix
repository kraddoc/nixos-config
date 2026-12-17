
{ config, ... }:

let
  mainUser = "nergal";
  mainGroup = config.users.users.${mainUser}.group or "users";

  userDirectory = path: mode: [
    "d ${path} ${mode} ${mainUser} ${mainGroup} - -"
    "z ${path} ${mode} ${mainUser} ${mainGroup} - -"
  ];

  rootDirectory = path: mode: [
    "d ${path} ${mode} root root - -"
    "z ${path} ${mode} root root - -"
  ];
in
{
  fileSystems."/workspace" = {
    device = "/dev/disk/by-uuid/d61b5f84-de89-43d4-95a0-6e768dabc2dc";
    fsType = "xfs";
    options = [
      "noatime"
    ];
  };

  systemd.tmpfiles.rules =
    [
      # Mount point
      "z /workspace 0755 root root - -"

      # Ephemeral build storage
      "D /workspace/build/tmp 1777 root root - -"
      "D /workspace/build/nix-sandbox 0755 root root - -"
    ]
    ++ userDirectory "/workspace/ai" "0750"
    ++ userDirectory "/workspace/ai/models" "0750"
    ++ userDirectory "/workspace/ai/checkpoints" "0750"
    ++ userDirectory "/workspace/ai/datasets" "0750"
    ++ userDirectory "/workspace/ai/outputs" "0750"
    ++ userDirectory "/workspace/ai/cache" "0750"
    ++ userDirectory "/workspace/build" "0755"
    ++ userDirectory "/workspace/build/cargo" "0750"
    ++ userDirectory "/workspace/build/go" "0750"
    ++ userDirectory "/workspace/build/go/mod" "0750"
    ++ userDirectory "/workspace/build/go/cache" "0750"
    ++ userDirectory "/workspace/build/pip" "0750"
    ++ userDirectory "/workspace/build/pipenv" "0750"
    ++ userDirectory "/workspace/build/nuget" "0750"
    ++ userDirectory "/workspace/build/npm-cache" "0750"
    ++ userDirectory "/workspace/build/pnpm" "0750"
    ++ userDirectory "/workspace/build/ccache" "0750"
    ++ rootDirectory "/workspace/build/nix-sandbox" "0755"
    ++ [
      "z /workspace/build/tmp 1777 root root - -"
    ];

  nix.settings = {
    build-dir = "/workspace/build/nix-sandbox";
    sandbox = true;
  };

  services.fstrim.enable = true;

  environment.variables = {
    # AI and ML
    HF_HOME = "/workspace/ai";
    HF_HUB_CACHE = "/workspace/ai/models";

    # Python
    PIP_CACHE_DIR = "/workspace/build/pip";
    PIPENV_CACHE_DIR = "/workspace/build/pipenv";

    # Rust
    CARGO_HOME = "/workspace/build/cargo";

    # Go
    GOMODCACHE = "/workspace/build/go/mod";
    GOCACHE = "/workspace/build/go/cache";

    # .NET
    NUGET_PACKAGES = "/workspace/build/nuget";

    # Node.js
    npm_config_cache = "/workspace/build/npm-cache";
    PNPM_HOME = "/workspace/build/pnpm";

    # Native builds
    CCACHE_DIR = "/workspace/build/ccache";
  };
}
