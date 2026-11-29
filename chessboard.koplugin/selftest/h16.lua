-- The self-test scenario h16 (see selftest/runner.lua).
local Helpers = require("selftest/helpers")
local Theme = require("ui/theme")

local RUY_LOPEZ = Helpers.RUY_LOPEZ
local grab = Helpers.grab
local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- H16: the strip under the board with the last moves that fit.
local function h16(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    -- How many pixels of the strip are darker than its ground: none when it is empty.
    local function inked()
        local ground = Theme.NOTATION.background:getColor8().a
        local count = 0
        for _, value in ipairs(grab(layout:rects().notation)) do
            count = count + (value < ground and 1 or 0)
        end
        return count
    end
    local function shown()
        return #session:view().notation.moves
    end
    step(function()
        plugin:toggle()
    end)
    step(function()
        t:check("at the start the strip is empty", inked() == 0, inked())
        tap_squares(t, plugin, unpack(RUY_LOPEZ, 1, 20))
    end)
    step(function()
        t:shot("line")
        t:check("after moves the strip shows them", inked() > 0 and shown() == 10, shown())
        tap_buttons(t, plugin, "backward", "backward")
    end)
    step(function()
        t:shot("back")
        local current = session:view().notation.current
        t:check("going back the strip keeps the line and marks the move on the board",
            shown() == 10 and current == 8, shown() .. " " .. current)
        tap_buttons(t, plugin, "more", "size")
        while layout:canResize(-1) do
            tap_buttons(t, plugin, "smaller")
        end
        tap_buttons(t, plugin, "back")
    end)
    step(function()
        t:shot("minimum")
        tap_buttons(t, plugin, "edit", "clear", "clear", "king")
        tap_squares(t, plugin, "e1")
        tap_buttons(t, plugin, "color")
        tap_squares(t, plugin, "e8")
        tap_buttons(t, plugin, "color")
    end)
    step(function()
        t:shot("editing-minimum")
        t:check("while editing the strip shows no moves, only the pieces to put",
            shown() == 0 and layout:button("color") ~= nil, shown())
        tap_buttons(t, plugin, "back")
        tap_squares(t, plugin, "e1", "d2", "e8", "d7")
    end)
    step(function()
        t:shot("edited")
        t:check("a game from an edited position has no numbers",
            session:view().notation.numbered == false and shown() == 2)
        plugin:toggle()
    end)
    return steps
end

return h16
