-- Split screen: the book on one part of the screen and the board on the other (model/split.lua and
-- the split state of model/layout.lua).
local Helper = require("helper")
local Layout = require("model/layout")
local Rect = require("model/rect")
local Rects = require("rects")
local Rules = require("chess/rules")
local SIZES = require("model/sizes")
local Split = require("model/split")
local Splits = require("splits")
local eq, test = Helper.eq, Helper.test
local center, contains, overlap = Rects.center, Rects.contains, Rects.overlap
local ids_of = Rects.buttonIds

-- On the emulator a design pixel is 1.05 pixels.
local SCALE = Layout.scaleFor(632, 840)
local MIN_TOUCH = 39 * SCALE
local PORTRAIT, LANDSCAPE = { 632, 840 }, { 840, 632 }
local SCREENS = { PORTRAIT, LANDSCAPE, { 1072, 1448 }, { 1448, 1072 } }

local function new(size, sizes)
    local layout = Layout.new{ screen_w = size[1], screen_h = size[2], scale = SCALE,
        sizes = sizes or SIZES }
    layout:setOpen(true)
    return layout
end

local function split(size)
    local layout = new(size)
    layout:setSplit(true)
    return layout
end

local function screen_of(size)
    return { x = 0, y = 0, w = size[1], h = size[2] }
end

-- Drags from the middle of a rect by dx, dy, and lifts the finger there.
local function drag(layout, rect, dx, dy)
    local x, y = center(rect)
    assert(layout:startDrag(x, y, false), "the drag is not the window's")
    return layout:endDrag(x + dx, y + dy)
end

-- Limits of the divider ----------------------------------------------------------------------

test("the axis of the split is the long side of the screen", function()
    eq(Split.axis(632, 840), "y")
    eq(Split.axis(840, 632), "x")
end)

-- How long the board's part is, along the split, for a board of squares of a side: the board
-- with its coordinates, the borders and the divider.
local function panel_for(px, square)
    return 8 * square + 2 * px.gutter + 2 * px.border + px.divider
end

test("the board's part holds the smallest board and no more than the biggest, and the book keeps"
    .. " a quarter of the screen", function()
        local px = new(PORTRAIT).px
        local least, most = Split.textLimits(632, 840, px)
        -- 632 across: 4 of borders, 158 of least room and 8 of gap on each side of it leave a
        -- board of 454, squares of 53; its part is 454 + 4 + 25, and leaves the book 357, more
        -- than its quarter (210).
        eq({ least, most }, { 357, 541 })
        eq(840 - least, panel_for(px, 53))
        eq(840 - most, panel_for(px, px.min_square))
        eq(Split.fitText(632, 840, px, 10), least)
        eq(Split.fitText(632, 840, px, 2000), most)
        eq(Split.fitText(632, 840, px, 400.4), 400)
        -- 632 across in landscape: 4, 99 of least room and 8 on each side of it leave a board of
        -- 513, squares of 60.
        least, most = Split.textLimits(840, 632, px)
        eq({ least, most }, { 301, 541 })
        eq(840 - least, panel_for(px, 60))
        -- A screen too narrow for anything but the smallest board: the divider has one place, past
        -- the book's quarter.
        least, most = Split.textLimits(300, 840, px)
        eq(least, most)
        eq(840 - least, panel_for(px, px.min_square))
    end)

test("a drag moves the divider along the long side of the screen", function()
    eq(Split.travel(632, 840, 100, 100, 150, 130), 30)
    eq(Split.travel(840, 632, 100, 100, 150, 130), 50)
end)

-- Parts of the screen ------------------------------------------------------------------------

test("the window is not split until asked, and the book has the whole screen", function()
    local layout = new(PORTRAIT)
    eq(layout:isSplit(), false)
    eq(layout:readerRect(), nil)
    eq(layout:rects().reader, nil)
end)

