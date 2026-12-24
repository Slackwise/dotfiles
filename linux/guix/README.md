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

In VS Code, run **Guix WSL: Build and start test** to build the Guix 1.5.0
release image and import it as `GuixTest`. The build and import tasks are also
available separately. They do not overwrite an existing image, distribution,
or install directory. The image is stored at `%TEMP%\guix-wsl2-x86_64.tar.gz`;
the distribution uses `%LOCALAPPDATA%\WSL\GuixTest`. The VS Code tasks use
the Microsoft Store PowerShell executable at `%LOCALAPPDATA%\Microsoft\WindowsApps\pwsh.exe`.
Run `passwd` after login.

For a persistent installation, run **Guix WSL: Build and install production**
and choose the stock release (`guest`) or the personal configuration
(`slackwise`). Stock uses Guix 1.5.0; personal builds from the rolling channels
in `channels.scm`, including the Slackwise `dev` branch, and may take longer.
The task requires the `experiment/local-releases` branch of the `wsl/` clone
until those builder changes are merged. Stock builds also require Git for
Windows; the task includes its standard installation directory in `PATH`.

The images are stored separately as `%TEMP%\guix-wsl2-production-stock.tar.gz`
and `%TEMP%\guix-wsl2-production-personal.tar.gz`. The stock build also writes
a `.build.json` manifest next to its image. The task installs as `Guix` under
`%LOCALAPPDATA%\WSL\Guix`, refuses to overwrite existing images, manifests,
distributions, or install directories, and does not change the default WSL
distribution. Run `passwd` after login.

For the separate experimental path, run **Guix WSL: Build and install VM
experiment**. It downloads and verifies the official Guix 1.5.0 VM image,
uses its Guix store to build a fresh stock headless WSL image, and installs it
as `GuixVM` under `%LOCALAPPDATA%\WSL\GuixVM`. It does not import the VM's
desktop system or retain all of its desktop packages. The image is saved as
`%TEMP%\guix-wsl2-production-vm.tar.gz`. Existing images, distributions and
install directories are not overwritten, and the WSL default is unchanged.
This experiment requires significant temporary disk space and network access;
see `wsl/BUILD.md` for details.

Notes: untested. NVIDIA Blackwell requires the open kernel modules (enabled). `fragwise` expects partition labels `root`, `EFI`, `swap` and must build its own kernel/tuned packages (`-march=native`).
