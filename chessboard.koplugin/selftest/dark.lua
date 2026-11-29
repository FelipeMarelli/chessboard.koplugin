-- The self-test scenario dark (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local RUY_LOPEZ = Helpers.RUY_LOPEZ
local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- The window drawn dark: playing, a selected piece, the editor and the split screen; and light
-- again.
local function dark(t, plugin)
    local session = plugin.session
    local steps, step = new_steps(plugin)
    step(function() plugin:toggle() end)
    step(function()
        tap_squares(t, plugin, unpack(RUY_LOPEZ, 1, 12))
        tap_buttons(t, plugin, "more", "dark", "back")
    end)
    step(function()
        t:check("the dark button draws the window dark", session:isDark())
        tap_squares(t, plugin, "f3")
    end)
    step(function()
        t:shot("dark")
        tap_squares(t, plugin, "f3")
        tap_buttons(t, plugin, "edit", "color", "queen")
    end)
    step(function()
        t:shot("editor")
        tap_buttons(t, plugin, "back", "more", "split")
    end)
    step(function()
        t:shot("split")
        t:check("split, the window is still dark", session:isDark())
        tap_buttons(t, plugin, "dark")
    end)
    step(function()
        t:check("the dark button draws it light again", not session:isDark())
        t:shot("light")
        tap_buttons(t, plugin, "float")
        plugin:toggle()
    end)
    return steps
end

return dark
