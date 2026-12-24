# Guix packages and tools

Reusable pieces, meant to move to their own repo/channel (`.guix-channel` included; depends on nonguix).

- `slackwise/packages/discord.scm`, `vscode.scm` – repackaged official .debs. Hashes are placeholders: run `scripts/deb2guix.py update`.
- `slackwise/packages/kernel.scm` – nonguix kernel + CachyOS BORE scheduler, `-march=native`. The CachyOS patch dir is chosen by the kernel's major.minor; bump the pinned commit/hash if missing.
- `slackwise/packages/tuning.scm` – rebuild packages with `-march=native` (build on the target machine; native is resolved by the builder's GCC).
- `scripts/deb2guix.py` – `update` refreshes versions/hashes from `debs.json`; `generate` makes a module from an Electron .deb.
- `scripts/nix2guix.scm` – port a Nixpkgs package: tries `guix import nix`, else `nix eval` + skeleton.
- `scripts/proton-cachyos.sh` – install CachyOS's prebuilt x86-64-v3 Proton (rebuilding it needs Valve's Steam Runtime SDK containers).

Untested; written without a Guix install.
