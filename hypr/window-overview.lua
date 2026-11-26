-- Window overview (Super+Tab) for Caelestia on Hyprland's Lua config.
-- Loaded from ~/.config/caelestia/hypr-user.lua with: require("window-overview")

-- Start the overview with Hyprland
hl.on("hyprland.start", function()
    hl.exec_cmd("qs -c window-overview -n -d")
end)
hl.layer_rule({ match = { namespace = "window-overview" }, blur = true, animation = "fade" })

local function send(cmd)
    return function()
        hl.dispatch(hl.dsp.global("window-overview:" .. cmd))
    end
end
local function finish(cmd)
    return function()
        hl.dispatch(hl.dsp.global("window-overview:" .. cmd))
        hl.dispatch(hl.dsp.submap("reset"))
    end
end
local function open(cmd)
    return function()
        hl.dispatch(hl.dsp.global("window-overview:" .. cmd))
        hl.dispatch(hl.dsp.submap("window-overview"))
    end
end

-- Open: Super+Tab (next), Super+Shift+Tab (previous),
-- Super+Ctrl+Tab also lists empty workspaces
hl.bind("SUPER + TAB", open("toggle"))
hl.bind("SUPER + SHIFT + TAB", open("prev"))
hl.bind("SUPER + CTRL + TAB", open("all"))
hl.bind("SUPER + CTRL + SHIFT + TAB", open("allprev"))

-- While the overview is open, Hyprland routes keys to it through this submap
hl.define_submap("window-overview", function()
    for _, k in ipairs({ "SUPER + TAB", "TAB", "Right", "SUPER + Right" }) do
        hl.bind(k, send("toggle"), { repeating = true })
    end
    for _, k in ipairs({ "SUPER + SHIFT + TAB", "SHIFT + TAB", "Left", "SUPER + Left" }) do
        hl.bind(k, send("prev"), { repeating = true })
    end
    for _, k in ipairs({ "Down", "SUPER + Down" }) do
        hl.bind(k, send("down"), { repeating = true })
    end
    for _, k in ipairs({ "Up", "SUPER + Up" }) do
        hl.bind(k, send("up"), { repeating = true })
    end
    hl.bind("SUPER + CTRL + TAB", send("all"), { repeating = true })
    hl.bind("SUPER + CTRL + SHIFT + TAB", send("allprev"), { repeating = true })

    hl.bind("Return", finish("accept"))
    hl.bind("SUPER + Return", finish("accept"))
    hl.bind("Escape", finish("cancel"))
    hl.bind("SUPER + Escape", finish("cancel"))

    -- Super + 1..9: move the selected window to that workspace
    for i = 1, 9 do
        hl.bind("SUPER + " .. i, send("move" .. i))
        hl.bind("SUPER + CTRL + " .. i, send("move" .. i))
        hl.bind(tostring(i), send("move" .. i))
    end

    -- Super + Shift + Left/Right: move the selected workspace to the left/right monitor
    hl.bind("SUPER + SHIFT + Left", send("monleft"))
    hl.bind("SUPER + SHIFT + Right", send("monright"))
    hl.bind("SHIFT + Left", send("monleft"))
    hl.bind("SHIFT + Right", send("monright"))
end)

-- Releasing Super activates the selected window (Alt+Tab style).
-- Event args: (keycode, time, state); state 0 = released; 133/134 = Super_L/Super_R
hl.on("input.keyboard.key", function(code, _, state)
    if state ~= 0 or (code ~= 133 and code ~= 134) then return end
    if hl.get_current_submap() ~= "window-overview" then return end
    hl.dispatch(hl.dsp.global("window-overview:accept"))
    hl.dispatch(hl.dsp.submap("reset"))
end)