test("split, the book and the window share the screen, half each at first", function()
    for _, size in ipairs(SCREENS) do
        local layout = split(size)
        eq(layout:isSplit(), true)
        local r = layout:rects()
        eq(layout:readerRect(), r.reader)
        assert(not overlap(r.reader, r.window), "they overlap")
        eq(r.reader.w * r.reader.h + r.window.w * r.window.h, size[1] * size[2])
        local long = math.max(size[1], size[2])
        assert(math.abs(layout:textLength() - long / 2) <= 1, "not half")
    end
end)

test("portrait: the book above, the board below on the left and its buttons on its right",
    function()
        local r = split(PORTRAIT):rects()
        eq(r.reader, { x = 0, y = 0, w = 632, h = 420 })
        eq(r.window, { x = 0, y = 420, w = 632, h = 420 })
        eq(r.divider.y, 420)
        assert(r.board_frame.x <= r.inner.x, "the board is not on the left")
        assert(r.buttons.x > r.board_frame.x + r.board_frame.w, "the buttons are not on its right")
        -- The board takes the whole height there is under the divider.
        assert(r.inner.h - r.board_frame.h < 8, "the board is short: " .. r.board_frame.h)
    end)

test("landscape: the book on the left, the board on the right on top and its buttons under it",
    function()
        local r = split(LANDSCAPE):rects()
        eq(r.reader, { x = 0, y = 0, w = 420, h = 632 })
        eq(r.window, { x = 420, y = 0, w = 420, h = 632 })
        eq(r.divider.x, 420)
        assert(r.buttons.y > r.board_frame.y + r.board_frame.h, "the buttons are not under it")
        assert(r.inner.w - r.board_frame.w < 8, "the board is narrow: " .. r.board_frame.w)
    end)

test("however far the divider goes, the buttons are no bigger than their most", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = split(size)
        drag(layout, layout:rects().divider, -800, -800)
        drag(layout, layout:rects().divider, 800, 800)
        for _, button in ipairs(layout:buttons()) do
            assert(button.rect.w <= layout.px.split_button, "wide " .. button.rect.w)
            assert(button.rect.h <= layout.px.split_button, "high " .. button.rect.h)
        end
    end
end)

test("portrait, the buttons are on the right of their room, the spare room by the board",
    function()
        local layout = split(PORTRAIT)
        local right = 0
        for _, button in ipairs(layout:buttons()) do
            right = math.max(right, button.rect.x + button.rect.w)
        end
        local room = layout:rects().buttons
        eq(right, room.x + room.w)
    end)

-- How many lines of moves fit in the room the split window keeps for them.
local function lines_of(layout)
    return math.floor(layout:rects().notation.h / layout.px.notation)
end

-- The smaller side of the buttons of a layout.
local function button_side(layout)
    local rect = layout:buttons()[1].rect
    return math.min(rect.w, rect.h)
end

test("split, the moves take the room above the buttons, wherever the divider is", function()
    for _, size in ipairs(SCREENS) do
        local layout = split(size)
        local function check(where)
            local moves, top = layout:rects().notation, layout:rects().buttons.y
            assert(lines_of(layout) >= 1, "no line of moves " .. where)
            eq(top - (moves.y + moves.h), layout.px.spacing, where)
            assert(button_side(layout) >= layout.px.min_square, "buttons too small " .. where)
        end
        check("at first")
        drag(layout, layout:rects().divider, -800, -800)
        check("one way")
        drag(layout, layout:rects().divider, 800, 800)
        check("the other way")
    end
end)

-- The lines of moves the split screen keeps beside the board in portrait.
local PORTRAIT_LINES = 3

test("split in portrait, beside the board, the moves keep three lines, the board at its biggest"
    .. " too", function()
    for _, size in ipairs({ PORTRAIT, { 1072, 1448 } }) do
        local layout = split(size)
        assert(lines_of(layout) >= PORTRAIT_LINES, "at first")
        drag(layout, layout:rects().divider, 0, -800)
        assert(lines_of(layout) >= PORTRAIT_LINES, "the board at its biggest")
    end
end)

