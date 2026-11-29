-- The self-test scenario h19 (see selftest/runner.lua).
local Helpers = require("selftest/helpers")
local Split = require("model/split")
local UIManager = require("ui/uimanager")

local RUY_LOPEZ = Helpers.RUY_LOPEZ
local differences = Helpers.differences
local divider_places = Helpers.dividerPlaces
local divider_to = Helpers.dividerTo
local drag_divider = Helpers.dragDivider
local grab = Helpers.grab
local new_steps = Helpers.newSteps
local same_rect = Helpers.sameRect
local shots_at_places = Helpers.shotsAtPlaces
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- H19: split, the main row's buttons by priority. The dots open the drawer and back closes it,
-- repainting only the room beside the board; a button of the drawer works; moving the divider and
-- closing the window close it. Then the grid, closed and with the drawer open, at the default split
-- and with the board at its biggest and its smallest, with the grid taking at most a third of its
-- room and then a half, for Felipe to choose (the one not chosen goes, and with it GRID_SHARES);
-- and with the book second.
local GRID_SHARES = { third = 1 / 3, half = 1 / 2 }

-- The ids of the buttons shown, in one string.
local function shown_ids(layout)
    local ids = {}
    for _, button in ipairs(layout:buttons()) do
        ids[#ids + 1] = button.id
    end
    return table.concat(ids, " ")
end

-- Taps a button that opens or closes the drawer, and checks that it did, repainting only the room
-- beside the board, once, with a flash when it closes.
local function tap_drawer(t, plugin, id, open)
    local layout = plugin.layout
    tap_buttons(t, plugin, id)
    t:check(id .. (open and " opens" or " closes") .. " the drawer", layout:isDrawerOpen() == open)
    t:repaintedOnce(id .. " repaints only the buttons and the moves", layout:rects().controls,
        open and "ui" or "flashui")
end

-- The same, with the grid taking a share of its room.
local function shots_with_share(t, plugin, step, name)
    step(function()
        Split.GRID_SHARE = GRID_SHARES[name]
        plugin.window:refresh(plugin.layout:rects().window)
    end)
    shots_at_places(t, plugin, step, name)
end

local function h19(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    local share = Split.GRID_SHARE
    step(function()
        t:watchRepaints()
        plugin:toggle()
        tap_buttons(t, plugin, "more", "split")
    end)
    step(function()
        tap_squares(t, plugin, unpack(RUY_LOPEZ))
    end)
    step(function()
        t:shot("grid")
        t:check("the grid shows the buttons of most priority and the dots",
            layout:button("forward") and layout:button("backward") and layout:button("open_drawer")
            and not layout:button("qr"), shown_ids(layout))
        t.grid = grab(layout:rects().controls)
        t.dots = layout:buttonRect("open_drawer")
        tap_drawer(t, plugin, "open_drawer", true)
    end)
    step(function()
        t:shot("drawer")
        t:check("back is in the cell of the dots", same_rect(layout:buttonRect("close_drawer"),
            t.dots))
        t:check("the drawer has the other buttons", layout:button("qr") and layout:button("close"),
            shown_ids(layout))
        t:check("the moves do not show while it is open", layout:movesRoom() == nil)
        tap_buttons(t, plugin, "dark")
    end)
    step(function()
        t:shot("drawer_dark")
        t:check("a button of the drawer works, and the drawer stays", session:isDark()
            and layout:isDrawerOpen())
        tap_buttons(t, plugin, "dark")
        tap_drawer(t, plugin, "close_drawer", false)
    end)
    step(function()
        UIManager:forceRePaint()
        t:check("closed, the room beside the board is as it was, the moves too",
            differences(t.grid, grab(layout:rects().controls)) == 0)
        tap_buttons(t, plugin, "open_drawer")
        drag_divider(t, layout, layout:splitAxis() == "y" and -60 or 60)
    end)
    step(function()
        t:shot("divider_moved")
        t:check("moving the divider closes the drawer", not layout:isDrawerOpen())
        tap_buttons(t, plugin, "open_drawer", "close")
        plugin:toggle()
    end)
    step(function()
        t:check("closing and opening the window closes the drawer", layout:isSplit()
            and not layout:isDrawerOpen())
    end)
    shots_with_share(t, plugin, step, "third")
    shots_with_share(t, plugin, step, "half")
    step(function()
        Split.GRID_SHARE = share
        divider_to(t, layout, divider_places(layout)[1][2])
        tap_buttons(t, plugin, "swap", "close_drawer")
    end)
    step(function()
        t:shot("second")
        tap_buttons(t, plugin, "open_drawer")
    end)
    step(function()
        t:shot("second_drawer")
        tap_buttons(t, plugin, "swap", "close_drawer", "edit")
    end)
    shots_at_places(t, plugin, step, "editor")
    step(function()
        t:check("split, the editor shows all its buttons", #layout:buttons() == 10,
            #layout:buttons())
        tap_buttons(t, plugin, "back", "float")
        plugin:toggle()
    end)
    return steps
end

return h19
