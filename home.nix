{ pkgs, username, homeDirectory, ... }:

let
  # Idempotently ensure user-installed non-Nix binaries (~/.local/bin, ~/.pi/agent/bin)
  # and Homebrew (on macOS) stay on PATH even in non-login bash shells or after /etc/profile
  # resets PATH when __HM_SESS_VARS_SOURCED=1.
  userBinPathSnippet = ''
    case ":$PATH:" in
      *":$HOME/.local/bin:"*) ;;
      *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
    case ":$PATH:" in
      *":$HOME/.pi/agent/bin:"*) ;;
      *) export PATH="$HOME/.pi/agent/bin:$PATH" ;;
    esac
    if [ -x /opt/homebrew/bin/brew ]; then
      eval "$(/opt/homebrew/bin/brew shellenv)"
    elif [ -x /usr/local/bin/brew ]; then
      eval "$(/usr/local/bin/brew shellenv)"
    fi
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

  # WezTerm (on macOS, installed via Homebrew cask in nonixpackages/install.sh
  # because nixpkgs wezterm can fail to compile from source on aarch64-darwin)
  programs.wezterm = {
    enable = true;
    package = if pkgs.stdenv.hostPlatform.isDarwin then pkgs.emptyDirectory else pkgs.wezterm;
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
