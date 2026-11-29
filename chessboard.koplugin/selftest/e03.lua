-- The self-test scenario e03 (see selftest/runner.lua).
local Helpers = require("selftest/helpers")
local UIManager = require("ui/uimanager")

local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares
local top_widget = Helpers.topWidget

-- E03: the QR code button shows the game as a lichess link, and closing it leaves the window.
local function e03(t, plugin)
    local steps, step = new_steps(plugin)
    step(function() plugin:toggle() end)
    step(function()
        tap_squares(t, plugin, "e2", "e4", "e7", "e5")
        tap_buttons(t, plugin, "more", "qr")
    end)
    step(function()
        local shown = top_widget()
        t:check("the QR code button shows the lichess link of the game",
            shown.text == "https://lichess.org/analysis/pgn/1._e4_e5_%2A#2", shown.text)
        t:shot("qr")
        UIManager:close(shown)
    end)
    step(function()
        t:check("closing the QR code leaves the window open", plugin.layout:isOpen())
        t:shot("closed_qr")
        plugin:toggle()
    end)
    return steps
end

return e03
