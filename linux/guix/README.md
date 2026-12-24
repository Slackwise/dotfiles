# Personal Guix machine configs

- `channels.scm` – nonguix channel (`~/.config/guix/channels.scm`, then `guix pull`).
- `slackwise/system/core.scm` – shared base: locale, `slackwise` user, Vim as `EDITOR`.
- `netwise.guix.scm` – headless server.
- `fragwise.guix.scm` – GNOME/Wayland gaming desktop (Core Ultra 285K, RTX 5080).
- `wsl-manifest.scm` – packages for a Guix user profile in WSL2.
- `setup-wsl.sh` – configure systemd and install/initialize Guix in WSL.
- `../../windows/setup-guix-wsl.ps1` – Windows launcher for WSL setup.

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
.\windows\setup-guix-wsl.ps1 -Distro Ubuntu
```

The launcher enables WSL systemd, restarts WSL, installs Guix when absent,
copies `channels.scm`, runs `guix pull`, and creates
`~/.guix-extra-profiles/wsl/wsl`.

Notes: untested. NVIDIA Blackwell requires the open kernel modules (enabled). `fragwise` expects partition labels `root`, `EFI`, `swap` and must build its own kernel/tuned packages (`-march=native`).
