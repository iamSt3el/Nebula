<div align="center">

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/logo/nebula-dark.svg">
  <img src="assets/logo/nebula-light.svg" alt="Nebula logo" width="96">
</picture>

# Nebula

A Material You desktop shell for Hyprland, built with [Quickshell](https://quickshell.outfoxxed.me).

[![Stars](https://img.shields.io/github/stars/iamSt3el/Nebula?style=flat-square&color=9ed49d&labelColor=1a1c19)](https://github.com/iamSt3el/Nebula/stargazers)
[![License](https://img.shields.io/badge/license-GPL%20v3-9ed49d?style=flat-square&labelColor=1a1c19)](LICENSE)
[![Tour](https://img.shields.io/badge/watch-the%20tour-9ed49d?style=flat-square&logo=youtube&logoColor=white&labelColor=1a1c19)](https://youtu.be/aURS79IFEs8)
[![Website](https://img.shields.io/badge/website-iamst3el.github.io%2FNebula-9ed49d?style=flat-square&labelColor=1a1c19)](https://iamst3el.github.io/Nebula/)

**[Website](https://iamst3el.github.io/Nebula/)** · [Install](#install) · [Guides](#guides) · [Command line](#command-line) · [Theming apps](#theming-other-apps)

<br>

<img src="assets/showcase/desktop-blossom.jpg" alt="Nebula in a light theme: the bar along the bottom edge with workspaces, the dock and status items, a now-playing pill at the top, a big two-tone clock on the left and widgets for the calendar, music, disk, CPU and weather, over a pink blossom tree under a blue sky" width="100%">

</div>

## What's inside

- **Colours from your wallpaper.** A Material You palette for the shell, and for your other apps if you want it.
- **Zero-G, the edit mode.** Press `Super + Shift + E` and drag the bar, dock and widgets around on the screen itself. Any edge works, and you can undo.
- **Dashboard and desktop widgets** for time, weather, music and your machine, on grids you build yourself.
- **Launcher** for apps, maths (`=`), shell commands (`>`), emoji (`:`) and open windows (`w`).
- **Lock screen** with four animated layouts, and an optional greetd greeter.
- **Screen capture** of an area, a window or the whole screen, as a picture or a recording. There is a colour picker, and you can copy text straight off the screen.
- **Wallpaper gallery** for your own pictures and videos, with Wallhaven search and downloads.
- **Your phone over KDE Connect:** files, links and clipboard in a panel, and its battery, notifications and calls in the bar.
- **Notifications and clipboard history.**

## Install

Arch Linux only.

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/iamSt3el/Nebula/master/install.sh)
```

Run it from a terminal inside Hyprland. It first lists what it needs, what it installs and what
it changes on your computer, and does nothing until you press Enter. To see only that list, run
the script with `--plan`. Then it updates your system, installs Quickshell and the fonts, builds
the interface plugin and opens the install window. **What it installs** in that window shows what
is left, with every package name, and ticks it off while it works. Type your password once and it
starts. While it works it asks a few questions: your wallpaper, dark or light, Nebula's shortcuts
and its login screen. Answer them, or press **Choose for me**. You can hide the window and carry
on; it comes back when Nebula is ready. Features, layouts and the rest are in Settings afterwards,
and `nebula setup` opens the same window again to change your answers. To answer the questions in the
terminal instead, run the script with `--no-wizard`; `-f` installs everything without asking.

The installer pulls the packages, builds the plugins, sets up Python, and compiles the
`nebula` command and installs it to `/usr/local/bin`. For Hyprland it adds
`~/.config/hypr/nebula/` with what the shell needs (its shortcuts, layer rules, environment
and `nebula start`) and one `require` line per file in your `hyprland.lua`. If you have
your own `hyprland.lua`, nothing else is touched. Nebula's shortcuts are added only if you
say yes to them in the install window, which tells you how many clash with yours; you can also
require `~/.config/hypr/nebula/keybinds.lua` yourself later.
Without one, it copies a starter config
(`hyprland.lua` plus `lua/` with monitors, settings, animations, rules and keybinds),
offering to back up the folder first.

The Displays, Windows, Keyboard & mouse and Shortcuts pages in Settings are off until you
turn them on in Settings › Features. Each one saves either to a file Nebula owns in
`~/.config/hypr/nebula/`, or into a marked block at the end of a file of yours that you
pick. Nebula never rewrites anything outside that block.

It can also set up kitty (`~/.config/kitty/kitty.conf`), the Starship prompt and the Nebula
greeter, a fastfetch header in your palette that opens each new terminal, backing up your
own files first.

> [!IMPORTANT]
> Nebula needs **Hyprland 0.56 or newer with a Lua config** (`~/.config/hypr/hyprland.lua`).
> The classic `hyprland.conf` format is not supported: the shell sends Hyprland its
> commands in Lua, which a `.conf` setup rejects. The installer's `hyprland.lua` is
> built from Hyprland's own defaults, so a `.conf` user starts from a working Lua config.

When it finishes, Nebula starts with the wallpaper and colours you picked. Log in again
once so new group memberships apply. Running the installer again replaces the files in `~/.config/hypr/nebula/`
that it ships. If you had edited one, your copy stays next to it as a `.bak` file, but it is
better to keep your own changes in a file of your own.

## Updating

Nebula checks GitHub every few hours. When there is a new version you get a notification
with **Update** and **Later**. Update opens the setup window in update mode: it lists what
changed, pulls the new version, rebuilds only what the update touched (packages, plugins,
the `nebula` command or `~/.config/hypr/nebula/`), and restarts the shell. It asks for your
password only when a step needs it. Later hides that version until the next one comes out.

You can also update yourself:

- **Settings › About › Updates** shows what is new and has an Update button. The switch
  there turns the notifications off.
- **From a terminal**, run `nebula update`. It prints the new changes, asks once, then does
  the same steps as the window. `nebula update check` only looks.

Your settings, layouts, wallpapers and your own `hyprland.lua` stay as they are. If you
have edited files inside the Nebula folder, the update stops and tells you to commit or
stash them first.

## Guides

- **Start here:** [Install](https://iamst3el.github.io/Nebula/install.html), [Hyprland setup](https://iamst3el.github.io/Nebula/hyprland.html), [Keybindings](https://iamst3el.github.io/Nebula/keybindings.html), [Settings](https://iamst3el.github.io/Nebula/settings.html)
- **Make it yours:** [Desktop widgets](https://iamst3el.github.io/Nebula/widgets.html), [Launcher](https://iamst3el.github.io/Nebula/launcher.html), [Theming other apps](https://iamst3el.github.io/Nebula/theming.html), [Phone](https://iamst3el.github.io/Nebula/filedrop.html)
- **Keep it running:** [Updating](https://iamst3el.github.io/Nebula/updating.html), [Dependencies](https://iamst3el.github.io/Nebula/dependencies.html), [Troubleshooting](https://iamst3el.github.io/Nebula/troubleshooting.html)

## Command line

The shell does its background work through one command, and you can use it too:

```bash
nebula start                          # or stop, restart
nebula setup                          # change the wallpaper, shortcuts, login or terminal look
nebula keys use nebula                # only Nebula's shortcuts (or both, or mine)
nebula update                         # get the latest Nebula (check: only look)
nebula wallpaper set ~/wallpaper/forest.png
nebula scheme set --mode light        # or --variant vibrant
nebula apps                           # which apps follow the palette
nebula doctor                         # anything missing?
nebula uninstall                      # take Nebula out again (--purge deletes settings too)
```

`nebula help` lists everything else.

## Theming other apps

The palette is always written to `~/.cache/quickshell/colors.json`. Nebula can also
write it into kitty, tmux, Starship, btop, Hyprland, GTK, Qt, Papirus folders, Firefox and Zen
(through Pywalfox), Obsidian, Waybar and nwg-dock, using matugen-style templates in
`~/.config/matugen/templates/`. Pick the apps with
`nebula apps enable|disable <id>`. If a file is one you wrote yourself, Nebula keeps
it as `<file>.bak` before replacing it the first time.

## Credits

[end_4](https://github.com/end-4) for inspiration, Quickshell patterns and
[rounded-polygon-qmljs](https://github.com/end-4/rounded-polygon-qmljs) ·
[soramane](https://github.com/soramanew) for design inspiration ·
[outfoxxed](https://outfoxxed.me/) for [Quickshell](https://quickshell.outfoxxed.me)

## License

[GNU GPL v3.0](LICENSE) · © 2026 iamSt3el

The material shape geometry in `plugins/Nebula/shapes.cpp` is a C++ port of
rounded-polygon-qmljs by end_4, used under its original
[Apache License 2.0](modules/MatrialShapes/LICENSE).
