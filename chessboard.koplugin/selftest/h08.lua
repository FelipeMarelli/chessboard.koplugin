-- The self-test scenario h08 (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local center = Helpers.center
local load_position = Helpers.loadPosition
local new_steps = Helpers.newSteps
local offset = Helpers.offset
local same_rect = Helpers.sameRect
local square_view = Helpers.squareView
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- H08: choosing the piece of a promotion, and cancelling it.
local function h08(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    local PROMOTION = "8/P7/8/8/8/8/8/k6K w - - 0 1"
    local function piece_on(name)
        return square_view(plugin, name).piece
    end
    local function promote()
        load_position(plugin, PROMOTION)
        tap_squares(t, plugin, "a7", "a8")
    end
    step(function()
        plugin:toggle()
        promote()
    end)
    step(function()
        t:shot("selector")
        t:check("a pawn on the last rank shows the pieces to choose", session:isPromoting())
        tap_squares(t, plugin, "a6")
    end)
    step(function()
        t:shot("rook")
        t:check("tapping the rook promotes to a rook", piece_on("a8") == "R", piece_on("a8"))
        t:check("and the strip writes it", session:view().last_move.san.promotion == "R")
        promote()
        tap_buttons(t, plugin, "flip")
        t:check("a button while choosing only cancels", not session:isPromoting()
            and not session:flipped() and piece_on("a7") == "P")
        promote()
        local before = layout:rects().window
        local from = center(layout:buttonRect("move"))
        t:drag(from, offset(from, -40, -120), "pan_release")
        t:check("the window does not move while choosing", same_rect(before,
            layout:rects().window) and session:isPromoting())
        tap_squares(t, plugin, "h1")
    end)
    step(function()
        t:shot("cancelled")
        t:check("a tap on another square cancels: the pawn stays",
            not session:isPromoting() and piece_on("a7") == "P" and piece_on("a8") == nil)
        plugin:toggle()
    end)
    return steps
end

return h08
