GNOME transparency
==================
From this directory, run `nbb install-theme.cljs` in a GNOME
desktop terminal on Ubuntu or CachyOS (not with sudo). It installs
Extension Manager if missing and a compatible Blur my Shell
release, then enables application, panel, and popup/menu blur
with window opacity kept at 255. Existing application exclusions
are preserved.

The installer uses nbb and Node.js built-in modules only; no
Perl, Python, or shell interpreter is required. Node.js and nbb
must already be installed (install nbb with `npm install -g nbb`).

The script links [gtk.css](gtk.css) into both
`~/.config/gtk-3.0/gtk.css` and `~/.config/gtk-4.0/gtk.css`,
backing up replaced files/links without overwriting older backups.
Rerunning preserves correct links and skips installed packages
and compatible extensions. Older GNOME/extension releases without
popup blur are rejected with an explanation.

Log out and back in if GNOME has not loaded the new extension,
and restart GTK apps to reload CSS. Some opaque themes,
libadwaita apps, and sandboxed apps may not honor the overrides.
