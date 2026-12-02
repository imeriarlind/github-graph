#!/usr/bin/env bash
# github-graph installer.
#   ./install.sh                     install (or update) for the current user
#   ./install.sh --user NAME         set the GitHub username without being asked
#   ./install.sh --prefix DIR        install somewhere other than ~/.local/share/github-graph
#
# Nothing here needs root. It copies the app, writes ~/.config/github-graph/config.toml (only
# if missing), installs a systemd user timer that refreshes the data every 3 hours, and prints
# the lines to add to your Hyprland config. It never edits your Hyprland config itself.
set -euo pipefail

src="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
prefix="${XDG_DATA_HOME:-$HOME/.local/share}/github-graph"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/github-graph"
unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
username=""

while [ $# -gt 0 ]; do
    case "$1" in
        --user) username="${2:?--user needs a value}"; shift 2 ;;
        --prefix) prefix="${2:?--prefix needs a value}"; shift 2 ;;
        -h|--help) sed -n '2,9p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
        *) echo "Unknown option: $1" >&2; exit 2 ;;
    esac
done

bold=$'\e[1m'; dim=$'\e[2m'; green=$'\e[32m'; yellow=$'\e[33m'; red=$'\e[31m'; reset=$'\e[0m'
stop_widget() {
    # Anchored so they match only the launcher and the widget, not commands that mention them.
    pkill -f '^(/[^ ]*/)?bash [^ ]*/github-graph/run-widget\.sh$' 2>/dev/null || true
    pkill -f '^(/[^ ]*/)?(qs|quickshell) -p [^ ]*/github-graph/quickshell$' 2>/dev/null || true
}
ok()   { echo "  ${green}✓${reset} $*"; }
warn() { echo "  ${yellow}!${reset} $*"; }
fail() { echo "  ${red}✗${reset} $*" >&2; exit 1; }

echo "${bold}github-graph${reset}"
echo
echo "Checking requirements"
if command -v qs >/dev/null || command -v quickshell >/dev/null; then ok "quickshell"
else fail "quickshell not found. Install it first: https://quickshell.org/docs/guide/install-setup/"; fi
command -v python3 >/dev/null || fail "python3 not found"
python3 -c 'import sys; sys.exit(sys.version_info < (3, 11))' \
    || fail "python 3.11 or newer is needed (found $(python3 -V 2>&1))"
ok "$(python3 -V)"
command -v hyprctl >/dev/null && ok "hyprland" || warn "hyprctl not found; the widget is made for Hyprland"
command -v hyprpicker >/dev/null && ok "hyprpicker (eyedropper in the colour menu)" \
    || warn "hyprpicker not found; optional, only for the colour menu's eyedropper"
command -v systemctl >/dev/null || warn "systemctl not found; you'll need another way to run github_graph.py every few hours"

echo
echo "Installing to ${prefix}"
mkdir -p "$prefix"
if [ "$(readlink -f "$prefix")" != "$src" ]; then
    rm -rf "$prefix/quickshell"
    cp -r "$src/quickshell" "$src/extras" "$prefix/"
    cp "$src/github_graph.py" "$src/run-widget.sh" "$src/uninstall.sh" "$src/config.example.toml" "$prefix/"
fi
chmod +x "$prefix/run-widget.sh" "$prefix/github_graph.py" "$prefix/uninstall.sh"
ok "files copied"

mkdir -p "$config_dir"
if [ -f "$config_dir/config.toml" ]; then
    ok "keeping existing $config_dir/config.toml"
else
    if [ -z "$username" ] && [ -t 0 ]; then
        read -r -p "  GitHub username: " username
    fi
    [ -n "$username" ] || fail "no username given (use --user NAME)"
    sed "s/^username = .*/username = \"${username//\"/}\"/" "$src/config.example.toml" > "$config_dir/config.toml"
    ok "wrote $config_dir/config.toml"
fi

if command -v systemctl >/dev/null; then
    mkdir -p "$unit_dir"
    sed "s|@INSTALL_DIR@|$prefix|g" "$src/systemd/github-graph.service" > "$unit_dir/github-graph.service"
    cp "$src/systemd/github-graph.timer" "$unit_dir/"
    systemctl --user daemon-reload
    systemctl --user enable --now github-graph.timer >/dev/null 2>&1 && ok "refresh timer enabled (every 3 hours)" \
        || warn "could not enable github-graph.timer"
fi

echo
echo "Fetching your contributions"
if python3 "$prefix/github_graph.py" | sed 's/^/  /'; then ok "data saved"
else warn "fetch failed; check the username in $config_dir/config.toml and run: python3 $prefix/github_graph.py"; fi

# Start it now if we're inside Hyprland and it isn't running yet.
if [ -n "${HYPRLAND_INSTANCE_SIGNATURE:-}" ]; then
    stop_widget
    sleep 0.5
    setsid -f "$prefix/run-widget.sh" >/dev/null 2>&1 < /dev/null
    ok "widget started"
fi

home_rel() { case "$1" in "$HOME"/*) echo "\$HOME/${1#"$HOME"/}" ;; *) echo "$1" ;; esac; }
run="$(home_rel "$prefix")/run-widget.sh"

echo
echo "${bold}Last step: add these to your Hyprland config${reset} so it starts on login and gets blur."
echo
echo "${dim}# hyprland.conf${reset}"
echo "exec-once = $run"
echo "layerrule = match:namespace github-graph, blur on"
echo "layerrule = match:namespace github-graph, ignore_alpha 0.05"
echo "layerrule = match:namespace github-graph, no_anim on"
echo
echo "${dim}# or, with a Lua config (hyprland.lua)${reset}"
echo "hl.on(\"hyprland.start\", function () hl.exec_cmd(\"$run\") end)"
echo "hl.layer_rule({ match = { namespace = \"github-graph\" }, blur = true, ignore_alpha = 0.05, no_anim = true })"
echo
echo "Right-click the widget for colours, refresh, reset and lock."
echo "Wallpaper colours and lock-screen setup: see the README."
