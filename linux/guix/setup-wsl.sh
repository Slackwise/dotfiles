#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
channels_file="$script_dir/channels.scm"
manifest_file="$script_dir/wsl-manifest.scm"
profile="$HOME/.guix-extra-profiles/wsl/wsl"

as_root() {
  if [[ "$(id -u)" -eq 0 ]]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  else
    echo "Root or sudo is required." >&2
    exit 1
  fi
}

configure_wsl() {
  if [[ "$(id -u)" -eq 0 ]]; then
    cat > /etc/wsl.conf <<'EOF'
[boot]
systemd=true
EOF
  else
    cat <<'EOF' | sudo tee /etc/wsl.conf >/dev/null
[boot]
systemd=true
EOF
  fi
}

if [[ "${1:-}" == "--configure-only" ]]; then
  configure_wsl
  exit 0
fi

configure_wsl

if ! command -v guix >/dev/null 2>&1; then
  if command -v apt-get >/dev/null 2>&1; then
    as_root apt-get update
    as_root apt-get install -y curl ca-certificates xz-utils
  fi

  if [[ "$(id -u)" -eq 0 ]]; then
    curl -fsSL https://git.savannah.gnu.org/cgit/guix.git/plain/etc/guix-install.sh | bash
  else
    curl -fsSL https://git.savannah.gnu.org/cgit/guix.git/plain/etc/guix-install.sh |
      sudo bash
  fi
fi

if ! command -v guix >/dev/null 2>&1; then
  echo "Guix was installed but is not on PATH. Start a new WSL shell and rerun this script." >&2
  exit 1
fi

mkdir -p "$HOME/.config/guix"
cp "$channels_file" "$HOME/.config/guix/channels.scm"
guix pull

export GUIX_PROFILE="$profile"
mkdir -p "$(dirname "$profile")"
guix package --manifest="$manifest_file" --profile="$profile"

bashrc_marker="# Slackwise Guix WSL profile"
bashrc="$HOME/.bashrc"
touch "$bashrc"
if ! grep -Fq "$bashrc_marker" "$bashrc"; then
  cat >> "$bashrc" <<EOF

$bashrc_marker
export GUIX_PROFILE="$profile"
export GUIX_LOCPATH="\$GUIX_PROFILE/lib/locale"
export PATH="\$GUIX_PROFILE/bin:\$PATH"
EOF
fi

echo "Guix WSL setup complete."
