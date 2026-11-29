-- E01: variations. A move off the line keeps it; at a fork reached going back the moves stay and
-- no chips show, until the fork button shows them; then its continuations show as chips, the one
-- of the current line in bold, and a tap on one enters it; the fork button goes back to the last
-- fork, and cut deletes the variation the position shown is in. The chips floating, five and more
-- than fit; split, at each place of the divider and with the drawer open, a tap on one, a step
-- back onto the fork, and with the book second.
local Helpers = require("selftest/helpers")

local answer_dialog = Helpers.answerDialog
local divider_places = Helpers.dividerPlaces
local divider_to = Helpers.dividerTo
local load_position = Helpers.loadPosition
local new_steps = Helpers.newSteps
local play_moves = Helpers.playMoves
local shots_at_places = Helpers.shotsAtPlaces
local shown_chips = Helpers.shownChips
local tap_buttons = Helpers.tapButtons
local tap_chip = Helpers.tapChip
local tap_squares = Helpers.tapSquares
local top_widget = Helpers.topWidget

-- Plays moves, going back after each one to where it was played: so each one is another
-- continuation of the position shown.
local function branch(t, plugin, ...)
    for _, move in ipairs({ ... }) do
        play_moves(t, plugin, move)
        tap_buttons(t, plugin, "backward")
    end
end

local function e01(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    local function last()
        return session:view().last_move.san.text
    end
    local function fork_is(name, count, current)
        local chips = session:chips()
        t:check(name, chips and #chips.moves == count and chips.current == current
            and #layout:chips() == count, shown_chips(layout))
    end
    -- Stepped back onto a fork: the moves show, and no chips, until the fork button shows them,
    -- with one repaint and without moving.
    local function stepped_back(where)
        t:check(where .. ", a fork reached going back shows the moves and no chips",
            layout:rects().notation ~= nil and layout:rects().chips == nil
            and #layout:chips() == 0, shown_chips(layout))
        tap_buttons(t, plugin, "fork")
        t:check(where .. ", then the fork button shows the chips, where it is",
            #layout:chips() > 0 and last() == "e5", last())
        t:repaintedOnce(where .. ", with one repaint", layout:rects().window, "ui")
    end
    step(function()
        t:watchRepaints()
        plugin:toggle()
        load_position(plugin)
        tap_squares(t, plugin, "e2", "e4", "e7", "e5")
        branch(t, plugin, "g1f3", "f1c4", "d2d4")
    end)
    step(function()
        t:shot("back_on_fork")
        stepped_back("floating")
    end)
    step(function()
        t:shot("fork")
        fork_is("the continuations of a fork show as chips, the last one played current", 3, 3)
        t:check("the chips take the place of the moves", layout:rects().notation == nil)
        tap_chip(t, plugin, 1)
    end)
    step(function()
        t:shot("entered")
        t:check("a tap on a chip enters its continuation", last() == "f3", last())
        t:repaintedOnce("and repaints the window once", layout:rects().window, "ui")
        tap_squares(t, plugin, "b8", "c6")
        tap_buttons(t, plugin, "fork")
    end)
    step(function()
        t:shot("back_to_fork")
        t:check("the fork button goes back to the last fork", last() == "e5", last())
        fork_is("where the continuation entered is the current one", 3, 1)
        tap_chip(t, plugin, 2)
        tap_buttons(t, plugin, "more", "cut")
    end)
    step(function()
        t:shot("cut_asks")
        t:check("cut asks first, naming the variation and its moves",
            top_widget().text == "Delete the variation 2. Bc4 (1 move)?", top_widget().text)
        answer_dialog(t, "Cancel")
    end)
    step(function()
        t:check("cancelled, nothing is deleted and the window is not repainted", last() == "c4"
            and t:repaintsOf(layout:rects().window) == 0 and top_widget() == plugin.ui, last())
        tap_buttons(t, plugin, "cut")
    end)
    step(function()
        answer_dialog(t, "Delete")
    end)
    step(function()
        t:shot("cut")
        t:check("cut deletes the variation and goes back to its fork", last() == "e5", last())
        t:check("with one repaint of the window", t:repaintsOf(layout:rects().window) == 1,
            t:repaintsOf(layout:rects().window))
        fork_is("the fork keeps the other continuations", 2, 1)
        tap_buttons(t, plugin, "back")
        branch(t, plugin, "b1c3", "f2f4", "d1h5")
        tap_buttons(t, plugin, "fork")
    end)
    step(function()
        t:shot("five")
        fork_is("five continuations, as many chips", 5, 5)
        tap_buttons(t, plugin, "more", "split")
    end)
    shots_at_places(t, plugin, step, "split")
    step(function()
        divider_to(t, layout, divider_places(layout)[1][2])
        tap_chip(t, plugin, 4)
    end)
    step(function()
        t:shot("split_entered")
        t:check("split, a tap on a chip enters its continuation", last() == "f4", last())
        tap_buttons(t, plugin, "backward")
    end)
    step(function()
        t:shot("split_back_on_fork")
        stepped_back("split")
        branch(t, plugin, "a2a3", "h2h3", "b2b3", "g2g3")
        tap_buttons(t, plugin, "fork")
    end)
    step(function()
        t:shot("split_nine")
        t:check("split, the chips that fit show, the current one among them",
            layout:chips()[1] and shown_chips(layout):find("9") ~= nil, shown_chips(layout))
        tap_buttons(t, plugin, "swap")
    end)
    step(function()
        t:shot("split_second")
        tap_buttons(t, plugin, "swap", "float")
    end)
    step(function()
        t:shot("many")
        t:check("floating, the chips that fit show, the current one among them",
            shown_chips(layout):find("9") ~= nil, shown_chips(layout))
        plugin:toggle()
    end)
    return steps
end

return e01
