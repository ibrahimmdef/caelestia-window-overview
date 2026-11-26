#!/usr/bin/env bash
# Removes the window overview.
set -euo pipefail
CL=~/.config/caelestia
qs -c window-overview kill >/dev/null 2>&1 || true
rm -rf ~/.config/quickshell/window-overview "$CL/window-overview.lua"
[ -f "$CL/hypr-user.lua" ] && sed -i '/^-- Window overview (Super+Tab)$/d; /^require("window-overview")$/d' "$CL/hypr-user.lua"
hyprctl reload >/dev/null 2>&1 || true
echo "Removed."
