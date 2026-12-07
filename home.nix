{ pkgs, username, homeDirectory, ... }:

let
  # Idempotently ensure user-installed non-Nix binaries (~/.local/bin, ~/.pi/agent/bin) stay on PATH
  # even in non-login bash shells or after /etc/profile resets PATH when __HM_SESS_VARS_SOURCED=1.
  userBinPathSnippet = ''
    for _dir in "$HOME/.local/bin" "$HOME/.pi/agent/bin"; do
      case ":$PATH:" in
        *":$_dir:"*) ;;
        *) export PATH="$_dir:$PATH" ;;
      esac
    done
    unset _dir
  '';
in
{
  home.username = username;
  home.homeDirectory = homeDirectory;
  home.stateVersion = "25.11";

  # Let Home Manager manage itself
  programs.home-manager.enable = true;

  # Ensure ~/.local/bin and ~/.pi/agent/bin are in PATH for non-Nix binaries (herdr, pi, etc.)
  home.sessionPath = [
    "$HOME/.local/bin"
    "$HOME/.pi/agent/bin"
  ];

  # Enable font discovery for Nix-installed fonts
  fonts.fontconfig.enable = true;

  # Standalone CLI tools and fonts
  home.packages = with pkgs; [
    uv
    glow
    nodejs
    bun
    wezterm
    cmake
    nerd-fonts.jetbrains-mono
  ];

  # Shells (required so starship/fzf integrations inject into rc files)
  programs.zsh = {
    enable = true;
    syntaxHighlighting.enable = true;
    profileExtra = userBinPathSnippet;
    initContent = userBinPathSnippet;
  };
  programs.bash = {
    enable = true;
    profileExtra = userBinPathSnippet;
    initExtra = ''
      if [ -z "''${__HM_SESS_VARS_SOURCED-}" ] && [ -f "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh" ]; then
        . "$HOME/.nix-profile/etc/profile.d/hm-session-vars.sh"
      fi
      ${userBinPathSnippet}
    '';
  };

  # Git
  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "orion"; # Update with your name
        email = "you@example.com"; # Update with your email
      };
      init.defaultBranch = "main";
      pull.rebase = true;
    };
  };

  # Helix text editor
  programs.helix = {
    enable = true;
    defaultEditor = true;
    settings = {
      theme = "tokyonight";
      editor = {
        line-number = "relative";
        mouse = true;
        cursor-shape = {
          insert = "bar";
          normal = "block";
          select = "underline";
        };
      };
    };
  };

  # Micro text editor
  programs.micro = {
    enable = true;
    settings = {
      colorscheme = "darcula";
      softwrap = true;
    };
  };

  # WezTerm
  programs.wezterm = {
    enable = true;
    extraConfig = ''
      local wezterm = require 'wezterm'
      local config = wezterm.config_builder()

      config.color_scheme = 'Tokyo Night'
      config.font = wezterm.font 'JetBrains Mono'
      config.font_size = 13.0
      config.hide_tab_bar_if_only_one_tab = true
      config.window_decorations = "TITLE | RESIZE"

      return config
    '';
  };

  # Tmux (escapeTime = 0 prevents Esc lag in Helix)
  programs.tmux = {
    enable = true;
    mouse = true;
    baseIndex = 1;
    escapeTime = 0;
    terminal = "screen-256color";
    extraConfig = ''
      set -ga terminal-overrides ",*256col*:Tc"
    '';
  };

  # Starship prompt
  programs.starship = {
    enable = true;
    enableZshIntegration = true;
    enableBashIntegration = true;
  };

  # Fuzzy finder
  programs.fzf = {
    enable = true;
    enableZshIntegration = true;
    enableBashIntegration = true;
  };
}
