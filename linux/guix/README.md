# Personal Guix machine configs

- `channels.scm` – Slackwise and Nonguix channels for personal Guix builds.
- `slackwise/system/core.scm` – shared base: locale, `slackwise` user, Vim as `EDITOR`.
- `netwise.guix.scm` – headless server.
- `fragwise.guix.scm` – GNOME/Wayland gaming desktop (Core Ultra 285K, RTX 5080).
- `wsl-system.scm` – personal Guix System WSL2 operating-system declaration.
- `wsl/` – standalone public `guix-wsl2` setup repository for WSL2.

The standalone Slackwise package channel is cloned at `channel/`. Add both
load paths:

```sh
sudo guix system -L linux/guix -L linux/guix/channel reconfigure linux/guix/fragwise.guix.scm
```

First time, authorize nonguix substitutes:
`guix archive --authorize < nonguix.pub` and pass
`--substitute-urls='https://ci.guix.gnu.org https://substitutes.nonguix.org'`.

## WSL2 setup

From Windows 11 PowerShell:

```powershell
.\linux\guix\wsl\build.ps1
```

For this personal dotfiles configuration, use:

```powershell
.\linux\guix\setup-wsl.ps1
```

The launcher builds a Guix System WSL2 image using a disposable Ubuntu builder.
See `wsl/README.md` for importing the image.

The VS Code tasks are:

1. **Guix WSL: Build** creates a Guix 1.5.0 image that starts as `root` at
   `%TEMP%\guix-wsl2-x86_64.tar.gz`, with a build manifest beside it. It
   refuses to overwrite an existing image or manifest.
2. **Guix WSL: Install** imports that image under the name you enter (default
   `Guix`). It refuses to overwrite an existing distribution or install
   directory and leaves the default WSL distribution unchanged.
3. **Guix WSL: Release** publishes that same image using the 1Password item
   `Guix WSL2 Release API Token`. The release step requires Git, GitHub CLI,
   1Password CLI, and a clean source revision already pushed to `origin/main`.
   Set `OP_ACCOUNT` if the item is available in more than one 1Password account.

The tasks use the Microsoft Store PowerShell executable at
`%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe`. Run `passwd` after login.
The personal configuration remains available through `setup-wsl.ps1`.

Notes: untested. NVIDIA Blackwell requires the open kernel modules (enabled). `fragwise` expects partition labels `root`, `EFI`, `swap` and must build its own kernel/tuned packages (`-march=native`).
