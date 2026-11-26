#!/usr/bin/env bash
# Installs the window overview for Caelestia (Hyprland Lua config).
set -euo pipefail
cd "$(dirname "$0")"
QS=~/.config/quickshell/window-overview
CL=~/.config/caelestia

command -v qs >/dev/null || { echo "quickshell (qs) not found"; exit 1; }
mkdir -p "$QS" "$CL"
cp quickshell/window-overview/shell.qml "$QS/shell.qml"
cp hypr/window-overview.lua "$CL/window-overview.lua"

touch "$CL/hypr-user.lua"
if ! grep -q 'require("window-overview")' "$CL/hypr-user.lua"; then
    printf '\n-- Window overview (Super+Tab)\nrequire("window-overview")\n' >> "$CL/hypr-user.lua"
fi

hyprctl reload >/dev/null 2>&1 || true
pgrep -f 'qs -c window-overview' >/dev/null || qs -c window-overview -n -d
echo "Installed. Press Super+Tab."
