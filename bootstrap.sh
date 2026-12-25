#!/usr/bin/env bash
# Idempotent setup script for this dotfiles repo.
# Detects Windows / macOS / Linux (Ubuntu, Arch, CachyOS, Gentoo, Guix) and installs
# the tools needed to use these dotfiles, wires up bashrc and git config,
# then launches the nbb dashboard directly from this repo.
set -uo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
dotfiles_dir="$script_dir"

log()     { echo "==> $*"; }
warn()    { echo "!!  $*" >&2; }
command_exists() { command -v "$1" >/dev/null 2>&1; }

# DETECT OPERATING SYSTEM ----------------------------------------------------
detected_os="Unknown"
distro_id=""

case "$(uname -s 2>/dev/null)" in
  Linux*)
    detected_os="Linux"
    if [[ -f /etc/os-release ]]; then
      # shellcheck disable=SC1091
      distro_id="$(. /etc/os-release && echo "${ID:-}")"
    fi
    ;;
  Darwin*)
    detected_os="macOS"
    ;;
  MINGW*|MSYS*|CYGWIN*)
    detected_os="Windows"
    ;;
  *)
    if [[ "${OS:-}" == "Windows_NT" ]]; then
      detected_os="Windows"
    fi
    ;;
esac

log "Detected OS: $detected_os${distro_id:+ ($distro_id)}"

# INSTALL NODE.JS -------------------------------------------------------------
is_work_machine() {
  shopt -s nocasematch
  [[ "$(hostname 2>/dev/null)" == F01-* ]]
  local result=$?
  shopt -u nocasematch
  return $result
}

install_node_windows_work() {
  if command_exists nvs; then
    log "nvs already installed."
    return
  fi
  if ! command_exists winget; then
    warn "winget not found; cannot install nvs. Install it manually: https://github.com/jasongin/nvs"
    return
  fi
  log "Installing nvs (Node Version Switcher) via winget..."
  winget install --exact --id jasongin.nvs
}

install_node_windows_personal() {
  if command_exists node; then
    log "Node.js already installed."
  elif ! command_exists curl; then
    warn "curl not found; cannot download the Node.js MSI. Install it manually: https://nodejs.org/"
  else
    log "Looking up the latest Node.js version..."
    local latest_version msi_url msi_path
    latest_version="$(curl -fsSL https://nodejs.org/dist/index.json | grep -o '"version": *"[^"]*"' | head -n1 | grep -o 'v[0-9][0-9.]*')"

    if [[ -z "$latest_version" ]]; then
      warn "Could not determine latest Node.js version; install it manually: https://nodejs.org/"
    else
      msi_url="https://nodejs.org/dist/${latest_version}/node-${latest_version}-x64.msi"
      msi_path="$(mktemp -u "${TMPDIR:-/tmp}/node-XXXXXX.msi")"
      log "Downloading Node.js $latest_version from $msi_url..."
      curl -fsSL -o "$msi_path" "$msi_url"
      log "Installing Node.js $latest_version via msiexec (progress bar will appear)..."
      msiexec.exe //i "$(cygpath -w "$msi_path" 2>/dev/null || echo "$msi_path")" //passive //norestart
      rm -f "$msi_path"
    fi
  fi

  if ! command_exists winget; then
    warn "winget not found; cannot install build tools. Install Python and Visual Studio Build Tools manually."
    return
  fi

  if command_exists python || command_exists python3; then
    log "Python already installed."
  else
    log "Installing Python via winget..."
    winget install --exact --id Python.Python.3.12
  fi

  if winget list --id Microsoft.VisualStudio.2022.BuildTools -e >/dev/null 2>&1; then
    log "Visual Studio Build Tools already installed."
  else
    log "Installing Visual Studio Build Tools (C++ workload) via winget..."
    winget install --exact --id Microsoft.VisualStudio.2022.BuildTools --override \
      "--quiet --wait --add Microsoft.VisualStudio.Workload.VCTools --includeRecommended"
  fi
}

install_node_windows() {
  if is_work_machine; then
    log "Work machine detected (hostname starts with F01-); installing nvs."
    install_node_windows_work
  else
    log "Personal machine/server detected; installing vanilla Node.js and build tools."
    install_node_windows_personal
  fi
}

install_node_linux() {
  if command_exists node || command_exists nodejs; then
    log "Node.js already installed."
    return
  fi

  case "$distro_id" in
    ubuntu|debian)
      log "Installing Node.js via apt..."
      sudo apt-get update && sudo apt-get install -y nodejs npm
      ;;
    arch|cachyos|manjaro)
      log "Installing Node.js via pacman..."
      sudo pacman -Sy --needed --noconfirm nodejs npm
      ;;
    gentoo)
      log "Installing Node.js via emerge..."
      sudo emerge --ask=n net-libs/nodejs
      ;;
    guix)
      log "Installing Node.js via guix..."
      guix install node
      ;;
    *)
      warn "Unrecognized Linux distro ('$distro_id'); install Node.js manually."
      ;;
  esac
}

install_node_macos() {
  if command_exists node; then
    log "Node.js already installed."
    return
  fi
  if ! command_exists brew; then
    warn "Homebrew not found; cannot install node. Install it manually: https://nodejs.org/"
    return
  fi
  log "Installing Node.js via Homebrew..."
  brew install node
}

case "$detected_os" in
  Windows) install_node_windows ;;
  Linux)   install_node_linux ;;
  macOS)   install_node_macos ;;
  *)       warn "Unknown OS; skipping Node.js installation." ;;
esac

# INSTALL NBB (GLOBAL NPM PACKAGE) -------------------------------------------
if command_exists nbb; then
  log "nbb already installed."
