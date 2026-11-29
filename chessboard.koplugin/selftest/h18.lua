-- The self-test scenario h18 (see selftest/runner.lua).
local Device = require("device")
local Event = require("ui/event")
local Helpers = require("selftest/helpers")

local Screen = Device.screen
local RUY_LOPEZ = Helpers.RUY_LOPEZ
local center = Helpers.center
local drag_divider = Helpers.dragDivider
local new_steps = Helpers.newSteps
local reading_position = Helpers.readingPosition
local square_view = Helpers.squareView
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares
local turn_page = Helpers.turnPage
local view_fits = Helpers.viewFits

-- The zoom of a paged document (PDF, DjVu), and whether it is the given one; any for a reflowed
-- one (EPUB).
local function zoom_is(ui, mode)
    local zoom = ui.paging and ui.zooming.zoom_mode
    return not zoom or zoom == mode, tostring(zoom)
end

-- Shows the status bar with the page progress, or the mode it had back (mode), without saving the
-- setting, and lays the book out again for it.
local function show_footer(ui, mode)
    local footer = ui.view.footer
    footer:applyFooterMode(mode or footer.mode_list.page_progress)
    footer:refreshFooter(true, true)
end

local function h18(t, plugin)
    local ui, layout = plugin.ui, plugin.layout
    local steps, step = new_steps(plugin)
    local footer_mode = ui.view.footer.mode
    local zoom = ui.paging and ui.zooming.zoom_mode
    step(function()
        show_footer(ui)
    end)
    step(function()
        plugin:toggle()
        tap_buttons(t, plugin, "more", "split")
    end)
    step(function()
        t:shot("split")
        t:check("the split button splits the screen", layout:isSplit())
        t:check("the book is fitted to its part", view_fits(ui, layout:readerRect()))
        local footer = ui.view.footer
        t:check("the status bar is as wide as the book's part",
            footer.dimen.w == layout:readerRect().w, footer.dimen.w)
        t:check("a paged book shows its whole page", zoom_is(ui, "page"))
        tap_squares(t, plugin, unpack(RUY_LOPEZ))
    end)
    step(function()
        t:shot("line")
        t:check("the board plays", square_view(plugin, "d5").piece == "p")
        turn_page(t, plugin)
    end)
    step(function()
        t:shot("turned")
        t:check("a tap on the book turns its page", reading_position(ui) ~= t.place)
        t.text = layout:textLength()
        t.divider_from = center(layout:rects().divider)
        t:touch(t.divider_from)
    end)
    step(function()
        t:shot("divider_held")
        t:check("the divider is held while the finger is on it", layout:isDividing())
        drag_divider(t, layout, layout:splitAxis() == "y" and -100 or 100)
    end)
    step(function()
        t:shot("divider")
        t:check("dragging the divider gives the book another room", layout:textLength() ~= t.text,
            t.text .. " to " .. layout:textLength())
        t:check("and the book is fitted to it", view_fits(ui, layout:readerRect()))
        tap_buttons(t, plugin, "swap")
    end)
    step(function()
        t:shot("swapped")
        t:check("swap puts the book second", not layout:isTextFirst())
        t:check("the book is fitted to its new part", view_fits(ui, layout:readerRect()))
        turn_page(t, plugin)
    end)
    step(function()
        t:shot("swapped_turned")
        t:check("a tap on the book second turns its page", reading_position(ui) ~= t.place)
        tap_buttons(t, plugin, "swap")
    end)
    step(function()
        t:shot("swapped_back")
        t:check("swap again puts the book first", layout:isTextFirst()
            and view_fits(ui, layout:readerRect()))
        tap_buttons(t, plugin, "float")
    end)
    step(function()
        t:shot("floating")
        t:check("float takes the window back over the page", not layout:isSplit())
        t:check("and the book has the whole screen again", view_fits(ui, Screen:getSize()))
        t:check("and its own zoom", zoom_is(ui, zoom))
        tap_buttons(t, plugin, "more", "split", "close")
    end)
    step(function()
        t:shot("closed")
        t:check("closed split, the book has the whole screen", view_fits(ui, Screen:getSize()))
        plugin:toggle()
    end)
    step(function()
        t:check("opened again, it is split again", layout:isSplit()
            and view_fits(ui, layout:readerRect()))
        t.rotation = Screen:getRotationMode()
        ui:handleEvent(Event:new("SetRotationMode", (t.rotation + 1) % 4))
    end)
    step(function()
        t:shot("turned_screen")
        t:check("the screen turned split, the book is fitted to its new part",
            layout:isSplit() and view_fits(ui, layout:readerRect()))
        ui:handleEvent(Event:new("SetRotationMode", t.rotation))
    end)
    step(function()
        t:check("and turned back, to its first part", view_fits(ui, layout:readerRect()))
        tap_buttons(t, plugin, "float")
        show_footer(ui, footer_mode)
    end)
    return steps
end

return h18
