-- What the scenarios of the self-test share: steps that tap the board and the buttons, the
-- dialogs, the divider and the screen, and checks of what they leave.
local Device = require("device")
local Event = require("ui/event")
local I18n = require("i18n")
local Rules = require("chess/rules")
local Split = require("model/split")
local UIManager = require("ui/uimanager")

local Screen = Device.screen

local Helpers = {}

-- The widget shown on top of every other, by UIManager.
local function top_widget()
    local stack = UIManager._window_stack
    return stack[#stack].widget
end

-- The button of the dialog shown on top whose text is label, found among its widgets.
local function dialog_button(label)
    local pending = { top_widget() }
    while #pending > 0 do
        local widget = table.remove(pending)
        if widget.text == label and widget.callback then
            return widget
        end
        for _, child in ipairs(widget) do
            pending[#pending + 1] = child
        end
    end
end

-- Taps the button of the dialog shown on top whose text is label, as a finger would, once the
-- dialog is painted, forgetting the repaints so far.
local function answer_dialog(t, label)
    UIManager:forceRePaint()
    t.repaints = {}
    t:tapRect(dialog_button(I18n.t(label)).dimen)
end

local function center(rect)
    return { x = rect.x + rect.w / 2, y = rect.y + rect.h / 2 }
end

-- A point of the button row that is on no button: just right of the last button on the left.
local function between_buttons(layout)
    local last_left = layout:buttonRect("more")
    return { x = last_left.x + last_left.w + 2, y = last_left.y + last_left.h / 2 }
end

local function offset(p, dx, dy)
    return { x = p.x + dx, y = p.y + dy }
end

-- The steps of a scenario and the function that adds one. The first one goes to the page in
-- CHESSBOARD_PAGE, when it is set.
local function new_steps(plugin)
    local steps = {}
    local function step(fn) steps[#steps + 1] = fn end
    local page = tonumber(os.getenv("CHESSBOARD_PAGE") or "")
    if page then
        step(function() plugin.ui:handleEvent(Event:new("GotoPage", page)) end)
    end
    return steps, step
end

-- The page pixels inside a rect, to compare the page before opening and after closing.
local function grab(rect)
    local copy = {}
    local bb = Screen.bb
    for y = rect.y, rect.y + rect.h - 1 do
        for x = rect.x, rect.x + rect.w - 1 do
            copy[#copy + 1] = bb:getPixel(x, y):getColor8().a
        end
    end
    return copy
end

local function differences(a, b)
    local count = 0
    for i = 1, math.max(#a, #b) do
        if a[i] ~= b[i] then
            count = count + 1
        end
    end
    return count
end

local function same_rect(a, b)
    return a.x == b.x and a.y == b.y and a.w == b.w and a.h == b.h
end

-- Where the reader is. For EPUB, the position in the text. For PDF and DjVu, the top page and
-- the part of it on screen: in continuous scroll mode (the emulator uses it in landscape) a
-- forward tap scrolls the view, and the page number may stay the same.
local function reading_position(ui)
    if ui.rolling then
        return "pos " .. tostring(ui.document:getCurrentPos())
    end
    local view = ui.view
    local state = view.page_scroll and view.page_states[1]
    if state then
        return string.format("page %d y %d", state.page, state.visible_area.y)
    end
    return string.format("page %d y %d", ui:getCurrentPage(), view.visible_area.y)
end

-- Reader zones a drag on the window must not reach.
local READER_DRAG_ZONES = {
    "paging_pan", "paging_pan_release", "paging_swipe", "rolling_pan", "rolling_pan_release",
    "rolling_swipe", "readerhighlight_hold", "readerhighlight_hold_pan",
    "readerhighlight_hold_release", "multiswipe", "inertial_scrolling_touch",
}

local function place_text(rect)
    return rect.x .. "," .. rect.y
end

-- Taps squares of the board by name, one after another, forgetting the repaints so far.
local function tap_squares(t, plugin, ...)
    t.repaints = {}
    for _, name in ipairs({ ... }) do
        t:tapRect(plugin.layout:squareRect(Rules.squareFromName(name), plugin.session:flipped()))
    end
end

-- The squares tapped to play the Ruy Lopez up to 9...d5, the Marshall Attack.
local RUY_LOPEZ = { "e2", "e4", "e7", "e5", "g1", "f3", "b8", "c6", "f1", "b5", "a7", "a6", "b5",
    "a4", "g8", "f6", "e1", "g1", "f8", "e7", "f1", "e1", "b7", "b5", "a4", "b3", "e8", "g8", "c2",
    "c3", "d7", "d5" }

-- Taps buttons of the row shown, by id, one after another, forgetting the repaints so far. One in
-- the closed drawer of the split screen is tapped after the three dots that open it.
local function tap_buttons(t, plugin, ...)
    t.repaints = {}
    local layout = plugin.layout
    for _, id in ipairs({ ... }) do
        if not layout:button(id) and layout:button("open_drawer") then
            t:tapRect(layout:buttonRect("open_drawer"))
        end
        t:tapRect(layout:buttonRect(id))
    end
end

-- What the session view shows on a square, by name: its piece and its marks.
local function square_view(plugin, name)
    return plugin.session:view().squares[Rules.squareFromName(name)]
end

-- Starts the game again from a FEN (the usual start when nil) and repaints the window.
local function load_position(plugin, fen)
    assert(plugin.session.game:reset(fen))
    plugin.window:refresh(plugin.layout:dirtyRect())
end

-- H18: the split screen. Splits it from the main row, plays a move, turns the page of the book in
-- its part, drags the divider, swaps the book and the board, and takes the window back over the
-- page. It works with any book: BOOK=petroff for a PDF.
local function view_fits(ui, rect)
    local dimen = ui.view.dimen
    return dimen.w == rect.w and dimen.h == rect.h, string.format("view %dx%d, part %dx%d",
        dimen.w, dimen.h, rect.w, rect.h)
end

-- Taps the right of the book's part, half way down, after noting where the reader is.
local function turn_page(t, plugin)
    local reader = plugin.layout:readerRect()
    t.place = reading_position(plugin.ui)
    t:tap(reader.x + reader.w * 0.9, reader.y + reader.h / 2)
end

-- Drags the divider of the split screen by travel pixels along the split, slowly, and lifts the
-- finger there.
local function drag_divider(t, layout, travel)
    local from = center(layout:rects().divider)
    local to = layout:splitAxis() == "y" and offset(from, 0, travel) or offset(from, travel, 0)
    t:press(from, to, false)
    t:lift(from, to, "pan_release")
end

-- Drags the divider to give the book a room along the split, within its limits.
local function divider_to(t, layout, text)
    local w, h = layout.screen_w, layout.screen_h
    local travel = Split.fitText(w, h, layout.px, text) - layout:textLength()
    if travel ~= 0 then
        drag_divider(t, layout, layout:isTextFirst() and travel or -travel)
    end
end

-- Where the divider is for each place of the comparison: the room of the book along the split.
local function divider_places(layout)
    local w, h = layout.screen_w, layout.screen_h
    local least, most = Split.textLimits(w, h, layout.px)
    return { { "default", Split.textLength(w, h, layout.px, Split.TEXT_SHARE) },
        { "biggest", least }, { "smallest", most } }
end

-- Whether the board fills the length of its part along the split, with no band beside it.
local function board_fills_part(layout)
    local r = layout:rects()
    return (layout:splitAxis() == "y" and r.inner.h or r.inner.w) == r.board_frame.w
end

-- The steps that take the screenshots of the split screen at each place of the divider, closed
-- and with the drawer open when some buttons are hidden (and then no moves nor chips), named after
-- name.
local function shots_at_places(t, plugin, step, name)
    local layout = plugin.layout
    for _, place in ipairs(divider_places(layout)) do
        step(function()
            divider_to(t, layout, place[2])
        end)
        step(function()
            t:shot(name .. "_" .. place[1])
            if place[1] == "biggest" then
                t:check("at the biggest board the divider stops where the board fills its part",
                    board_fills_part(layout))
            end
            if layout:button("open_drawer") then
                tap_buttons(t, plugin, "open_drawer")
            end
        end)
        step(function()
            if layout:isDrawerOpen() then
                t:shot(name .. "_" .. place[1] .. "_drawer")
                t:check("with the drawer open neither the moves nor the chips show",
                    layout:movesRoom() == nil and #layout:chips() == 0)
                tap_buttons(t, plugin, "close_drawer")
            end
        end)
    end
end

-- Plays moves in coordinate notation, written in one string, each by tapping its squares from and
-- to.
local function play_moves(t, plugin, moves)
    for move in moves:gmatch("%S+") do
        tap_squares(t, plugin, move:sub(1, 2), move:sub(3, 4))
    end
end

-- Taps the chip of a continuation, by its number.
local function tap_chip(t, plugin, index)
    t.repaints = {}
    for _, chip in ipairs(plugin.layout:chips()) do
        if chip.index == index then
            t:tapRect(chip.rect)
        end
    end
end

-- The numbers of the chips shown, in one string.
local function shown_chips(layout)
    local list = {}
    for _, chip in ipairs(layout:chips()) do
        list[#list + 1] = chip.index
    end
    return table.concat(list, " ")
end

Helpers.topWidget = top_widget
Helpers.answerDialog = answer_dialog
Helpers.center = center
Helpers.betweenButtons = between_buttons
Helpers.offset = offset
Helpers.newSteps = new_steps
Helpers.grab = grab
Helpers.differences = differences
Helpers.sameRect = same_rect
Helpers.readingPosition = reading_position
Helpers.READER_DRAG_ZONES = READER_DRAG_ZONES
Helpers.placeText = place_text
Helpers.tapSquares = tap_squares
Helpers.RUY_LOPEZ = RUY_LOPEZ
Helpers.tapButtons = tap_buttons
Helpers.squareView = square_view
Helpers.loadPosition = load_position
Helpers.viewFits = view_fits
Helpers.turnPage = turn_page
Helpers.dragDivider = drag_divider
Helpers.dividerTo = divider_to
Helpers.dividerPlaces = divider_places
Helpers.shotsAtPlaces = shots_at_places
Helpers.playMoves = play_moves
Helpers.tapChip = tap_chip
Helpers.shownChips = shown_chips

return Helpers
