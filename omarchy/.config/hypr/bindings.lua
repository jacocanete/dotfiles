-- Keep only your personal keybinding overrides here. Add new bindings with
-- o.bind or replace defaults with o.rebind.

-- See current bindings and descriptions:
--   omarchy menu keybindings --print

-- To disable every Omarchy default binding, set this in
-- ~/.config/hypr/hyprland.lua before require("default.hypr.omarchy"), then add
-- only the bindings you want below:
--   omarchy_default_bindings = false

-- To disable only the preinstalled app/webapp bindings, set this in the same
-- place in ~/.config/hypr/hyprland.lua:
--   omarchy_preinstalled_bindings = false

-- Add a new binding. xdg-terminal-exec opens the default terminal.
-- o.bind("SUPER + SHIFT + R", "SSH", "xdg-terminal-exec -e ssh your-server")

-- Change an existing binding. o.rebind takes the same arguments as o.bind.
-- This example replaces the default file manager with Flea.
-- o.rebind("SUPER + SHIFT + F", "File manager", { launch = "flea" })

-- Disable a default binding without replacing it.
-- hl.unbind("SUPER + SHIFT + B")

-- Logitech MX Keys examples:
-- o.bind("SUPER + H", nil, "voxtype record toggle")
-- o.bind("SUPER + PERIOD", nil, { panel = "omarchy.emojis" })

-- home-dev: the development VM (see `home-dev --help`)
o.bind("SUPER + D", "Server projects", "~/.local/bin/home-dev pick")
o.bind("SUPER + SHIFT + D", "Another tab in this server project", "~/.local/bin/home-dev another")

-- TickTick: see today's tasks, or jump straight to adding one
o.bind("SUPER + ALT + T", "TickTick tasks", { panel = "siam.ticktick" })
o.bind("SUPER + N", "New TickTick task", "omarchy-shell siam.ticktick.capture toggle")

-- Hold F9 to dictate instead of Right Alt, which zellij needs (Alt + H/J/K/L...)
hl.unbind("ALT + Alt_R")
if o.dictation_installed() then
  o.bind_hold("F9", "Start dictation (push-to-talk)", "omarchy-dictation start", "Stop dictation (push-to-talk)", "omarchy-dictation stop", { ignore_mods = true })
end

-- Kids mode turns every shortcut off by switching to this set, which only holds
-- a way out in case its own (hold Ctrl + Shift + Q) ever fails.
hl.define_submap("kids", function()
  hl.bind("SUPER + CTRL + ALT + SHIFT + Q", hl.dsp.exec_cmd("~/.local/bin/kids-mode stop; hyprctl dispatch 'hl.dsp.submap(\"reset\")'"))
end)

-- A build guide over the game: show or hide it, or switch to another one.
-- Only the gaming PC has the script.
local game_guide = io.open(os.getenv("HOME") .. "/.local/bin/game-guide")
if game_guide then
  game_guide:close()
  o.bind("SUPER + F1", "Show or hide the game guide", "~/.local/bin/game-guide")
  o.bind("SUPER + SHIFT + F1", "Switch game guide", "~/.local/bin/game-guide pick")
end
