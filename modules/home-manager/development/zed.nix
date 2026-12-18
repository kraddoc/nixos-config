
{ pkgs, ... }:

{
  programs.zed-editor = {
    enable = true;
    mutableUserSettings = false;

    extensions = [
      # Languages and tooling
      "nix"
      "html"
      "emmet"
      "csharp"
      "csharp-snippets"

      # Appearance
      "catppuccin"
      "catppuccin-blur"
      "catppuccin-icons"
    ];

    extraPackages = with pkgs; [
      nixd
      nixfmt
    ];

    userSettings = {
      # Editor behavior
      preferred_line_length = 100;
      soft_wrap = "bounded";

      ui_font_size = 16;
      buffer_font_size = 15;

      # AI
      disable_ai = false;

      edit_predictions = {
        provider = "zed";

        open_ai_compatible_api = { };

        zed = {
          prediction_debounce = 0;
        };
      };

      agent = {
        sandbox_permissions = {
          allow_unsandboxed = false;
        };

        dock = "left";
        favorite_models = [ ];
        model_parameters = [ ];
      };

      agent_servers = {
        codex-acp = {
          type = "registry";

          favorite_config_option_values = {
            model = [
              "gpt-6.3-astra"
              "claude-opus-5-5"
              "gpt-6-luna"
            ];
          };
        };
      };

      # Panels
      git_panel = {
        dock = "right";
      };

      title_bar = {
        show_sign_in = false;
      };

      # Appearance
      theme = {
        mode = "dark";
        light = "Catppuccin Latte (Blur) [Light]";
        dark = "Catppuccin Mocha (Blur) [Light]";
      };

      icon_theme = {
        mode = "dark";
        light = "Catppuccin Latte";
        dark = "Catppuccin Mocha";
      };

      # Privacy
      telemetry = {
        diagnostics = false;
        metrics = false;
        anthropic_retention = false;
      };

      # Language configuration
      languages = {
        Nix = {
          language_servers = [
            "nixd"
            "!nil"
          ];

          formatter = {
            external = {
              command = "nixfmt";
              arguments = [ "--strict" ];
            };
          };
        };
      };
    };
  };
}
