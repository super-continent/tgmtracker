local plugin = {}

-- generic for TAP support later probably
local game
local plugin_folder

local function on_reset()
    game = nil
    local rom = emu.romname()

    if rom == "tgmj" then
        game = require("tgmtracker/tgmj")
        game.init(plugin_folder)
    end
end

local function on_frame()
    if game then
        game.update()
    end
end

function plugin.set_folder(folder)
    plugin_folder = folder
end

local reset_subscription, frame_subscription

function plugin.startplugin()
    reset_subscription = emu.add_machine_reset_notifier(on_reset)
    frame_subscription = emu.add_machine_frame_notifier(on_frame)
end

return plugin
