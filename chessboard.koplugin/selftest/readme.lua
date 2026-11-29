-- The self-test scenario readme (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local RUY_LOPEZ = Helpers.RUY_LOPEZ
local new_steps = Helpers.newSteps
local play_moves = Helpers.playMoves
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- Screenshots for the README: a board nearly as big as it gets, in the middle of the screen, with
-- the Marshall Attack (Capablanca-Marshall, New York 1918); a selected pawn; the editor; and the
-- smallest board in a corner, to read beside it; split, the tree of moves with 8...d6, the Chigorin,
-- as a variation, back on its fork with the chips. Run it on a book in the public domain.
local README_SHRINK_STEPS = 2
local VARIATION = "d7d6 h2h3 c6a5"

local function readme(t, plugin)
    local layout = plugin.layout
    local steps, step = new_steps(plugin)
    -- Moves the window to x, y (kept inside the screen) and repaints it.
    local function move_window(x, y)
        local before = layout:rects()
        layout:moveTo(x, y)
        plugin.window:refresh(layout:dirtyRect(before))
    end
    -- Taps a size button until it is disabled.
    local function resize_fully(button, steps_back)
        while layout:canResize(steps_back) do
            tap_buttons(t, plugin, button)
        end
    end
    step(function()
        plugin:toggle()
        tap_buttons(t, plugin, "more", "size")
        resize_fully("bigger", 1)
        for _ = 1, README_SHRINK_STEPS do
            tap_buttons(t, plugin, "smaller")
        end
        tap_buttons(t, plugin, "back")
        local w, h = layout:windowSize()
        move_window(math.floor((layout.screen_w - w) / 2), math.floor((layout.screen_h - h) / 2))
    end)
    step(function()
        tap_squares(t, plugin, unpack(RUY_LOPEZ))
    end)
    step(function()
        t:shot("game")
        tap_squares(t, plugin, "e4")
    end)
    step(function()
        t:shot("play")
        tap_squares(t, plugin, "e4")
        tap_buttons(t, plugin, "edit")
    end)
    step(function()
        t:shot("editor")
        tap_buttons(t, plugin, "back", "more", "size")
        resize_fully("smaller", -1)
        tap_buttons(t, plugin, "back")
        move_window(layout.screen_w, layout.screen_h)
    end)
    step(function()
        t:shot("reading")
        tap_buttons(t, plugin, "more", "split", "backward")
        play_moves(t, plugin, VARIATION)
        tap_buttons(t, plugin, "fork")
    end)
    step(function()
        t:shot("split")
        tap_buttons(t, plugin, "dark", "close_drawer")
    end)
    step(function()
        t:shot("dark")
        tap_buttons(t, plugin, "dark", "float")
        plugin:toggle()
    end)
    return steps
end

return readme
