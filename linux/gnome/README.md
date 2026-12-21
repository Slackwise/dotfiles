GNOME transparency
==================
From this directory, run `nbb install-theme.cljs` in a GNOME
desktop terminal on Ubuntu or CachyOS (not with sudo). It installs
Extension Manager if missing and compatible Blur my Shell and
Dash to Panel releases, then enables application and popup/menu
blur. Panel blur is disabled.
Applications use the corresponding Default pipeline in light and dark
modes; Liquid Glass remains selected for the panel. Popups use the
corresponding Dock pipeline and dialog backdrops use Backdrop.
Window opacity stays at 255; fullscreen application blur is disabled.
Existing application exclusions
are preserved. Dynamic opacity is disabled so blur remains active
while an application is focused. GTK window corners and the
application blur use a 5px radius; maximized and tiled windows
keep their square GTK edges. Blur my Shell also squares maximized
windows; its handling of tiled windows can differ by version.

The installer provides Roboto, Roboto Condensed, Roboto Mono, Roboto
Slab, Roboto Serif, and Roboto Flex, including their available weights
and styles. It uses distribution packages where available and obtains
missing styles from the official Google Fonts repository. GNOME's
interface font is set to Roboto Condensed without changing its size;
the GTK stylesheet uses Roboto for content and Roboto Condensed for
common controls, titles, menus, and sidebars. Apps can override these
fonts, and GTK cannot distinguish every control from content; code
and other monospace widgets keep their monospace font.

The GTK stylesheet sets the accent to `#95DBC1`, including common
buttons, switches, checks, selections, and progress indicators.
Apps and themes can hard-code other colors, and this does not change
the GNOME Shell accent; GNOME's system setting accepts preset colors
rather than arbitrary hex values.

The installer uses nbb and Node.js built-in modules only; no
Perl, Python, or shell interpreter is required. Node.js and nbb
must already be installed (install nbb with `npm install -g nbb`).

The script links [gtk.css](gtk.css) into both
`~/.config/gtk-3.0/gtk.css` and `~/.config/gtk-4.0/gtk.css`,
backing up replaced files/links without overwriting older backups.
Rerunning preserves correct links and skips installed packages
and compatible extensions. Older GNOME/extension releases without
popup blur or the required pipelines are rejected with an explanation.
If a preset was deleted, restore it from a backup before rerunning;
existing custom pipelines are not overwritten.

Dash to Panel's Style page and its option dialogs are restored to
the saved settings, including 35% panel background opacity with
dynamic opacity enabled for all windows at a 100% target, and 20%
focused-window highlight opacity.
Other preference pages, including
monitor-specific layout, are left unchanged.

Log out and back in if GNOME has not loaded the new extension,
and fully quit/reopen GTK apps to reload CSS. Already-open windows
do not reload this file automatically, and opening a new window
in the same process is not enough. For Files, finish any file
operations, run `nautilus --quit`, then reopen Files from the app
launcher.

Frosted glass chrome
-------------------
The CSS removes the opaque window background underneath the
titlebar. In libadwaita split views, the sidebar and its toolbar
are 70% opaque; the content pane and its toolbar are 80% opaque.
Single-pane libadwaita toolbars also use the 80% content tint;
other headerbars use the 70% theme-matched tint.
Preference cards and their input rows remain opaque. It
handles libadwaita toolbar and sidebar containers, as used in
Files and Settings, without stacking multiple tints. GTK menus
are opaque for readability over application content.

Inspired by Aura Glass's single-material layering, this keeps
your current theme's light/dark palette. GTK client-side window
controls use rectangular targets at least 46px wide and high,
with neutral hover and red close-hover backgrounds, while
retaining the theme's icons.
GTK 3 keeps any spacing imposed by the application's titlebar.
It does not install Aura Glass's theme stack, patches, helper
extensions, fonts, icons, or services. The existing Blur my Shell
extension supplies the compositor effect; the shared CSS remains
compatible with both GTK 3 and GTK 4.

GTK CSS supplies transparency, not blur: Blur my Shell blurs the
desktop behind those transparent surfaces. Do not lower window
opacity, which would also fade text, icons, and controls.
Use a textured wallpaper or place another window behind the
titlebar to see the effect; a uniform background will look flat.
The 80% page tint is a starting point, not a contrast
guarantee: busy or unusually bright backgrounds, dimmed text, and
accessibility settings can still reduce readability. Increase it
toward 1.0 in `gtk.css` if needed. Apps with their own opaque
document views or controls keep those surfaces opaque.

Apps with their own opaque intermediate containers may need
app-specific selectors. Server-side titlebars, non-GTK apps, and
sandboxed apps that cannot access the CSS are not covered. This
is a user stylesheet override, not an official libadwaita theme.
Frames without an alpha channel are kept opaque to avoid artifacts.