-- At the scale of each screen: a big one with design pixels as small as on the test screens has
-- room for wider cells, as high as a line of moves more.
test("split in landscape, under the board, the moves keep the lines of the least room as wide as"
    .. " the board, the board at its biggest too", function()
    for _, size in ipairs({ LANDSCAPE, { 1448, 1072 } }) do
        local layout = Splits.new(size)
        assert(lines_of(layout) >= Split.LEAST_LINES, "at first")
        drag(layout, layout:rects().divider, -800, 0)
        assert(lines_of(layout) >= Split.LEAST_LINES, "the board at its biggest")
        assert(layout:rects().notation.w >= layout:rects().board_frame.w, "as wide as the board")
    end
end)

-- The room beside the board across the split, and the room inside the window along it.
local function across_and_along(layout)
    local r = layout:rects()
    if layout:splitAxis() == "y" then
        return r.controls.w, r.inner.h
    end
    return r.controls.h, r.inner.w
end

-- The board is as big as fits beside the least room for the buttons and the moves: never more
-- than leaves that room, and one pixel more of square would leave less, unless the board fills its
-- part along the split; on a screen too small for both, it keeps its least size.
local function assert_least_room(layout, where)
    local least = layout.px.least_room[layout:splitAxis()]
    local across, along = across_and_along(layout)
    local framed = layout:rects().board_frame.w
    local smallest = layout:squareSize() == layout.px.min_square
    assert(across >= least or smallest, where .. "room " .. across .. " under " .. least)
    assert(across - 8 < least or framed + 8 > along, where .. "the board could be bigger")
end

-- The same, and in landscape the moves keep the lines of the least room under the buttons.
local function assert_least_room_and_lines(layout, where)
    assert_least_room(layout, where)
    if layout:splitAxis() == "x" then
        assert(lines_of(layout) >= Split.LEAST_LINES, where .. "fewer lines of moves")
    end
end

test("split, the board gives way to the least room beside it, wherever the divider is",
    function()
        for _, size in ipairs(SCREENS) do
            local layout = split(size)
            assert_least_room(layout, "at first ")
            drag(layout, layout:rects().divider, -800, -800)
            assert_least_room(layout, "one way ")
            drag(layout, layout:rects().divider, 800, 800)
            assert_least_room(layout, "the other way ")
        end
        Splits.sweep(assert_least_room_and_lines)
    end)

-- Across the split, where the board with its coordinates ends, where the room beside it starts and
-- ends, and where the inside of the window ends.
local function edges_across(layout)
    local r = layout:rects()
    local a, len = "x", "w"
    if layout:splitAxis() == "x" then
        a, len = "y", "h"
    end
    local function last(rect)
        return rect[a] + rect[len]
    end
    return last(r.board_frame), r.controls[a], last(r.controls), last(r.inner)
end

test("split, the room beside the board keeps the gap from the board and from the edge of the"
    .. " screen, wherever the divider is", function()
        Splits.sweep(function(layout, where)
            local board, start, finish, inside = edges_across(layout)
            eq({ start - board, inside - finish }, { layout.px.spacing, layout.px.spacing },
                where)
        end)
    end)

test("split, the least room is split_room across in portrait, a row of comfortable cells and a"
    .. " line of moves in landscape", function()
        eq(Split.leastRoom(SIZES, "y"), SIZES.split_room)
        eq(Split.leastRoom(SIZES, "x"), SIZES.split_cell + SIZES.spacing + SIZES.notation)
        eq({ Split.leastRoom(SIZES, "y"), Split.leastRoom(SIZES, "x") }, { 150, 94 })
        local layout = split(PORTRAIT)
        eq(layout.px.least_room, { y = 158, x = 99 })
    end)

test("split, on a screen too small for the least board and the least room, the board keeps its"
    .. " least size and the room beside it gets what is left", function()
        local big = {}
        for key, value in pairs(SIZES) do
            big[key] = value
        end
        big.min_square = 60
        for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
            local layout = new(size, big)
            layout:setSplit(true)
            drag(layout, layout:rects().divider, -800, -800)
            local r, px = layout:rects(), layout.px
            local across = across_and_along(layout)
            eq(layout:squareSize(), px.min_square)
            local inner_across = layout:splitAxis() == "y" and r.inner.w or r.inner.h
            eq(across, inner_across - r.board_frame.w - 2 * px.spacing)
            assert(across < px.least_room[layout:splitAxis()], "the room is not under its least")
            for _, button in ipairs(layout:buttons()) do
                assert(contains(r.controls, button.rect), button.id .. " out of the room")
            end
            assert(layout:button("forward") and layout:button("backward"), "no arrows")
        end
    end)

