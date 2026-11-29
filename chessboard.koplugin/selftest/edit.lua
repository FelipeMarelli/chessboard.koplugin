-- The self-test scenario edit (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local new_steps = Helpers.newSteps
local square_view = Helpers.squareView
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- Editing the start position: unchanged it keeps the line, then the flow the story describes, then
-- an invalid position.
local function edit(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    local function start()
        return session.game:serialize().start
    end
    local function moves()
        return #session.game:serialize().moves
    end
    step(function()
        plugin:toggle()
        tap_squares(t, plugin, "e2", "e4")
        tap_buttons(t, plugin, "edit")
        t:shot("edit-row")
        t:check("the pencil shows the edit row", layout:shownRow() == "edit", layout:shownRow())
        t:check("with the position shown", square_view(plugin, "e4").piece == "P")
        tap_buttons(t, plugin, "back")
        t:check("back without changes keeps the line", moves() == 1, moves())
    end)
    step(function()
        tap_buttons(t, plugin, "edit", "clear")
        t:shot("trash-start")
        t:check("the trash puts the start position", square_view(plugin, "e2").piece == "P")
        tap_buttons(t, plugin, "erase")
        tap_squares(t, plugin, "d2")
        t:shot("erased")
        t:check("the eraser empties a square", square_view(plugin, "d2").piece == nil)
        tap_buttons(t, plugin, "clear", "clear", "king")
        tap_squares(t, plugin, "e1")
        tap_buttons(t, plugin, "pawn")
        tap_squares(t, plugin, "e2")
        tap_buttons(t, plugin, "color", "king")
        tap_squares(t, plugin, "e8")
        t:shot("black-king")
        t:check("with Black chosen the palette shows White's pieces, and puts a black one",
            square_view(plugin, "e8").piece == "k" and session:view().tool_pieces.king == "K")
        tap_buttons(t, plugin, "color")
        t:shot("placed")
        tap_buttons(t, plugin, "back")
        t:shot("saved")
        t:check("back shows the main row", layout:shownRow() == "main", layout:shownRow())
        t:check("and the game starts from the edited position, White to move",
            start() == "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", start())
    end)
    step(function()
        tap_buttons(t, plugin, "edit", "clear", "clear", "back")
        t:check("an invalid position keeps the game it came from",
            start() == "4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", start())
        plugin:toggle()
    end)
    return steps
end

return edit
