# Personal Guix machine configs

- `channels.scm` – nonguix channel (`~/.config/guix/channels.scm`, then `guix pull`).
- `slackwise/system/core.scm` – shared base: locale, `slackwise` user, Vim as `EDITOR`.
- `netwise.guix.scm` – headless server.
- `fragwise.guix.scm` – GNOME/Wayland gaming desktop (Core Ultra 285K, RTX 5080).

The standalone Slackwise package channel is cloned at `channel/`. Add both
load paths:

```sh
sudo guix system -L linux/guix -L linux/guix/channel reconfigure linux/guix/fragwise.guix.scm
```

First time, authorize nonguix substitutes:
`guix archive --authorize < nonguix.pub` and pass
`--substitute-urls='https://ci.guix.gnu.org https://substitutes.nonguix.org'`.

Notes: untested. NVIDIA Blackwell requires the open kernel modules (enabled). `fragwise` expects partition labels `root`, `EFI`, `swap` and must build its own kernel/tuned packages (`-march=native`).