test("split, a row with buttons in another place repaints more than the row", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = split(size)
        local main = layout:rects().buttons
        local changed = layout:showRow("edit")
        eq(changed, not Rect.same(main, layout:rects().buttons))
    end
end)

test("every part of the split window is inside it, and the board apart from the buttons",
    function()
        for _, size in ipairs(SCREENS) do
            local r = split(size):rects()
            for _, part in ipairs({ "divider", "inner", "board", "board_frame", "buttons",
                "notation", "status" }) do
                assert(contains(r.window, r[part]), part)
            end
            assert(not overlap(r.board_frame, r.buttons), "board and buttons")
            assert(not overlap(r.board_frame, r.notation), "board and notation")
            assert(not overlap(r.divider, r.inner), "divider and inside")
            eq(r.board.w, 8 * split(size):squareSize())
        end
    end)

test("swapped, the book goes below or on the right, next to the divider", function()
    local layout = split(PORTRAIT)
    eq(layout:swapSplit(), true)
    eq(layout:isTextFirst(), false)
    local r = layout:rects()
    eq(r.reader, { x = 0, y = 420, w = 632, h = 420 })
    eq(r.window, { x = 0, y = 0, w = 632, h = 420 })
    eq(r.divider.y + r.divider.h, 420)
    layout = split(LANDSCAPE)
    layout:swapSplit()
    r = layout:rects()
    eq(r.reader, { x = 420, y = 0, w = 420, h = 632 })
    eq(r.divider.x + r.divider.w, 420)
    layout:swapSplit()
    eq(layout:rects().reader.x, 0)
end)

test("a floating window does not swap", function()
    eq(new(PORTRAIT):swapSplit(), false)
end)

test("closed, the book has the whole screen, and opened again it is split again", function()
    local layout = split(PORTRAIT)
    layout:setOpen(false)
    eq(layout:readerRect(), nil)
    layout:setOpen(true)
    eq(layout:readerRect(), { x = 0, y = 0, w = 632, h = 420 })
end)

-- Buttons ------------------------------------------------------------------------------------

test("split, the main row has the buttons of the game, QR, dark, swap and float; no eye or size",
    function()
        local layout = split(PORTRAIT)
        layout:setDrawer(true)
        eq(ids_of(layout), { "forward", "backward", "fork", "flip", "edit", "close_drawer", "reset",
            "cut", "close", "float", "swap", "dark", "qr" })
    end)

test("the more row of the floating window has the button that splits the screen", function()
    local layout = new(PORTRAIT)
    layout:showRow("more")
    eq(layout:button("split").enabled, true)
end)

test("splitting and floating again show the main row", function()
    local layout = new(PORTRAIT)
    layout:showRow("edit")
    layout:setSplit(true)
    eq(layout:shownRow(), "main")
    layout:showRow("edit")
    layout:setSplit(false)
    eq(layout:shownRow(), "main")
end)

test("split, the buttons are big, apart and inside the room beside the board", function()
    for _, size in ipairs(SCREENS) do
        local layout = split(size)
        for _, row in ipairs({ "main", "edit" }) do
            layout:showRow(row)
            local buttons = layout:buttons()
            for i, button in ipairs(buttons) do
                assert(contains(layout:rects().buttons, button.rect), row .. " " .. button.id)
                assert(button.rect.w >= MIN_TOUCH and button.rect.h >= MIN_TOUCH,
                    row .. " " .. button.id .. " small")
                for j = i + 1, #buttons do
                    assert(not overlap(button.rect, buttons[j].rect), button.id)
                end
            end
        end
    end
end)

test("split, the edit row shows the pieces bare and its other buttons on cards", function()
    local layout = split(PORTRAIT)
    layout:showRow("edit")
    eq(layout:button("queen").upper, true)
    eq(layout:button("color").upper, true)
    eq(layout:button("clear").upper, nil)
end)

