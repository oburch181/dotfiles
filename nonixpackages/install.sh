#!/usr/bin/env bash
set -euo pipefail

echo "Installing/updating non-Nix packages..."

# Ensure ~/.local/bin and ~/.pi/agent/bin are in PATH for the current session
# (and so pi's installer detects ~/.local/bin on PATH)
for dir in "$HOME/.local/bin" "$HOME/.pi/agent/bin"; do
  case ":$PATH:" in
    *":$dir:"*) ;;
    *) export PATH="$dir:$PATH" ;;
  esac
done

# Pi coding agent harness (https://pi.dev)
if ! command -v pi >/dev/null 2>&1; then
  echo "Installing pi..."
  curl -fsSL https://pi.dev/install.sh | sh
else
  echo "Updating pi and extensions ($(pi --version))..."
  pi update --all
fi

# Pi extensions (ensure required extensions are installed)
if command -v pi >/dev/null 2>&1; then
  PI_INSTALLED="$(pi list 2>/dev/null || true)"
  for pkg in "npm:pi-web-access" "npm:pi-subagents"; do
    if ! printf '%s\n' "$PI_INSTALLED" | grep -qF "$pkg"; then
      echo "Installing pi extension $pkg..."
      pi install "$pkg"
    fi
  done
fi

# Herdr (https://herdr.dev)
if ! command -v herdr >/dev/null 2>&1; then
  echo "Installing herdr..."
  curl -fsSL https://herdr.dev/install.sh | sh
else
  echo "Updating herdr..."
  if ! herdr update; then
    echo "Note: Could not update herdr (if running inside a herdr session, detach and run 'herdr update' manually). Continuing..."
  fi
fi

# Hermes Agent (https://hermesagent.com)
if ! command -v hermes >/dev/null 2>&1; then
  echo "Installing hermes..."
  curl -fsSL https://hermesagent.com/install.sh | bash -s -- --non-interactive
else
  echo "Updating hermes..."
  hermes update
fi

# OS-specific packages (Docker / Colima)
OS="$(uname -s)"
case "$OS" in
  Darwin)
    # Ensure Homebrew is installed and on PATH
    if ! command -v brew >/dev/null 2>&1; then
      if [ -x /opt/homebrew/bin/brew ]; then
        eval "$(/opt/homebrew/bin/brew shellenv)"
      elif [ -x /usr/local/bin/brew ]; then
        eval "$(/usr/local/bin/brew shellenv)"
      else
        echo "Installing Homebrew..."
        /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
        if [ -x /opt/homebrew/bin/brew ]; then
          eval "$(/opt/homebrew/bin/brew shellenv)"
        elif [ -x /usr/local/bin/brew ]; then
          eval "$(/usr/local/bin/brew shellenv)"
        fi
      fi
    fi

    echo "Updating Homebrew..."
    brew update

    BREW_PKGS=(colima docker docker-compose docker-buildx)
    TO_INSTALL=()
    TO_UPGRADE=()
    for pkg in "${BREW_PKGS[@]}"; do
      if brew list --formula "$pkg" >/dev/null 2>&1; then
        TO_UPGRADE+=("$pkg")
      else
        TO_INSTALL+=("$pkg")
      fi
    done

    if [ "${#TO_INSTALL[@]}" -gt 0 ]; then
      echo "Installing ${TO_INSTALL[*]} via Homebrew..."
      brew install "${TO_INSTALL[@]}"
    fi
    if [ "${#TO_UPGRADE[@]}" -gt 0 ]; then
      echo "Updating ${TO_UPGRADE[*]} via Homebrew..."
      brew upgrade "${TO_UPGRADE[@]}"
    fi

    # WezTerm cask on macOS (avoids nixpkgs source-build issues on aarch64-darwin)
    if brew list --cask wezterm >/dev/null 2>&1; then
      echo "Updating wezterm cask via Homebrew..."
      brew upgrade --cask wezterm || true
    elif [ ! -d /Applications/WezTerm.app ]; then
      echo "Installing wezterm cask via Homebrew..."
      brew install --cask wezterm
    fi

    # Ensure Docker CLI discovers Homebrew-installed compose & buildx plugins
    BREW_PREFIX="$(brew --prefix)"
    mkdir -p "$HOME/.docker/cli-plugins"
    for plugin in docker-compose docker-buildx; do
      if [ -e "${BREW_PREFIX}/lib/docker/cli-plugins/${plugin}" ]; then
        ln -sf "${BREW_PREFIX}/lib/docker/cli-plugins/${plugin}" "$HOME/.docker/cli-plugins/${plugin}"
      elif [ -x "${BREW_PREFIX}/bin/${plugin}" ]; then
        ln -sf "${BREW_PREFIX}/bin/${plugin}" "$HOME/.docker/cli-plugins/${plugin}"
      fi
    done
    ;;

  Linux)
    if ! command -v apt-get >/dev/null 2>&1; then
      echo "Warning: apt-get not found; skipping Docker Engine installation on Linux."
    else
      if [ ! -f /etc/apt/sources.list.d/docker.list ] && [ ! -f /etc/apt/sources.list.d/docker.sources ]; then
        echo "Adding Docker's official apt repository..."
        sudo apt-get update
        sudo apt-get install -y ca-certificates curl
        sudo install -m 0755 -d /etc/apt/keyrings
        sudo curl -fsSL https://download.docker.com/linux/ubuntu/gpg -o /etc/apt/keyrings/docker.asc
        sudo chmod a+r /etc/apt/keyrings/docker.asc
        # shellcheck disable=SC1091
        echo \
          "deb [arch=$(dpkg --print-architecture) signed-by=/etc/apt/keyrings/docker.asc] https://download.docker.com/linux/ubuntu \
          $(. /etc/os-release && echo "${UBUNTU_CODENAME:-$VERSION_CODENAME}") stable" | \
          sudo tee /etc/apt/sources.list.d/docker.list >/dev/null
      fi

      echo "Installing/updating Docker Engine..."
      sudo apt-get update
      sudo apt-get install -y docker-ce docker-ce-cli containerd.io docker-buildx-plugin docker-compose-plugin

      # Start/enable Docker daemon (supports systemd-enabled WSL/Ubuntu and non-systemd WSL)
      if [ -d /run/systemd/system ]; then
        sudo systemctl enable --now docker
      elif command -v service >/dev/null 2>&1; then
        sudo service docker start || true
      fi

      # Allow running docker without sudo
      if ! id -nG "$USER" | grep -qw docker; then
        echo "Adding $USER to the docker group (log out and back in for this to take effect)..."
        sudo usermod -aG docker "$USER"
      fi
    fi
    ;;

  *)
    echo "Unsupported OS for non-Nix Docker setup: $OS"
    ;;
esac

echo "Non-Nix packages complete."
