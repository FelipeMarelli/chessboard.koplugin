-- The self-test scenario h05 (see selftest/runner.lua).
local Device = require("device")
local Helpers = require("selftest/helpers")
local UIManager = require("ui/uimanager")

local Screen = Device.screen
local new_steps = Helpers.newSteps
local place_text = Helpers.placeText
local tap_buttons = Helpers.tapButtons

-- H05: the size row, shrinking and growing to the limits, and back to the main row.
local function h05(t, plugin)
    local layout = plugin.layout
    local steps, step = new_steps(plugin)
    -- Taps a button of the row shown, forgetting the repaints so far and remembering the window.
    local function tap(id)
        t.before = layout:rects()
        tap_buttons(t, plugin, id)
    end
    local function corner_kept(name)
        local now = layout:rects().window
        t:check(name .. " keeps the top left corner", now.x == t.before.window.x
            and now.y == t.before.window.y, place_text(now))
    end
    -- Taps a resize button and checks that the board changed by one step and the window was
    -- repainted once, where it was and where it is.
    local function resized(id, steps_taken, refresh)
        local square = layout:squareSize()
        tap(id)
        local now = layout:squareSize()
        t:check(id .. " changes the squares by one step",
            now == square + steps_taken * layout.px.size_step, square .. " -> " .. now)
        t:repaintedOnce(id .. " repaints the window once, " .. refresh, layout:dirtyRect(t.before),
            refresh)
    end
    -- Taps a resize button until it is disabled, and checks that a tap then does nothing.
    local function to_limit(id)
        while layout:button(id).enabled do
            tap(id)
        end
        local square = layout:squareSize()
        tap(id)
        t:check("at its limit " .. id .. " does nothing", layout:squareSize() == square
            and #t.repaints == 0, #t.repaints)
    end
    local function row_shown(name, row)
        t:check(name .. " shows the " .. row .. " row", layout:shownRow() == row,
            layout:shownRow())
        t:repaintedOnce(name .. " repaints only the row", layout:rects().buttons, "ui")
    end
    step(function()
        t:watchRepaints()
        plugin:toggle()
    end)
    step(function()
        t:shot("open")
        tap("more")
        row_shown("more", "more")
        tap("size")
        row_shown("size", "size")
        UIManager:forceRePaint()
        t:shot("size_row")
    end)
    step(function()
        resized("smaller", -1, "ui")
        corner_kept("smaller")
        resized("bigger", 1, "flashui")
        corner_kept("bigger")
        to_limit("smaller")
        t:check("the smallest board has squares of the minimum size",
            layout:squareSize() == layout.px.min_square, layout:squareSize())
        UIManager:forceRePaint()
        t:shot("minimum")
    end)
    step(function()
        to_limit("bigger")
        local screen = { x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() }
        local window = layout:rects().window
        t:check("the biggest board fits the screen", window.x >= screen.x
            and window.y >= screen.y and window.x + window.w <= screen.w
            and window.y + window.h <= screen.h, place_text(window))
        UIManager:forceRePaint()
        t:shot("maximum")
    end)
    step(function()
        tap("back")
        row_shown("back", "main")
        UIManager:forceRePaint()
        t:shot("back")
        layout:showRow("size")
        plugin:toggle()
        plugin:toggle()
        t:check("closing and opening shows the main row", layout:shownRow() == "main",
            layout:shownRow())
        plugin:toggle()
    end)
    return steps
end

return h05
