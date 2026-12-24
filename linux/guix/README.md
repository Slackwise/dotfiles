# Guix configs

- `channels.scm` – nonguix channel (`~/.config/guix/channels.scm`, then `guix pull`).
- `slackwise/system/core.scm` – shared base: locale, `slackwise` user, Vim as `EDITOR`.
- `netwise.guix.scm` – headless server.
- `fragwise.guix.scm` – GNOME/Wayland gaming desktop (Core Ultra 285K, RTX 5080).
- `slackwise/packages/kernel.scm` – nonguix kernel + CachyOS BORE scheduler, `-march=native`.
- `scripts/deb2guix.py` – turn upstream .debs into Guix packages and keep them updated (`debs.json`).
- `scripts/nix2guix.scm` – port a Nixpkgs package: tries `guix import nix`, else evaluates with `nix eval` and writes a skeleton (inputs mapped via a table in the script).
- `scripts/proton-cachyos.sh` – install CachyOS's prebuilt Proton.
- `slackwise/packages/tuning.scm` – rebuild selected packages with `-march`.

```sh
sudo guix system -L linux/guix reconfigure linux/guix/fragwise.guix.scm
```

First time, authorize nonguix substitutes:
`guix archive --authorize < nonguix.pub` and pass
`--substitute-urls='https://ci.guix.gnu.org https://substitutes.nonguix.org'`.

Notes (untested; written without a Guix install):
- NVIDIA Blackwell requires the open kernel modules (enabled).
- Discord and VS Code are our own packages (`slackwise/packages/{discord,vscode}.scm`) repackaging the official .debs. Hashes are placeholders: run `scripts/deb2guix.py update` once (and whenever you want a new version). `generate` creates a module for a new Electron .deb.
- Proton: `scripts/proton-cachyos.sh` installs CachyOS's prebuilt x86-64-v3 build. Rebuilding it isn't practical under Guix (it needs Valve's Steam Runtime SDK containers).
- The CachyOS patch is chosen by the kernel's major.minor series; update the pinned commit/hash in `kernel.scm` if that series is missing.
- `-march=native` is resolved by GCC on the building machine, so build fragwise's tuned packages and kernel on fragwise itself.
- `fragwise` expects partition labels `root`, `EFI`, `swap`.
