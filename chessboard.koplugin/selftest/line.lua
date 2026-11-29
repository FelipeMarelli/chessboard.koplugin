-- The self-test scenario line (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local READER_DRAG_ZONES = Helpers.READER_DRAG_ZONES
local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- The arrows: step back and forward along the line, and a new move after going back replaces
-- the rest of it.
local function line(t, plugin)
    local session = plugin.session
    local steps, step = new_steps(plugin)
    local function moves(line)
        return table.concat(line.moves, " ")
    end
    local function can_go()
        local buttons = session:view().buttons
        return buttons.backward, buttons.forward
    end
    step(function()
        t:watchRepaints()
        plugin:toggle()
        tap_squares(t, plugin, "e2", "e4", "e7", "e5")
        local backward, forward = can_go()
        t:check("at the end of the line only backward can be used", backward and not forward)
        t:shot("end")
        tap_buttons(t, plugin, "backward", "backward")
        t:shot("start")
        backward, forward = can_go()
        t:check("two steps back is the start, where only forward can be used",
            not backward and forward)
        tap_buttons(t, plugin, "backward")
        t:check("backward at the start does nothing", session.game:serialize().cursor == 0)
        tap_buttons(t, plugin, "forward")
        t:shot("forward")
        t:check("forward plays e4 again", session:view().last_move.san.text == "e4")
        tap_squares(t, plugin, "c7", "c5")
        t:shot("replaced")
        -- E01: the move left is kept, as the main line, and the new one starts a variation.
        local main, current = session.game:serialize(), session.game:line()
        t:check("a new move starts a variation, and the line it leaves stays",
            moves(current) == "e2e4 c7c5" and moves(main) == "e2e4 e7e5",
            moves(current) .. " / " .. moves(main))
        tap_squares(t, plugin, "g1", "f3")
        t.repaints = {}
        local reader_calls = t:countAllCalls(plugin.ui, READER_DRAG_ZONES)
        t:holdRect(plugin.layout:buttonRect("backward"))
        t:shot("held_backward")
        t:check("holding backward goes to the start", session.game:serialize().cursor == 0)
        t:repaintedOnce("and repaints the window once, without a flash",
            plugin.layout:rects().window, "ui")
        t:holdRect(plugin.layout:buttonRect("forward"))
        t:shot("held_forward")
        t:check("holding forward goes to the end", session:view().last_move.san.text == "f3")
        t:check("holding an arrow does not reach the reader", reader_calls() == 0, reader_calls())
        plugin:toggle()
    end)
    return steps
end

return line
