#!/usr/bin/env bash
# github-graph uninstaller.
#   ./uninstall.sh           remove the app and the refresh timer; keep your config
#   ./uninstall.sh --purge   also remove ~/.config/github-graph and ~/.cache/github-graph
# Remember to remove the github-graph lines from your Hyprland config.
set -euo pipefail

prefix="${XDG_DATA_HOME:-$HOME/.local/share}/github-graph"
config_dir="${XDG_CONFIG_HOME:-$HOME/.config}/github-graph"
unit_dir="${XDG_CONFIG_HOME:-$HOME/.config}/systemd/user"
purge=false
[ "${1:-}" = "--purge" ] && purge=true

if command -v systemctl >/dev/null; then
    systemctl --user disable --now github-graph.timer 2>/dev/null || true
    rm -f "$unit_dir/github-graph.service" "$unit_dir/github-graph.timer"
    systemctl --user daemon-reload || true
fi

stop_widget() {
    # Anchored so they match only the launcher and the widget, not commands that mention them.
    pkill -f '^(/[^ ]*/)?bash [^ ]*/github-graph/run-widget\.sh$' 2>/dev/null || true
    pkill -f '^(/[^ ]*/)?(qs|quickshell) -p [^ ]*/github-graph/quickshell$' 2>/dev/null || true
}
stop_widget

rm -rf "$prefix"
echo "Removed $prefix and the refresh timer."

if $purge; then
    rm -rf "$config_dir" "$HOME/.cache/github-graph"
    echo "Removed $config_dir and ~/.cache/github-graph."
else
    echo "Kept your settings in $config_dir (use --purge to remove them)."
fi
echo "Remove the github-graph lines from your Hyprland config to finish."
