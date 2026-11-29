-- The self-test scenario idle (see selftest/runner.lua).
local Device = require("device")
local Event = require("ui/event")
local Helpers = require("selftest/helpers")

local Screen = Device.screen
local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons

-- H18: split, the book stays open while the reader is idle. Laid out partly, as KOReader does by
-- default and does itself for a turned screen, the book would be laid out whole in the background
-- and opened again some seconds later, the board gone; the scenario would then start over, in the
-- reader opened again.
local IDLE_STEPS = 30
local split_reader -- the reader the scenario idle split; any other one is the book opened again
local idle_rotation -- the rotation of the screen before the scenario idle turned it

local function idle(t, plugin)
    local ui = plugin.ui
    local steps, step = new_steps(plugin)
    if split_reader then
        step(function()
            t:check("split and idle, the book is not opened again", false)
            ui:handleEvent(Event:new("SetRotationMode", idle_rotation))
        end)
        return steps
    end
    split_reader = ui
    step(function()
        plugin:toggle()
        tap_buttons(t, plugin, "more", "split")
    end)
    step(function()
        idle_rotation = Screen:getRotationMode()
        ui:handleEvent(Event:new("SetRotationMode", (idle_rotation + 1) % 4))
    end)
    for _ = 1, IDLE_STEPS do
        step(function() end)
    end
    step(function()
        t:check("split and idle, the book is not opened again", plugin.layout:isSplit())
        ui:handleEvent(Event:new("SetRotationMode", idle_rotation))
    end)
    step(function()
        tap_buttons(t, plugin, "float")
        plugin:toggle()
    end)
    return steps
end

return idle