elif command_exists npm; then
  log "Installing nbb globally via npm..."
  npm install -g nbb
else
  warn "npm not found; cannot install nbb."
fi

# GIT CONFIG ------------------------------------------------------------------
if command_exists git; then
  log "Running git/git-config.sh..."
  bash "$dotfiles_dir/git/git-config.sh"
else
  warn "git not found; skipping git config setup."
fi

# BASHRC INSTALL --------------------------------------------------------------
if [[ "${Sw_BASHRC_READ:-}" == "true" ]]; then
  log "Personal bashrc already active in this session; skipping bashrc-install.sh."
else
  log "Running bash/bashrc-install.sh..."
  bash "$dotfiles_dir/bash/bashrc-install.sh"
fi

# PERSONAL SCRIPTS REPO (slackwise only) --------------------------------------
if [[ "${USER:-${USERNAME:-}}" == "slackwise" ]]; then
  scripts_dir="$dotfiles_dir/scripts"

  if [[ -d "$scripts_dir/.git" ]]; then
    log "scripts repo already cloned."
  else
    if command_exists git; then
      log "Cloning git@github.com:Slackwise/scripts.git into scripts/..."
      git clone git@github.com:Slackwise/scripts.git "$scripts_dir"
    else
      warn "git not found; cannot clone scripts repo."
    fi
  fi
fi

# ADD windows/bin TO USER PATH (Windows only) ---------------------------------
if [[ "$detected_os" == "Windows" ]]; then
  windows_bin_dir="$(cygpath -w "$dotfiles_dir/windows/bin" 2>/dev/null || echo "$dotfiles_dir/windows/bin")"

  if ! command_exists reg.exe; then
    warn "reg.exe not found; cannot update user PATH. Add $windows_bin_dir to your PATH manually."
  else
    current_user_path="$(reg.exe query 'HKCU\Environment' //v Path 2>/dev/null | sed -n 's/^.*Path[ \t]*REG_[A-Z_]*[ \t]*//p')"

    if [[ ";${current_user_path};" == *";${windows_bin_dir};"* ]]; then
      log "windows/bin already in user PATH."
    else
      new_user_path="${current_user_path:+${current_user_path};}${windows_bin_dir}"
      log "Adding $windows_bin_dir to user PATH..."
      reg.exe add 'HKCU\Environment' //v Path //t REG_EXPAND_SZ //d "$new_user_path" //f >/dev/null
    fi
  fi
fi

# ADD C:\bin TO SYSTEM PATH (Windows only, requires elevation) ---------------
if [[ "$detected_os" == "Windows" ]]; then
  system_bin_dir='C:\bin'
  system_env_key='HKLM\SYSTEM\CurrentControlSet\Control\Session Manager\Environment'

  if ! command_exists reg.exe; then
    warn "reg.exe not found; cannot update system PATH. Add $system_bin_dir to it manually."
  else
    current_system_path="$(reg.exe query "$system_env_key" //v Path 2>/dev/null | sed -n 's/^.*Path[ \t]*REG_[A-Z_]*[ \t]*//p')"

    if [[ ";${current_system_path};" == *";${system_bin_dir};"* ]]; then
      log "$system_bin_dir already in system PATH."
    elif ! command_exists powershell.exe; then
      warn "powershell.exe not found; cannot elevate. Add $system_bin_dir to the system PATH manually."
    else
      new_system_path="${current_system_path:+${current_system_path};}${system_bin_dir}"
      log "Adding $system_bin_dir to system PATH (elevation prompt will appear)..."

      # Elevating reg.exe directly is finicky to quote from bash, so run it via a temp batch file instead.
      elevate_bat="$(mktemp -u "${TMPDIR:-/tmp}/system-path-XXXXXX.bat")"
      printf 'reg add "%s" /v Path /t REG_EXPAND_SZ /d "%s" /f\n' "$system_env_key" "$new_system_path" > "$elevate_bat"
      elevate_bat_win="$(cygpath -w "$elevate_bat" 2>/dev/null || echo "$elevate_bat")"

      if ! powershell.exe -NoProfile -Command "\$p = Start-Process -FilePath '$elevate_bat_win' -Verb RunAs -Wait -PassThru; exit \$p.ExitCode"; then
        warn "Could not update system PATH (elevation was declined or failed). Add $system_bin_dir to it manually."
      fi

      rm -f "$elevate_bat"
    fi
  fi
fi

# LAUNCH DASHBOARD ------------------------------------------------------------
if ! command_exists nbb; then
  warn "nbb is not on PATH; cannot launch the dashboard. Start a new terminal after installing Node.js and nbb, then rerun bootstrap.sh."
  exit 1
fi

if ! command_exists npm; then
  warn "npm is not on PATH; cannot check the dashboard's local dependencies."
  exit 1
fi

if ! (cd "$dotfiles_dir/dashboard" && npm ls --omit=dev --depth=0 >/dev/null 2>&1); then
  log "Installing the dashboard's local npm dependencies..."
  if ! (cd "$dotfiles_dir/dashboard" && npm ci --no-audit --no-fund); then
    warn "Could not install the dashboard's local npm dependencies."
    exit 1
  fi
fi

log "Bootstrap setup steps finished. Launching the dashboard..."
nbb --classpath "$dotfiles_dir" "$dotfiles_dir/dashboard/main.cljs"
dashboard_status=$?
if [[ "$dashboard_status" -ne 0 ]]; then
  warn "Dashboard exited with status $dashboard_status. Launch bootstrap.sh from an interactive terminal."
fi
exit "$dashboard_status"
