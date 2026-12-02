# github-graph

Your GitHub contribution graph as a desktop widget for **Hyprland**, built with
[Quickshell](https://quickshell.org). It sits on your wallpaper as a blurred glass panel,
follows your wallpaper's colours, and can also show up on a Quickshell lock screen.

<p align="center">
  <img src="docs/desktop-forest.jpg" width="49%" alt="The widget in warm gold on a misty forest wallpaper">
  <img src="docs/desktop-space.jpg" width="49%" alt="The widget in pale blue on a dark solar-system wallpaper">
</p>
<p align="center"><sub>The same widget on two wallpapers: in <i>Automatic</i> mode its colours follow the wallpaper.</sub></p>

- **Move and resize** by dragging. The corner scales the squares; the right edge shows more
  or fewer weeks (the oldest drop off on the left). Squares always stay square.
- **Hover** a square for the date and the number of contributions.
- **Right-click** for colours, refresh, reset and locking the layout in place.
- **Colours:** GitHub green, *Automatic* (follows your wallpaper live, see below), or any
  colour you like, with presets, a hex field and an eyedropper.
- Stays below your windows, fades out under fullscreen apps, survives shell restarts
  (`killall qs`), and keeps itself above shells that draw their wallpaper on the same layer.
- No token needed for public activity. Data refreshes every 3 hours.

![Hovering a square shows its date and count](docs/hero.png)

![GitHub green, Automatic and Custom colours](docs/modes.png)

![The right-click menu](docs/menu.png)

## Requirements

- [Hyprland](https://hyprland.org)
- [Quickshell](https://quickshell.org/docs/guide/install-setup/) (`qs`), tested with 0.3
- Python 3.11 or newer (standard library only)
- systemd (for the refresh timer)
- Optional: [hyprpicker](https://github.com/hyprwm/hyprpicker) for the eyedropper
- Optional fonts: *Rubik* for text and *Material Symbols Rounded* for the menu icons
  (plain symbols are used without it)

## Install

```sh
git clone https://github.com/imeriarlind/github-graph.git
cd github-graph
./install.sh
```

The installer asks for your GitHub username, copies the app to
`~/.local/share/github-graph`, enables a systemd user timer that refreshes the data every
3 hours, fetches your graph once and starts the widget. It doesn't need root and doesn't
touch your Hyprland config. Instead it prints the lines to add, which are:

```ini
# hyprland.conf
exec-once = $HOME/.local/share/github-graph/run-widget.sh
layerrule = match:namespace github-graph, blur on
layerrule = match:namespace github-graph, ignore_alpha 0.05
layerrule = match:namespace github-graph, no_anim on
```

`run-widget.sh` keeps the widget running for the whole session, so it comes back if a
shell-restart keybind kills every Quickshell process.

To update, `git pull` and run `./install.sh` again. Your settings are kept.

## Configuration

`~/.config/github-graph/config.toml`:

```toml
username = "your-github-username"
# token_file = "~/.config/github-graph/token"   # optional
```

Without a token the public contributions page is used, which covers public activity. If
you want private contributions counted (and have enabled "Private contributions" on your
profile), put a [personal access token](https://github.com/settings/tokens) in the token
file, or set `GITHUB_TOKEN`.

Everything else (colours, size, position, lock) is set from the right-click menu and saved
to `~/.config/github-graph/widget.json`.

## Wallpaper colours (Automatic)

*Automatic* tints the squares with your wallpaper's main colour and follows it whenever
the wallpaper changes. It uses the first of these that exists:

| Source | File |
|---|---|
| matugen, with the template below | `~/.cache/github-graph/theme.json` |
| [end-4's dots](https://github.com/end-4/dots-hyprland) ("ii") | `~/.local/state/quickshell/user/generated/material_colors.scss` |
| pywal / wallust | `~/.cache/wal/colors.json` |

**matugen:** add this to `~/.config/matugen/config.toml`:

```toml
[templates.github-graph]
input_path = "~/.local/share/github-graph/extras/matugen/github-graph.json"
output_path = "~/.cache/github-graph/theme.json"
```

Any other tool works too if it writes `~/.cache/github-graph/theme.json` with hex colours
for `primary` and, optionally, `surface_container`, `on_surface`, `on_surface_variant`,
`inverse_surface` and `inverse_on_surface`.

## Lock screen

A locked screen only shows the lock surface, so the widget can't appear there by itself.
If your lock screen is built with Quickshell, you can add the graph to it with one `Loader`.
The ready-made snippet is in
[`extras/lockscreen-loader.qml`](extras/lockscreen-loader.qml), with notes for end-4's dots.
It shows the whole year above your password field, in the same colours as the widget.

## Uninstall

```sh
~/.local/share/github-graph/uninstall.sh           # keeps your settings
~/.local/share/github-graph/uninstall.sh --purge   # removes them too
```

Then remove the github-graph lines from your Hyprland config.

## Troubleshooting

- **No widget:** check `~/.cache/github-graph/widget.log`, and that
  `pgrep -af github-graph/run-widget.sh` shows the launcher.
- **Empty graph:** run `python3 ~/.local/share/github-graph/github_graph.py` and read the error.
- **No blur:** add the `layerrule` lines above.
- **Widget blinks or hides behind the wallpaper:** your shell draws its wallpaper on the
  `bottom` layer, the same one as the widget. The widget puts itself back on top, but the
  real fix is to draw the wallpaper on the `background` layer (as hyprpaper and swww do).
  In end-4's dots that's `WlrLayershell.layer` in `modules/ii/background/Background.qml`.
- **Automatic looks grey or blue:** no wallpaper colour source was found, so it falls back to
  a default. See *Wallpaper colours*.

## Licence

MIT
