# Caelestia Window Overview

A Win+Tab / Alt+Tab style window overview for [Caelestia](https://github.com/caelestia-dots/shell) on Hyprland.
It shows every window on every workspace with live previews, in your current Caelestia colours.

## Features

- **Super+Tab** opens the overview; keep holding Super and press Tab to cycle, release Super to switch
- Live previews of every window, including special workspaces (scratchpads)
- Shows on all monitors at once
- **Super+Ctrl+Tab** also lists empty workspaces
- **Super+1…9** or drag a card onto the workspace strip to move a window to another workspace
- Drag a workspace number onto a monitor chip, or press **Super+Shift+←/→**, to move a whole workspace to another monitor
- The workspace strip shows which monitor each workspace is on
- Arrow keys, Enter and Escape work too; click a card to switch
- Follows Caelestia's colour scheme live (`~/.local/state/caelestia/scheme.json`)

## Requirements

- Hyprland with the **Lua** config (0.55+) — the bindings use `hl.bind`, `hl.define_submap` and `hl.on`
- [Quickshell](https://quickshell.org) (`qs`) — already installed with Caelestia
- Caelestia shell (optional: without it the overview uses default colours)

## Install

```bash
git clone https://github.com/ibrahimmdef/caelestia-window-overview
cd caelestia-window-overview
./install.sh
```

This copies:

| File | To |
|---|---|
| `quickshell/window-overview/shell.qml` | `~/.config/quickshell/window-overview/` |
| `hypr/window-overview.lua` | `~/.config/caelestia/window-overview.lua` |

and adds `require("window-overview")` to `~/.config/caelestia/hypr-user.lua`, which Caelestia loads and does not overwrite on updates.

Remove it with `./uninstall.sh`.

## Keys

| Key | Action |
|---|---|
| Super+Tab / Super+Shift+Tab | Open, next / previous window |
| Release Super, Enter | Switch to the selected window |
| Arrow keys | Move the selection |
| Super+Ctrl+Tab | Include empty workspaces |
| Super+1…9 | Move the selected window to workspace 1…9 |
| Super+Shift+←/→ | Move the selected workspace to the left/right monitor |
| Escape | Close |

Open it from a script with:

```bash
qs -c window-overview ipc call window-overview toggle
```

## How it works

Hyprland catches the keys: Super+Tab sends a global shortcut to the Quickshell overlay and enters a
`window-overview` submap, so Tab, arrows and digits go to the overview while it is open. A key event
handler activates the selected window when Super is released. The overlay itself is a Quickshell
layer surface per monitor with `ScreencopyView` previews.

## Extras

[`fish/`](fish/) has a fish terminal setup that goes with it: roasts for mistyped commands, a greeting,
and a project picker that opens Claude Code / VS Code. See [fish/README.md](fish/README.md).

## License

GPL-3.0, like Caelestia.