-- Taps ---------------------------------------------------------------------------------------

test("split, a tap finds the squares, the buttons, the strip and the divider", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = split(size)
        eq(layout:hit(center(layout:squareRect(Rules.squareFromName("e4"), false))),
            { zone = "board", square = Rules.squareFromName("e4") })
        eq(layout:hit(center(layout:buttonRect("flip"))), { zone = "button", button = "flip" })
        eq(layout:hit(center(layout:buttonRect("edit"))),
            { zone = "button", button = "edit", opens = "edit" })
        eq(layout:hit(center(layout:rects().notation)), { zone = "notation" })
        eq(layout:hit(center(layout:rects().divider)), { zone = "divider" })
        eq(layout:hit(center(layout:rects().reader)), nil)
    end
end)

test("split, the coordinate strips count as the board", function()
    local r = split(PORTRAIT):rects()
    eq(split(PORTRAIT):hit(center(r.files)), { zone = "board" })
end)

-- Divider ------------------------------------------------------------------------------------

test("dragging the divider gives the book the room up to where the finger is lifted", function()
    local layout = split(PORTRAIT)
    eq(drag(layout, layout:rects().divider, 0, -60), true)
    eq(layout:textLength(), 360)
    eq(layout:rects().window, { x = 0, y = 360, w = 632, h = 480 })
    layout = split(LANDSCAPE)
    eq(drag(layout, layout:rects().divider, 40, 0), true)
    eq(layout:rects().reader.w, 460)
end)

test("with the book second, the divider follows the finger the other way", function()
    local layout = split(PORTRAIT)
    layout:swapSplit()
    drag(layout, layout:rects().divider, 0, -60)
    eq(layout:rects().reader, { x = 0, y = 360, w = 632, h = 480 })
end)

test("the board grows with its part of the screen, and shrinks with it", function()
    local layout = split(PORTRAIT)
    local square = layout:squareSize()
    drag(layout, layout:rects().divider, 0, -60)
    assert(layout:squareSize() > square, "it did not grow")
    drag(layout, layout:rects().divider, 0, 120)
    assert(layout:squareSize() < square, "it did not shrink")
end)

test("the divider stops at its limits, and a drag across it does nothing", function()
    local layout = split(PORTRAIT)
    local least, most = Split.textLimits(632, 840, layout.px)
    drag(layout, layout:rects().divider, 0, -800)
    eq(layout:textLength(), least)
    eq(drag(layout, layout:rects().divider, 30, 0), false)
    drag(layout, layout:rects().divider, 0, 800)
    eq(layout:textLength(), most)
    assert(layout:squareSize() >= layout.px.min_square)
end)

-- The length of the board's part along the split that the board with its coordinates leaves
-- empty, inside the borders and past the divider.
local function spare_along(layout)
    local r = layout:rects()
    local inner = layout:splitAxis() == "y" and r.inner.h or r.inner.w
    return inner - r.board_frame.w
end

test("the divider stops where the board stops growing: the board fills its part, and a drag on"
    .. " towards the book does nothing", function()
        for _, size in ipairs(SCREENS) do
            for _, text_first in ipairs({ true, false }) do
                local layout = split(size)
                if not text_first then
                    layout:swapSplit()
                end
                local where = size[1] .. "x" .. size[2] .. (text_first and " first" or " second")
                local towards_book = text_first and -1 or 1
                local dx, dy = 0, 2000 * towards_book
                if layout:splitAxis() == "x" then
                    dx, dy = dy, 0
                end
                eq(drag(layout, layout:rects().divider, dx, dy), true, where)
                local least = Split.textLimits(size[1], size[2], layout.px)
                eq(layout:textLength(), least, where)
                eq(spare_along(layout), 0, where)
                local square = layout:squareSize()
                eq(drag(layout, layout:rects().divider, dx / 100, dy / 100), false, where)
                eq({ layout:textLength(), layout:squareSize() }, { least, square }, where)
                -- One pixel back, the board is a size smaller.
                eq(layout:setTextLength(least + 1), true, where)
                assert(layout:squareSize() < square, where .. " the board did not shrink")
            end
        end
    end)

