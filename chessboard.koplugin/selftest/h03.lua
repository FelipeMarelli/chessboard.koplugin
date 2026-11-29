-- The self-test scenario h03 (see selftest/runner.lua).
local Device = require("device")
local Event = require("ui/event")
local Helpers = require("selftest/helpers")

local Screen = Device.screen
local between_buttons = Helpers.betweenButtons
local differences = Helpers.differences
local grab = Helpers.grab
local new_steps = Helpers.newSteps
local reading_position = Helpers.readingPosition
local same_rect = Helpers.sameRect

-- H03: open, flip, tap inside and outside, close.
local function h03(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    step(function()
        t:shot("page")
        t.page_pixels = grab(layout:rects().window)
        t:watchRepaints()
        plugin:toggle()
    end)
    step(function()
        t:shot("open")
        t:check("opens", layout:isOpen())
        local window = layout:rects().window
        t:check("open repaints only the window", #t.repaints == 1
            and same_rect(t.repaints[1], window))
        t:check("open flashes, to clear the ghost of the text under it",
            t.repaints[1] and t.repaints[1].refresh == "flashui",
            t.repaints[1] and t.repaints[1].refresh)
        t.repaints = {}
        t:tapRect(layout:buttonRect("flip"))
    end)
    step(function()
        t:shot("flipped")
        t:check("flip turns the board", session:flipped())
        t:check("flip repaints only the window", #t.repaints == 1
            and same_rect(t.repaints[1], layout:rects().window))
        t:check("flip does not flash", t.repaints[1] and t.repaints[1].refresh == "ui",
            t.repaints[1] and t.repaints[1].refresh)
        t:tapRect(layout:buttonRect("flip"))
    end)
    step(function()
        t:check("flip again turns it back", not session:flipped())
        t.page_before = plugin.ui:getCurrentPage()
        t.position_before = reading_position(plugin.ui)
        t:tapRect(layout:squareRect(29, false))
        local between = between_buttons(layout)
        t:tap(between.x, between.y)
    end)
    step(function()
        local now = reading_position(plugin.ui)
        t:check("taps inside do not move the reading", now == t.position_before, now)
        t.link_calls = t:countCalls(plugin.ui, "tap_link")
        -- Right of the page, below the top band that opens the reader menu.
        t:tap(Screen:getWidth() * 0.9, Screen:getHeight() * 0.25)
    end)
    step(function()
        t:shot("outside")
        local now = reading_position(plugin.ui)
        t:check("a tap outside moves the reading forward", now ~= t.position_before,
            t.position_before .. " -> " .. now)
        t:check("a tap outside reaches the reader's links", t.link_calls() == 1, t.link_calls())
        plugin.ui:handleEvent(Event:new("GotoPage", t.page_before))
    end)
    step(function()
        t:tap(Screen:getWidth() / 2, 5) -- top band of the reader
    end)
    step(function()
        t:shot("menu")
        t:check("a tap on the top band opens the reader menu", plugin.ui.menu.menu_container ~= nil)
        -- The top band opens the bottom settings panel along with the menu; close both.
        plugin.ui.menu:onCloseReaderMenu()
        if plugin.ui.config then
            plugin.ui.config:onCloseConfigMenu()
        end
    end)
    step(function()
        t.full_layout = plugin.layout
        local small = t:minimumLayout()
        t:use(plugin, small)
        t:shot("minimum")
        t:check("the board can be drawn with squares of the minimum size",
            small:squareSize() == small.px.min_square, small:squareSize())
        t:use(plugin, t.full_layout)
        t:tapRect(layout:buttonRect("more"))
    end)
    step(function()
        t.repaints = {}
        t:tapRect(layout:buttonRect("close"))
    end)
    step(function()
        t:shot("closed")
        local window = layout:rects().window
        t:check("close closes", not layout:isOpen())
        t:check("close repaints only the window", #t.repaints == 1
            and same_rect(t.repaints[1], window))
        t:check("close does not flash", t.repaints[1] and t.repaints[1].refresh == "ui",
            t.repaints[1] and t.repaints[1].refresh)
        local diff = differences(t.page_pixels, grab(window))
        t:check("the page is clean after closing", diff == 0, diff .. " pixels differ")
    end)
    return steps
end

return h03
