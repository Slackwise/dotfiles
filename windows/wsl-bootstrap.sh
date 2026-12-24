#!/usr/bin/env bash
set -euo pipefail

# Backward-compatible WSL systemd bootstrap for direct use inside WSL.
if [[ "$(id -u)" -ne 0 ]]; then
  echo "This script must run as root or via sudo." >&2
  exit 1
fi

cat > /etc/wsl.conf <<'EOF'
[boot]
systemd=true
EOF
