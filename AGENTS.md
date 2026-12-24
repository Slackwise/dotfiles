# Agent instructions

## Local and ephemeral scripts

- Do not use Python for local or ephemeral automation scripts.
- Use Bash for the simplest scripts and for POSIX setup.
- Use PowerShell (`.ps1`) or a batch script (`.bat`/`.cmd`) for Windows-specific changes where it makes sense.
- Use Perl for Git-related scripts.
- Use nbb (ClojureScript) for advanced scripts and important scripts.
- Assume Node.js and nbb are available. If they are missing on a fresh machine, update `bootstrap.sh` to install Node.js and nbb; do not silently substitute Python.
- Keep new automation out of Python unless it is a permanent project script in an existing Python-based toolchain.
- Prefer the repository's existing shell, package-manager, and platform conventions over adding new runtimes.

## README policy

- Do not modify the repository's main `README.md`.
- README files may be added or maintained in subfolders when they document that
  folder's local tools or configuration.

## Runtime assumptions

`bootstrap.sh` is responsible for installing Node.js and npm when they are not
already present, and for installing nbb globally. New nbb tools may assume
Node.js and nbb and may use npm dependencies declared in a nearby
`package.json`.

## Windows and Unix conventions

- Use PowerShell for Windows-native file-system, registry, service, package, or process operations.
- Use Bash for POSIX setup and for invoking existing Unix-oriented dotfiles.
- On Windows, use Windows-style paths in PowerShell tools and commands.
- Validate the smallest relevant test or syntax check for each change.
