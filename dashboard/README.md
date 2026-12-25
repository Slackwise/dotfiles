# Dotfiles dashboard

An nbb terminal dashboard built with Ink and Reagent. It never runs an installer
on startup or refresh; select a script, enter arguments, and type `RUN` to execute it.

The repository's `bootstrap.sh` launches this script directly with nbb as its
final step. It installs the dashboard's local npm dependencies if they are
missing or don't match the manifest; the dashboard itself stays in this repo.
Bootstrap also installs the shared Node.js/nbb runtime when needed. Run it from
an interactive terminal; missing tools, dependency installation failures, or
failed launches are reported with a nonzero exit status. If the runtime was
just installed but is not yet on PATH, start a new terminal and rerun bootstrap.
Ink requires Node.js 18 or newer.

To set up dependencies once and launch it separately from the repository root:

```sh
cd dashboard && npm ci && cd ..
nbb --classpath . dashboard/main.cljs
nbb --classpath . dashboard/main.cljs --status
nbb --classpath . dashboard/test.cljs
```

In VS Code, run the **Dotfiles: Dashboard** task. Child nbb scripts use the
same nbb CLI that launched the dashboard. Launch from a real terminal, not an
output-only editor panel. `--status` works without a TTY and only performs
read-only checks, but requires the same local npm dependencies. Run `npm ci`
again in the dashboard folder after its dependency lockfile changes.

On Windows, the VS Code Bootstrap, Bash, and Git setup tasks use Git Bash at
`%ProgramFiles%\Git\bin\bash.exe`, rather than the Windows WSL Bash launcher.
Install Git for Windows there, or adjust those task commands to your Git Bash
location. When VS Code is opened inside WSL, the tasks use that environment's
`bash` instead.

## Controls

- Up/Down or j/k: choose a folder or script.
- Enter: expand/collapse a folder, or preview and run a script.
- Right: expand a folder. Left: collapse it or select its parent.
- o: review the selected script's most recent saved output.
- h: review recorded run history; Enter opens output for its top visible run.
- r: rediscover scripts and refresh local status.
- q: quit; Esc/q returns from output/history. PageUp/PageDown scrolls.

The bordered panels use terminal colors and adapt to the window size. The
dashboard is keyboard-operated; Ink does not provide mouse buttons here.

Arguments are a JSON array of strings, not shell syntax. For example:

```json
["-DistributionName", "GuixPersonal", "-Configuration", "Personal"]
```

No shell expansion is performed for Bash, PowerShell, Perl, or nbb arguments.
Windows batch files necessarily use `cmd.exe`; its expansion rules apply
(including `%VARIABLE%`). Double quotes and newlines in batch arguments are
rejected. Only enter arguments you trust. Batch files and Rakefiles run in
their containing folder; other scripts run at the repository root.

## Status and platform support

The dashboard discovers shell, PowerShell, nbb, Perl, batch, registry scripts,
and Rakefiles recursively, including local nested repositories.
Symlinked folders, dependencies, tests, outputs, Git metadata, library modules,
and the Guix package channel are excluded. Scripts absent locally are not listed.
The dashboard groups the visible scripts in expandable repository folders;
folder counts include matching scripts in nested folders. Root-level scripts
appear before folders. `--status` retains its flat, tab-separated output.
Nested repositories are discovered locally without hardcoding their scripts.
Bootstrap may clone a personal repository, but no longer runs its contents
automatically.

The dashboard displays the current OS and, on Linux, its distribution ID.
Linux reads `ID` from `/etc/os-release`, falling back to `/usr/lib/os-release`
only if the first file is absent. A missing, unreadable, or invalid ID is
reported in the dashboard and on standard error in `--status` mode; in that
case only shared Linux entries are shown.

Within `linux/`, distribution-specific folders are shown only when their name
matches the exact ID, rather than assuming `ID_LIKE` distributions are safe.
Shared top-level Linux and GNOME scripts remain visible on Linux; the GNOME
theme installer is restricted to Ubuntu and CachyOS, as required by that script.
Windows shows the Guix WSL PowerShell actions but not Linux-only installers;
other non-Linux platforms hide `linux/` scripts. Guix WSL's internal Linux
builder and boot scripts are not offered as normal host actions. Running the
dashboard inside WSL uses that Linux environment's own distribution, not the
Windows host. Existing run history remains accessible regardless of filtering.

`installed` means a specific read-only probe passed, not that every operation in
a script succeeded. Bash checks its link and login sourcing; Git checks the
global include; Vim checks its config and Vundle; Doom checks its clone and links;
PowerShell checks the selected PowerShell runtime's console profile link.
Guix image checks only test the default image's existence at the repository root.
WSL checks only the default `Guix` or `GuixTest` registration, not its health.
Custom image paths and distribution names are not inferred from history.
1Password is checked on the current PATH; restart the terminal after installation.
`unknown` means no reliable probe or no probe runtime; `error` means a check failed.
Recorded exit codes are shown separately and are never used as installation status.
Some older scripts can report exit zero despite internal failures.

On Windows, Bash scripts use Git Bash (standard Program Files or Scoop location),
not the legacy WSL Bash launcher. PowerShell prefers `pwsh`, then Windows
PowerShell. Run a separate dashboard inside WSL to configure that Linux
environment. Windows/WSL PowerShell tasks run on Windows. Other interpreters
must be on PATH; Windows `.cmd`/`.bat`
interpreter shims are not supported except for batch-script execution.
Guix WSL actions require the local `linux/guix/wsl` checkout and retain their
existing prompts, cleanup confirmations, and elevation behavior.

## Output and safety

During execution the dashboard releases the terminal's keyboard to the child.
stdout and stderr are shown live and saved together; input remains interactive.
Ctrl+C belongs to the running script. Output is piped, so programs needing a
full terminal/PTY or writing directly to a separate elevated console may not
have all output captured. The dashboard does not auto-elevate or bypass prompts.

History and logs persist in `~/.local/state/dotfiles-dashboard`, outside Git.
Set `DOTFILES_DASHBOARD_STATE` to choose another directory. Logs and arguments
may contain secrets; keep that folder private and delete individual logs and
history manually when no longer needed. Unix files are created owner-only;
Windows privacy depends on the directory's ACL. The output viewer strips
terminal controls and reads at most the last 256 KiB; full logs remain on disk.
Live output is the script's unmodified output.

All discovered scripts require confirmation, including destructive cleanup,
registry import, release publishing, and scripts that need input files. There
is no background installation or opt-in automation yet. Dashboard refresh does
not install missing dependencies.

Running bootstrap from inside the dashboard also attempts to launch the
dashboard at its end. Because child output is piped, that nested interactive
launch fails explicitly; run bootstrap directly in a terminal instead.
