#!/usr/bin/env bash
# Starts the github-graph desktop widget and keeps it running for the whole Hyprland session:
# if it is killed (e.g. by a shell-restart keybind that runs `killall qs`), it is started
# again a moment later. Exits when Hyprland does.
# Add to Hyprland's autostart:  exec-once = <install dir>/run-widget.sh
# Stop it:                      ./uninstall.sh, or kill this script and then the qs process

here="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
qs_bin="$(command -v qs || command -v quickshell)" || { echo "github-graph: quickshell not found" >&2; exit 1; }

# Only one copy of this loop at a time.
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/github-graph-widget.lock"
flock -n 9 || exit 0

sock="$XDG_RUNTIME_DIR/hypr/$HYPRLAND_INSTANCE_SIGNATURE/.socket.sock"
mkdir -p "$HOME/.cache/github-graph"

while [ -S "$sock" ]; do
    "$qs_bin" -p "$here/quickshell" > "$HOME/.cache/github-graph/widget.log" 2>&1 9>&-
    sleep 1
done