-- Whole pixels: the book's room and the limit are both whole, and the biggest board is worked out
-- from the same whole sizes, so at its biggest the board fills its part to the pixel.
test("wherever the divider is, a board at its biggest leaves no length of its part empty",
    function()
        local biggest = {}
        Splits.sweep(function(layout, where)
            local key = layout.screen_w .. "x" .. layout.screen_h
            if not biggest[key] then
                local least = Split.textLimits(layout.screen_w, layout.screen_h, layout.px)
                local text = layout:textLength()
                layout:setTextLength(least)
                biggest[key] = layout:squareSize()
                layout:setTextLength(text)
            end
            assert(layout:squareSize() <= biggest[key], where .. "bigger than the biggest")
            if layout:squareSize() == biggest[key] then
                eq(spare_along(layout), 0, where)
            end
        end)
    end)

test("the limits of the divider are the same whatever row of buttons shows", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = Splits.placeDivider(split(size), "biggest")
        local text, window = layout:textLength(), layout:rects().window
        layout:showRow("edit")
        eq({ layout:textLength(), layout:rects().window }, { text, window })
        eq(layout:moveDivider(layout:isTextFirst() and -50 or 50), false)
        eq(spare_along(layout), 0)
    end
end)

test("a share of the book saved past the limit comes back to it", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = new(size)
        layout:usePreferences({ split = true, text_share = 0.3 })
        eq(layout:textLength(), (Split.textLimits(size[1], size[2], layout.px)))
        eq(spare_along(layout), 0)
    end
end)

test("the divider is held while the finger that went down on it is down", function()
    local layout = split(PORTRAIT)
    eq(layout:isDividing(), false)
    local x, y = center(layout:rects().divider)
    layout:startDrag(x, y, false)
    eq(layout:isDividing(), true)
    eq(layout:pressedButton(), nil)
    layout:endDrag(x, y)
    eq(layout:isDividing(), false)
    x, y = center(layout:rects().board)
    layout:startDrag(x, y, false)
    eq(layout:isDividing(), false)
end)

test("while a promotion waits for its piece the divider does not move", function()
    local layout = split(PORTRAIT)
    local x, y = center(layout:rects().divider)
    layout:startDrag(x, y, false, true)
    eq(layout:endDrag(x, y - 60), false)
    eq(layout:textLength(), 420)
end)

test("a drag from the board does not move the divider", function()
    local layout = split(PORTRAIT)
    eq(drag(layout, layout:rects().board, 0, -60), false)
    eq(layout:textLength(), 420)
end)

-- Floating again and turning the screen --------------------------------------------------------

test("floating again, the window is back where it was and as big", function()
    local layout = new(PORTRAIT)
    layout:resize(2)
    layout:moveTo(40, 50)
    local before = layout:rects()
    layout:setSplit(true)
    eq(layout:setSplit(true), false)
    eq(layout:setSplit(false), true)
    eq(layout:rects(), before)
    eq(layout:readerRect(), nil)
end)

test("turning the screen keeps the split and the share of the book", function()
    local layout = split(PORTRAIT)
    drag(layout, layout:rects().divider, 0, -60)
    eq(layout:setScreen(632, 840), false)
    eq(layout:setScreen(840, 632), true)
    eq(layout:isSplit(), true)
    eq(layout:splitAxis(), "x")
    eq(layout:textLength(), 360) -- 3 / 7 of 840
    eq(layout:rects().reader, { x = 0, y = 0, w = 360, h = 632 })
end)

test("floating again after the screen turned, the window is in its default place", function()
    local layout = split(PORTRAIT)
    layout:setScreen(840, 632)
    layout:setSplit(false)
    local fresh = new(LANDSCAPE)
    eq(layout:rects().window, fresh:rects().window)
end)

test("the split window covers the whole screen but the book's part", function()
    for _, size in ipairs(SCREENS) do
        local r = split(size):rects()
        assert(contains(screen_of(size), r.window))
        assert(contains(screen_of(size), r.reader))
    end
end)
