-- The self-test scenario reset (see selftest/runner.lua).
local Helpers = require("selftest/helpers")
local Rules = require("chess/rules")

local answer_dialog = Helpers.answerDialog
local new_steps = Helpers.newSteps
local square_view = Helpers.squareView
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares
local top_widget = Helpers.topWidget

-- The reset button: back to the start position, dropping the moves and the selection.
local function reset(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    step(function()
        t:watchRepaints()
        plugin:toggle()
    end)
    step(function()
        tap_squares(t, plugin, "e2", "e4", "e7", "e5", "g1")
        t:shot("played")
        tap_buttons(t, plugin, "more")
        tap_buttons(t, plugin, "reset")
    end)
    step(function()
        t:shot("reset_asks")
        t:check("reset asks first, saying how many moves go",
            top_widget().text == "Start over? The game's 2 moves are deleted.", top_widget().text)
        answer_dialog(t, "Cancel")
    end)
    step(function()
        t:check("cancelled, the moves and the selection stay and the window is not repainted",
            session.game:size() == 2 and square_view(plugin, "g1").marks.selected
            and t:repaintsOf(layout:rects().window) == 0 and top_widget() == plugin.ui,
            session.game:size())
        tap_buttons(t, plugin, "reset")
    end)
    step(function()
        answer_dialog(t, "Delete")
    end)
    step(function()
        t:shot("reset")
        local saved = session.game:serialize()
        t:check("reset goes back to the start position, with no moves",
            saved.start == Rules.START_FEN and #saved.moves == 0, #saved.moves)
        t:check("and drops the selection",
            next(square_view(plugin, "g1").marks) == nil)
        local window = layout:rects().window
        t:check("reset repaints the window once, without a flash",
            t:repaintsOf(window) == 1 and t:repaintsOf(window, "ui") == 1, t:repaintsOf(window))
        tap_buttons(t, plugin, "reset")
        t:check("at the start position reset asks nothing and repaints nothing",
            #t.repaints == 0 and top_widget() == plugin.ui, #t.repaints)
        plugin:toggle()
    end)
    return steps
end

return reset
