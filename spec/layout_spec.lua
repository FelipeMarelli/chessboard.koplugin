-- H03: geometry of the floating window (model/layout.lua).
local Helper = require("helper")
local Layout = require("model/layout")
local Rects = require("rects")
local Rules = require("chess/rules")
local THEME_SIZES = require("model/sizes")
local eq, test = Helper.eq, Helper.test

local sq = Rules.squareFromName

-- Sizes in design pixels; on the emulator (632 by 840) one is 1.05 pixels.
local SIZES = { row = 39, button = 50, border = 2, margin = 11, min_square = 29, size_step = 6 }
local SCALE = Layout.scaleFor(632, 840)
-- The smallest surface to tap, 7 mm on a 6-inch screen.
local MIN_TOUCH = 39

local function new(w, h, open)
    local layout = Layout.new{ screen_w = w, screen_h = h, scale = SCALE, sizes = SIZES }
    layout:setOpen(open ~= false)
    return layout
end

-- Design pixels -------------------------------------------------------------------------------

test("a design pixel grows with the screen, as the 600 by 800 one fits in it", function()
    eq(Layout.scaleFor(600, 800), 1)
    eq(Layout.scaleFor(1200, 1600), 2)
    eq(Layout.scaleFor(632, 840), 1.05) -- the long side is the tighter one
    eq(Layout.scaleFor(1200, 1800), 2) -- and here the short one
end)

test("turning the screen does not change the size of a design pixel", function()
    eq(Layout.scaleFor(840, 632), Layout.scaleFor(632, 840))
    eq(Layout.scaleFor(1648, 1236), Layout.scaleFor(1236, 1648))
end)

test("a size in design pixels is whole pixels, rounded, and never under one", function()
    eq(Layout.px(39, 1.05), 41)
    eq(Layout.px(10, 2.06), 21)
    eq(Layout.px(2, 1.05), 2)
    eq(Layout.px(0.2, 1), 1)
end)

local function is_int(n)
    return type(n) == "number" and n % 1 == 0
end

local center, contains, overlap = Rects.center, Rects.contains, Rects.overlap
local ids_of = Rects.buttonIds

local SCREENS = { { 632, 840 }, { 840, 632 }, { 1072, 1448 }, { 1448, 1072 }, { 300, 220 } }

-- 3. First place ------------------------------------------------------------------------------

test("C3: the window starts centred at the bottom, the board near 60 % of the short side",
    function()
        for _, size in ipairs({ { 632, 840 }, { 840, 632 }, { 1072, 1448 }, { 1448, 1072 } }) do
            local w, h = size[1], size[2]
            local r = new(w, h):rects()
            local short = math.min(w, h)
            assert(math.abs(r.board.w - 0.6 * short) <= 8, "board " .. r.board.w)
            assert(math.abs(2 * r.window.x + r.window.w - w) <= 1, "not centred")
            local gap = h - (r.window.y + r.window.h)
            assert(gap >= 0 and gap <= 0.05 * h, "not at the bottom: " .. gap)
        end
    end)

test("C3: the exact place on the screens of the UI test", function()
    eq(new(632, 840):rects().window, { x = 126, y = 407, w = 380, h = 421 })
    eq(new(840, 632):rects().window, { x = 230, y = 199, w = 380, h = 421 })
end)

test("C3: on a small screen the window still fits, with squares of the minimum size or more",
    function()
        for _, size in ipairs(SCREENS) do
            local layout = new(size[1], size[2])
            local r = layout:rects()
            assert(layout:squareSize() >= 30, "square " .. layout:squareSize())
            if size[1] >= 300 and size[2] >= 300 then
                assert(contains({ x = 0, y = 0, w = size[1], h = size[2] }, r.window))
            end
        end
    end)

-- 2. Parts of the window ------------------------------------------------------------------------

test("C2: the board and a row of buttons under it, inside the window", function()
    local r = new(632, 840):rects()
    for _, part in ipairs({ "board", "buttons" }) do
        assert(contains(r.window, r[part]), part)
    end
    eq(r.board.y + r.board.h, r.buttons.y)
    eq(r.buttons.w, r.board.w)
    eq(r.titlebar, nil)
end)

-- The buttons of the main row, from left to right.
-- E01 put the fork button in the place of close, which went to the more row.
local MAIN_ROW = { "peek", "move", "flip", "edit", "more", "fork", "backward", "forward" }

-- The buttons of the row shown that lie in an area.
local function buttons_in(layout, area)
    local list = {}
    for _, button in ipairs(layout:buttons()) do
        if contains(area, button.rect) then
            list[#list + 1] = button
        end
    end
    return list
end

-- Every button of the row shown is in the row under the board, MIN_TOUCH or more on each side, or
-- in the strip of moves (the upper ones of the edit row), as high as the strip. Narrower than
-- MIN_TOUCH only when their area has no room for them all at it, and then all of the same width.
local function assert_buttons_fit(layout, scale)
    local rects = layout:rects()
    local seven = MIN_TOUCH * scale - 1
    local count = 0
    local function check(area)
        local buttons = buttons_in(layout, area)
        local room = area.w >= #buttons * seven
        for _, button in ipairs(buttons) do
            eq(button.rect.h, area.h)
            assert(button.rect.w >= seven or (not room and button.rect.w == buttons[1].rect.w),
                "button narrower than MIN_TOUCH: " .. button.id)
        end
        count = count + #buttons
    end
    assert(rects.buttons.h >= seven, "row lower than MIN_TOUCH")
    check(rects.buttons)
    if rects.notation then
        check(rects.notation)
    end
    eq(count, #layout:buttons())
end

test("C2, E01 C6: eye, move, flip, edit and more from the left; fork, backward and forward at"
    .. " the right", function()
        local layout = new(632, 840)
        local row = layout:rects().buttons
        assert_buttons_fit(layout, SCALE)
        eq(ids_of(layout), MAIN_ROW)
        eq(layout:buttonRect("peek").x, row.x)
        eq(layout:buttonRect("forward").x + layout:buttonRect("forward").w, row.x + row.w)
        eq(layout:buttonRect("peek"), layout:buttons()[1].rect)
        eq(layout:buttonRect("nothing"), nil)
    end)

-- 6. Square board, equal squares ----------------------------------------------------------------

test("C6: the board is square and its 64 squares tile it in equal whole pixels", function()
    for _, size in ipairs(SCREENS) do
        local layout = new(size[1], size[2])
        local board = layout:rects().board
        local s = layout:squareSize()
        eq(board.w, board.h); eq(board.w, 8 * s)
        for _, flipped in ipairs({ false, true }) do
            local seen = {}
            for square = 1, 64 do
                local rect = layout:squareRect(square, flipped)
                assert(is_int(rect.x) and is_int(rect.y) and rect.w == s and rect.h == s)
                assert(contains(board, rect))
                local key = rect.x .. "," .. rect.y
                assert(not seen[key], "two squares at " .. key)
                seen[key] = true
            end
        end
    end
end)

test("C6: every rect of the window is in whole pixels", function()
    for _, size in ipairs(SCREENS) do
        local layout = new(size[1], size[2])
        local rects = layout:rects()
        for name, rect in pairs(rects) do
            for _, k in ipairs({ "x", "y", "w", "h" }) do
                assert(is_int(rect[k]), name .. "." .. k)
            end
        end
    end
end)

-- 9. Flipping ----------------------------------------------------------------------------------

test("C9: a1 is at the bottom left, and at the top right when the board is flipped", function()
    local layout = new(632, 840)
    local board = layout:rects().board
    local s = layout:squareSize()
    local bottom, right = board.y + board.h - s, board.x + board.w - s
    eq(layout:squareRect(sq("a1"), false), { x = board.x, y = bottom, w = s, h = s })
    eq(layout:squareRect(sq("h8"), false), { x = right, y = board.y, w = s, h = s })
    eq(layout:squareRect(sq("a1"), true), { x = right, y = board.y, w = s, h = s })
    eq(layout:squareRect(sq("h8"), true), { x = board.x, y = bottom, w = s, h = s })
    eq(layout:squareRect(sq("e4"), true), layout:squareRect(sq("d5"), false))
end)

-- 7. Coordinate labels -------------------------------------------------------------------------

local function labels(flipped)
    local names = { file = {}, rank = {} }
    for _, label in ipairs(Layout.labelSquares(flipped)) do
        names[label.kind][#names[label.kind] + 1] = Rules.squareName(label.square)
    end
    table.sort(names.file); table.sort(names.rank)
    return names
end

test("C7: files go on the bottom row and ranks on the left column, and follow the flip",
    function()
        eq(labels(false), { file = { "a1", "b1", "c1", "d1", "e1", "f1", "g1", "h1" },
            rank = { "a1", "a2", "a3", "a4", "a5", "a6", "a7", "a8" } })
        eq(labels(true), { file = { "a8", "b8", "c8", "d8", "e8", "f8", "g8", "h8" },
            rank = { "h1", "h2", "h3", "h4", "h5", "h6", "h7", "h8" } })
        local layout = new(632, 840)
        local board = layout:rects().board
        for _, flipped in ipairs({ false, true }) do
            for _, label in ipairs(Layout.labelSquares(flipped)) do
                local rect = layout:squareRect(label.square, flipped)
                if label.kind == "file" then
                    eq(rect.y + rect.h, board.y + board.h)
                else
                    eq(rect.x, board.x)
                end
            end
        end
    end)

-- 10. Taps -------------------------------------------------------------------------------------

test("C10: a tap on a square gives that square, with the board either way round", function()
    local layout = new(632, 840)
    for _, flipped in ipairs({ false, true }) do
        for square = 1, 64 do
            local x, y = center(layout:squareRect(square, flipped))
            eq(layout:hit(x, y, flipped), { zone = "board", square = square })
            local rect = layout:squareRect(square, flipped)
            eq(layout:hit(rect.x, rect.y, flipped).square, square)
            eq(layout:hit(rect.x + rect.w - 1, rect.y + rect.h - 1, flipped).square, square)
        end
    end
end)

test("C10: taps on the buttons and between them", function()
    local layout = new(632, 840)
    eq(layout:hit(center(layout:buttonRect("fork"))), { zone = "button", button = "fork" })
    eq(layout:hit(center(layout:buttonRect("flip"))), { zone = "button", button = "flip" })
    eq(layout:hit(center(layout:buttonRect("edit"))), { zone = "button", button = "edit",
        opens = "edit" })
    -- On a big screen the row has room between the left buttons and the right ones.
    local big = new(1272, 1696)
    local last = big:buttonRect("more")
    assert(last.x + last.w + 1 < big:buttonRect("fork").x, "no room between the buttons")
    eq(big:hit(last.x + last.w + 1, last.y + 1), { zone = "button" })
end)

test("C10: a tap outside the window, or with the window closed, is not the window's", function()
    local layout = new(632, 840)
    local w = layout:rects().window
    for _, point in ipairs({ { 0, 0 }, { w.x - 1, w.y + 10 }, { w.x + w.w, w.y + 10 },
        { w.x + 10, w.y - 1 }, { w.x + 10, w.y + w.h } }) do
        eq(layout:hit(point[1], point[2], false), nil)
    end
    local x, y = center(w)
    assert(layout:hit(x, y, false))
    layout:setOpen(false)
    eq(layout:isOpen(), false)
    eq(layout:hit(x, y, false), nil)
end)

test("C10: every point inside the window, border included, belongs to some part", function()
    local layout = new(840, 632)
    local w = layout:rects().window
    for y = w.y, w.y + w.h - 1 do
        for x = w.x, w.x + w.w - 1, 7 do
            assert(layout:hit(x, y, true), "nothing at " .. x .. "," .. y)
        end
        assert(layout:hit(w.x + w.w - 1, y, false))
    end
    eq(layout:hit(w.x, w.y + w.h - 1, false), { zone = "button", button = "peek" })
    eq(layout:hit(w.x + w.w - 1, w.y + w.h - 1, false), { zone = "button", button = "forward" })
    eq(layout:hit(w.x + w.w - 1, w.y, false), { zone = "board", square = 64 })
end)

-- 11. Repainting -------------------------------------------------------------------------------

test("C11: the region to repaint is the window, or what covers the old and the new one",
    function()
        local layout = new(632, 840)
        local before = layout:rects()
        eq(layout:dirtyRect(), before.window)
        eq(layout:dirtyRect(before), before.window)
        layout:setScreen(840, 632)
        local now = layout:rects().window
        local dirty = layout:dirtyRect(before)
        assert(contains(dirty, now) and contains(dirty, before.window))
        eq(dirty, { x = 126, y = 199, w = 484, h = 629 })
    end)

-- Rotation -------------------------------------------------------------------------------------

test("a new screen size places the window again, inside the screen", function()
    local layout = new(632, 840)
    layout:setScreen(840, 632)
    eq(layout:rects().window, new(840, 632):rects().window)
    eq(layout:isOpen(), true)
end)

test("the same screen size keeps the window where it is", function()
    local layout = new(632, 840)
    layout:moveTo(20, 30)
    layout:setScreen(632, 840)
    eq(layout:rects().window.x, 20); eq(layout:rects().window.y, 30)
end)

-- H04. Moving the window -----------------------------------------------------------------------

-- H17 C1 put the eye before it, first of the row.
test("H04 C1: the move button comes after the eye, on the same grid as the others", function()
    for _, size in ipairs(SCREENS) do
        local layout = new(size[1], size[2])
        local eye = layout:buttonRect("peek")
        local move, after = layout:buttonRect("move"), layout:buttonRect("flip")
        eq(move, { x = eye.x + eye.w, y = after.y, w = after.w, h = after.h })
        eq(after.x, move.x + move.w)
        eq(layout:hit(center(move)), { zone = "button", button = "move" })
    end
end)

-- Shrinks or grows the board as far as it goes.
local function smallest(layout)
    while layout:resize(-1) do end
    return layout
end

local function biggest(layout)
    while layout:resize(1) do end
    return layout
end

-- Layouts with the sizes of ui/theme.lua, at their minimum size, on the emulator and on a screen
-- of twice the density.
local function smallest_with_theme_sizes()
    local sizes = { row = 39, button = 39, border = 2, margin = 11, min_square = 29, gutter = 14,
        notation = 26, size_step = 6 }
    local list = {}
    for _, size in ipairs({ { 632, 840 }, { 1272, 1696 } }) do
        local layout = Layout.new{ screen_w = size[1], screen_h = size[2],
            scale = Layout.scaleFor(size[1], size[2]), sizes = sizes }
        layout:setOpen(true)
        list[#list + 1] = smallest(layout)
    end
    return list
end

local function assert_apart(list)
    for i = 1, #list do
        for j = i + 1, #list do
            assert(not overlap(list[i].rect, list[j].rect), list[i].id .. " " .. list[j].id)
        end
    end
end

test("H04 C1: with the window at its minimum size the buttons do not overlap", function()
    for _, layout in ipairs(smallest_with_theme_sizes()) do
        assert_apart(layout:buttons())
    end
end)

local MARGIN = 12 -- SIZES.margin on the emulator

test("H04: moveTo puts the top left corner of the window at a point", function()
    local layout = new(632, 840)
    local before = layout:rects()
    layout:moveTo(40, 50)
    local now = layout:rects()
    eq(now.window, { x = 40, y = 50, w = before.window.w, h = before.window.h })
    eq(now.board.x - now.window.x, before.board.x - before.window.x)
    eq(now.board.y - now.window.y, before.board.y - before.window.y)
    eq(layout:buttonRect("forward").y, now.buttons.y)
end)

test("H04 C3: moved past an edge, the window rests against that edge, at the margin", function()
    for _, size in ipairs({ { 632, 840 }, { 840, 632 } }) do
        local w, h = size[1], size[2]
        local layout = new(w, h)
        local win = layout:rects().window
        layout:moveTo(-500, -500)
        eq(layout:rects().window.x, MARGIN); eq(layout:rects().window.y, MARGIN)
        layout:moveTo(5000, 5000)
        eq(layout:rects().window.x, w - MARGIN - win.w)
        eq(layout:rects().window.y, h - MARGIN - win.h)
        layout:moveTo(-1, 100)
        eq(layout:rects().window.x, MARGIN); eq(layout:rects().window.y, 100)
        assert(contains({ x = 0, y = 0, w = w, h = h }, layout:rects().window))
    end
end)

test("H04 C3: when the margins do not fit, the window rests against the screen edge", function()
    local layout = new(300, 220)
    local win = layout:rects().window
    assert(win.h + 2 * MARGIN > 220, "the window should not fit with margins here")
    layout:moveTo(5000, 5000)
    eq(layout:rects().window.y, math.max(0, 220 - win.h))
    layout:moveTo(-5000, -5000)
    eq(layout:rects().window.y, 0)
end)

test("H04: moveTo keeps whole pixels", function()
    local layout = new(632, 840)
    layout:moveTo(40.4, 50.6)
    eq(layout:rects().window.x, 40); eq(layout:rects().window.y, 51)
end)

local function row_point(layout)
    return center(layout:buttonRect("move"))
end

test("H04 C1: dragging the move button moves the window as far as the finger went", function()
    local layout = new(632, 840)
    local before = layout:rects().window
    local x, y = row_point(layout)
    eq(layout:startDrag(x, y, false), true)
    eq(layout:isDragging(), true)
    eq(layout:dragRect(x - 30, y - 200), { x = before.x - 30, y = before.y - 200,
        w = before.w, h = before.h })
    eq(layout:rects().window, before, "the window stays until the finger is lifted")
    eq(layout:endDrag(x - 40, y - 300), true)
    eq(layout:isDragging(), false)
    eq(layout:rects().window, { x = before.x - 40, y = before.y - 300, w = before.w, h = before.h })
end)

test("H04 C1: a drag that starts on a square is the window's but does not move it", function()
    local layout = new(632, 840)
    local before = layout:rects().window
    for _, flipped in ipairs({ false, true }) do
        local x, y = center(layout:squareRect(sq("e2"), flipped))
        eq(layout:startDrag(x, y, flipped), true)
        eq(layout:dragRect(x - 100, y - 100), nil)
        eq(layout:endDrag(x - 100, y - 100), false)
        eq(layout:isDragging(), false)
        eq(layout:rects().window, before)
    end
end)

test("the move button let go where it was says so, a drag that moved the window does not",
    function()
        local layout = new(632, 840)
        local x, y = row_point(layout)
        layout:startDrag(x, y, false)
        eq({ layout:endDrag(x, y) }, { false, true })
        layout:startDrag(x, y, false)
        eq({ layout:endDrag(x - 40, y - 300) }, { true })
        local bx, by = center(layout:buttonRect("flip"))
        layout:startDrag(bx, by, false)
        eq({ layout:endDrag(bx, by) }, { false, false })
    end)

test("H08 C4: a locked drag from the move button is the window's but does not move it",
    function()
        local layout = new(632, 840)
        local before = layout:rects().window
        local x, y = row_point(layout)
        eq(layout:startDrag(x, y, false, true), true)
        eq(layout:pressedButton(), nil)
        eq(layout:dragRect(x - 30, y - 200), nil)
        eq(layout:endDrag(x - 30, y - 200), false)
        eq(layout:rects().window, before)
    end)

test("H17 C2, C3: the window hides while the finger is on the eye, and comes back the same",
    function()
        local layout = new(632, 840)
        local before = layout:rects()
        local x, y = center(layout:buttonRect("peek"))
        eq(layout:isHidden(), false)
        eq(layout:startDrag(x, y, false), true)
        eq(layout:isHidden(), true)
        eq(layout:pressedButton(), nil, "the eye is not marked: the window is not shown")
        eq(layout:endDrag(x - 100, y - 300), false, "the window does not move")
        eq(layout:isHidden(), false)
        eq(layout:rects(), before)
    end)

test("H17 C3: the eye hides the window in any state, and only while the finger is down",
    function()
        local layout = new(632, 840)
        local x, y = center(layout:buttonRect("peek"))
        layout:startDrag(x, y, false, true)
        eq(layout:isHidden(), true, "even while a promotion waits for its piece")
        layout:setOpen(false)
        eq(layout:isHidden(), false, "closed while hidden")
        layout:setOpen(true)
        local square_x, square_y = center(layout:squareRect(sq("e2"), false))
        layout:startDrag(square_x, square_y, false)
        eq(layout:isHidden(), false, "a drag from the board")
    end)

test("H04 C2: the move button is pressed while it drags the window, and only then", function()
    local layout = new(632, 840)
    eq(layout:pressedButton(), nil)
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    eq(layout:pressedButton(), "move")
    layout:endDrag(x - 30, y - 30)
    eq(layout:pressedButton(), nil, "lifted")
    local square_x, square_y = center(layout:squareRect(sq("e2"), false))
    layout:startDrag(square_x, square_y, false)
    eq(layout:pressedButton(), nil, "a drag from the board")
    layout:startDrag(x, y, false)
    layout:setOpen(false)
    eq(layout:pressedButton(), nil, "closed while dragging")
end)

test("H04: a drag that starts off the window, or with it closed, is not the window's", function()
    local layout = new(632, 840)
    local w = layout:rects().window
    eq(layout:startDrag(w.x - 1, w.y + 10, false), false)
    eq(layout:isDragging(), false)
    eq(layout:dragRect(10, 10), nil)
    eq(layout:endDrag(10, 10), false)
    eq(layout:rects().window, w)
    local x, y = row_point(layout)
    layout:setOpen(false)
    eq(layout:startDrag(x, y, false), false)
end)

test("H04 C5: the drag goes on wherever the finger goes, also off the window", function()
    local layout = new(632, 840)
    local w = layout:rects().window
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    eq(layout:startDrag(x, y, false), true, "the same start goes on with the drag")
    assert(layout:dragRect(5, 5), "the finger left the window")
    eq(layout:endDrag(x, 5), true)
    eq(layout:rects().window.y, MARGIN)
    eq(layout:rects().window.x, w.x)
end)

test("H04: a new start point starts a new drag", function()
    local layout = new(632, 840)
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    local square_x, square_y = center(layout:squareRect(sq("e4"), false))
    eq(layout:startDrag(square_x, square_y, false), true)
    eq(layout:dragRect(0, 0), nil, "this one started on the board")
end)

test("H04 C3: dropped past an edge, the window rests against the nearest edge", function()
    local layout = new(632, 840)
    local w = layout:rects().window
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    local target = layout:dragRect(x + 2000, y + 15)
    eq(target.x, 632 - MARGIN - w.w, "the rect shown while dragging is kept on the screen too")
    layout:endDrag(x + 2000, y + 15)
    eq(layout:rects().window, { x = 632 - MARGIN - w.w, y = 840 - MARGIN - w.h, w = w.w, h = w.h })
end)

test("H04 C6: lifting the finger where it went down does not move the window", function()
    local layout = new(632, 840)
    local w = layout:rects().window
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    eq(layout:endDrag(x, y), false)
    eq(layout:rects().window, w)
    eq(layout:isDragging(), false)
end)

test("H04 C4: the region to repaint after a drop covers where the window was and is", function()
    local layout = new(632, 840)
    local before = layout:rects()
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    layout:endDrag(x - 100, y - 300)
    local dirty = layout:dirtyRect(before)
    assert(contains(dirty, before.window) and contains(dirty, layout:rects().window))
end)

test("H04: closing the window or turning the screen drops the drag", function()
    local layout = new(632, 840)
    local x, y = row_point(layout)
    layout:startDrag(x, y, false)
    layout:setOpen(false)
    eq(layout:isDragging(), false)
    layout:setOpen(true)
    layout:startDrag(x, y, false)
    layout:setScreen(840, 632)
    eq(layout:isDragging(), false)
end)

-- Coordinates outside the board ---------------------------------------------------------------

-- An open layout with the sizes of SIZES and some more, or other, sizes.
local function with_sizes(w, h, more)
    local sizes = {}
    for k, v in pairs(SIZES) do sizes[k] = v end
    for k, v in pairs(more) do sizes[k] = v end
    local layout = Layout.new{ screen_w = w, screen_h = h, scale = SCALE, sizes = sizes }
    layout:setOpen(true)
    return layout
end

local function with_gutter(w, h)
    return with_sizes(w, h, { gutter = 14 })
end

test("C7: without gutters each label is centred in its own square", function()
    local layout = new(632, 840)
    eq(layout:rects().files, nil); eq(layout:rects().ranks, nil)
    for _, flipped in ipairs({ false, true }) do
        for _, label in ipairs(layout:labels(flipped)) do
            eq(label.rect, layout:squareRect(label.square, flipped))
        end
    end
end)

-- This criterion changed on 21 November 2026: the coordinates go all around the board, on white,
-- instead of only on its left and under it.
test("C7: with gutters, ranks go in strips left and right of the board and files under and over it",
    function()
        for _, size in ipairs(SCREENS) do
            local layout = with_gutter(size[1], size[2])
            local r = layout:rects()
            local b, g = r.board, 15 -- a gutter of 14 on the emulator
            eq(r.ranks, { x = b.x - g, y = b.y, w = g, h = b.h })
            eq(r.ranks_right, { x = b.x + b.w, y = b.y, w = g, h = b.h })
            eq(r.files, { x = b.x, y = b.y + b.h, w = b.w, h = g })
            eq(r.files_top, { x = b.x, y = b.y - g, w = b.w, h = g })
            eq(r.board_frame, { x = b.x - g, y = b.y - g, w = b.w + 2 * g, h = b.h + 2 * g })
            eq(r.buttons.y, r.files.y + g)
            eq(r.buttons.x, r.ranks.x); eq(r.buttons.w, r.board_frame.w)
            for _, part in ipairs({ "board_frame", "buttons" }) do
                assert(contains(r.window, r[part]), part)
            end
            for _, flipped in ipairs({ false, true }) do
                local labels = layout:labels(flipped)
                eq(#labels, 32)
                local strips = { file = { r.files, r.files_top },
                    rank = { r.ranks, r.ranks_right } }
                for i, label in ipairs(labels) do
                    local sq = layout:squareRect(label.square, flipped)
                    -- Each square has its label in the near strip, then in the far one.
                    assert(contains(strips[label.kind][2 - i % 2], label.rect))
                    if label.kind == "file" then
                        eq(label.rect.x, sq.x); eq(label.rect.w, sq.w)
                    else
                        eq(label.rect.y, sq.y); eq(label.rect.h, sq.h)
                    end
                end
            end
        end
    end)

test("C7: the board keeps its size near 60 % when the gutters are added", function()
    eq(with_gutter(632, 840):squareSize(), new(632, 840):squareSize())
end)

test("C10: a tap on a gutter is the window's but not a square", function()
    local layout = with_gutter(632, 840)
    local r = layout:rects()
    eq(layout:hit(r.ranks.x + 2, r.ranks.y + 50, false), { zone = "board" })
    eq(layout:hit(r.files.x + 50, r.files.y + 2, false), { zone = "board" })
    eq(layout:hit(r.ranks_right.x + 2, r.ranks_right.y + 50, false), { zone = "board" })
    eq(layout:hit(r.files_top.x + 50, r.files_top.y + 2, false), { zone = "board" })
    for square = 1, 64 do
        local x, y = center(layout:squareRect(square, true))
        eq(layout:hit(x, y, true), { zone = "board", square = square })
    end
    local w = r.window
    for y = w.y, w.y + w.h - 1, 3 do
        for x = w.x, w.x + w.w - 1, 3 do
            assert(layout:hit(x, y, false), "nothing at " .. x .. "," .. y)
        end
    end
    eq(layout:hit(w.x, w.y + w.h - 1, false), { zone = "button", button = "peek" })
end)

test("H04 C1: a drag from anywhere on the window but the move button is the window's and does "
    .. "not move it", function()
    local layout = with_gutter(632, 840)
    local r = layout:rects()
    local move, more = layout:buttonRect("move"), layout:buttonRect("more")
    local points = {
        { center(layout:buttonRect("fork")) }, { center(layout:buttonRect("flip")) },
        { r.window.x, r.window.y }, { r.ranks.x + 2, r.ranks.y + 50 },
        { r.files.x + 50, r.files.y + 2 }, { move.x + move.w, move.y + 2 },
        { more.x + more.w, more.y + 2 },
    }
    for i, p in ipairs(points) do
        eq(layout:startDrag(p[1], p[2], false), true, "point " .. i)
        eq(layout:dragRect(p[1] - 10, p[2] - 20), nil, "point " .. i)
        eq(layout:endDrag(p[1] - 10, p[2] - 20), false, "point " .. i)
        eq(layout:rects().window, r.window, "point " .. i)
    end
end)

-- H07: where the turn is shown --------------------------------------------------------------

test("H07 C8: the corner where the coordinate strips meet is left for whose turn it is",
    function()
        for _, size in ipairs(SCREENS) do
            local r = with_gutter(size[1], size[2]):rects()
            eq(r.status, { x = r.ranks.x, y = r.files.y, w = r.ranks.w, h = r.files.h })
            assert(contains(r.window, r.status))
        end
        eq(new(632, 840):rects().status, nil)
    end)

-- H05: resizing the window --------------------------------------------------------------------

local function tap_button(layout, id)
    return layout:hit(center(layout:buttonRect(id)))
end

local STEP = 6 -- SIZES.size_step on the emulator

test("the more button shows the buttons used less often: back, size, reset, cut, split, QR, dark"
    .. " and close at the right (E01)", function()
        local layout = new(632, 840)
        eq(tap_button(layout, "more"), { zone = "button", button = "more", opens = "more" })
        layout:showRow("more")
        eq(ids_of(layout), { "back", "size", "reset", "cut", "split", "qr", "dark", "close" })
        eq(tap_button(layout, "back"), { zone = "button", button = "back", opens = "main" })
        eq(tap_button(layout, "reset"), { zone = "button", button = "reset" })
        eq(tap_button(layout, "close"), { zone = "button", button = "close" })
        local row, close = layout:rects().buttons, layout:buttonRect("close")
        eq(close.x + close.w, row.x + row.w)
    end)

test("H05 C1: the size button, in the more row, shows the size row: back, smaller and bigger",
    function()
        local layout = new(632, 840)
        eq(layout:shownRow(), "main")
        layout:showRow("more")
        eq(tap_button(layout, "size"), { zone = "button", button = "size", opens = "size" })
        layout:showRow("size")
        eq(ids_of(layout), { "back", "smaller", "bigger" })
        eq(layout:buttonRect("back").x, layout:rects().buttons.x)
        eq(tap_button(layout, "back"), { zone = "button", button = "back", opens = "main" })
        eq(tap_button(layout, "bigger"), { zone = "button", button = "bigger" })
        layout:showRow("main")
        eq(ids_of(layout), MAIN_ROW)
    end)

test("H05 C2: only the buttons that show a row open one, and back always opens the main row",
    function()
        eq(Layout.rowOpenedBy("size"), "size")
        eq(Layout.rowOpenedBy("edit"), "edit")
        eq(Layout.rowOpenedBy("more"), "more")
        eq(Layout.rowOpenedBy("back"), "main")
        for _, id in ipairs({ "move", "flip", "close", "smaller", "bigger", "nothing" }) do
            eq(Layout.rowOpenedBy(id), nil, id)
        end
        assert(not pcall(Layout.showRow, new(632, 840), "nothing"), "an unknown row was shown")
    end)

test("H05 C3: each step changes the side of the squares by the size step, and the corner stays",
    function()
        local layout = new(632, 840)
        layout:moveTo(100, 100)
        local square = layout:squareSize()
        eq(layout:resize(-1), true)
        eq(layout:squareSize(), square - STEP)
        eq(layout:resize(1), true)
        eq(layout:resize(1), true)
        eq(layout:squareSize(), square + STEP)
        eq(layout:rects().window.x, 100); eq(layout:rects().window.y, 100)
    end)

test("H05 C4: the board stays square and the row keeps its height", function()
    local layout = new(632, 840)
    local row_h = layout:rects().buttons.h
    for _, steps in ipairs({ -1, -1, 1, 1, 1 }) do
        layout:resize(steps)
        local r = layout:rects()
        eq(r.board.w, r.board.h)
        eq(r.board.w, 8 * layout:squareSize())
        eq(r.buttons.h, row_h)
    end
end)

test("H05 C5: the board goes from squares of the minimum size to the biggest that fits", function()
    for _, size in ipairs(SCREENS) do
        local layout = smallest(new(size[1], size[2]))
        eq(layout:squareSize(), layout.px.min_square)
        eq(layout:canResize(-1), false)
        biggest(layout)
        local screen = { x = 0, y = 0, w = size[1], h = size[2] }
        if size[1] >= 300 and size[2] >= 300 then
            assert(contains(screen, layout:rects().window), "the biggest does not fit")
        end
        eq(layout:squareSize(), layout:maxSquare())
        eq(layout:canResize(1), false)
    end
end)

test("H05 C5: the biggest board leaves the margin on its tighter side and no room for more",
    function()
        local layout = new(632, 840)
        biggest(layout)
        local w = layout:rects().window
        assert(632 - w.w >= 2 * MARGIN, "no margin")
        assert(632 - w.w - 8 < 2 * MARGIN, "room for a square one pixel bigger")
    end)

test("H05 C5: at a limit its button is disabled, and a tap on it is the row's, not the button's",
    function()
        local layout = smallest(new(632, 840))
        layout:showRow("size")
        eq(layout:isEnabled("smaller"), false)
        eq(layout:isEnabled("bigger"), true)
        eq(layout:button("smaller"), { id = "smaller", enabled = false,
            rect = layout:buttonRect("smaller") })
        eq(layout:button("smaller"), layout:buttons()[2])
        eq(layout:button("move"), nil)
        eq(tap_button(layout, "smaller"), { zone = "button" })
        eq(layout:resize(-1), false)
        biggest(layout)
        eq(layout:isEnabled("smaller"), true)
        eq(layout:isEnabled("bigger"), false)
        eq(tap_button(layout, "bigger"), { zone = "button" })
        eq(layout:isEnabled("back"), true)
    end)

test("H05 C6: grown against an edge, the window moves back inside the screen", function()
    local layout = new(632, 840)
    layout:moveTo(632, 840)
    local before = layout:rects().window
    eq(before.x + before.w, 632 - MARGIN)
    layout:resize(1)
    local after = layout:rects().window
    eq(after.x + after.w, 632 - MARGIN)
    eq(after.y + after.h, 840 - MARGIN)
    eq(after.x, before.x - 8 * STEP)
end)

test("H05 C6: the region to repaint after a resize covers the window before and after", function()
    local layout = new(632, 840)
    local before = layout:rects()
    layout:resize(-1)
    eq(layout:dirtyRect(before), before.window)
    before = layout:rects()
    layout:resize(1)
    eq(layout:dirtyRect(before), layout:rects().window)
end)

-- This criterion changed on 15 November 2026: when a row has no room for its buttons at
-- MIN_TOUCH they are narrowed, instead of going to two rows.
test("H05 C7: at the minimum size the buttons of every row fit and are apart, narrowed if need be",
    function()
        for _, layout in ipairs(smallest_with_theme_sizes()) do
            for _, row in ipairs({ "main", "size", "edit" }) do
                layout:showRow(row)
                assert_buttons_fit(layout, Layout.scaleFor(layout.screen_w, layout.screen_h))
                assert_apart(layout:buttons())
            end
        end
    end)

test("H05 C8: closing and opening the window shows the main row again", function()
    local layout = new(632, 840)
    layout:showRow("size")
    layout:setOpen(false)
    layout:setOpen(true)
    eq(layout:shownRow(), "main")
end)

test("H05: the same screen keeps the size, and a new one gives the default size", function()
    local layout = new(632, 840)
    layout:resize(-1)
    local square = layout:squareSize()
    layout:setScreen(632, 840)
    eq(layout:squareSize(), square)
    layout:setScreen(840, 632)
    eq(layout:squareSize(), new(840, 632):squareSize())
end)

-- The color and the six pieces of the edit row.
local EDIT_UPPER = { "color", "king", "queen", "rook", "bishop", "knight", "pawn" }

test("Edit: the edit button shows the edit row: back, clear and the eraser", function()
    local layout = new(632, 840)
    eq(tap_button(layout, "edit"), { zone = "button", button = "edit", opens = "edit" })
    layout:showRow("edit")
    local ids = ids_of(layout)
    eq({ unpack(ids, 1, 3) }, { "back", "clear", "erase" })
    eq(tap_button(layout, "back"), { zone = "button", button = "back", opens = "main" })
end)

test("Edit: without a strip of moves, the color and the pieces go after the others", function()
    local layout = new(632, 840)
    layout:showRow("edit")
    eq(ids_of(layout), { "back", "clear", "erase", unpack(EDIT_UPPER) })
end)

-- H16: the strip with the last moves --------------------------------------------------------

local NOTATION = { gutter = 14, notation = 26 }

test("H16 C1: the strip of moves goes between the board and the buttons, as wide as the row",
    function()
        for _, size in ipairs(SCREENS) do
            local r = with_sizes(size[1], size[2], NOTATION):rects()
            local n = r.notation
            eq(n.y, r.files.y + r.files.h)
            eq(n.y + n.h, r.buttons.y)
            eq(n.h, 27) -- a strip of 26 on the emulator
            eq({ n.x, n.w }, { r.buttons.x, r.buttons.w })
            assert(contains(r.window, n))
        end
        eq(with_gutter(632, 840):rects().notation, nil)
    end)

test("H16 C1: the strip makes the window taller, and the biggest board still fits", function()
    local plain, strip = with_gutter(632, 840), with_sizes(632, 840, NOTATION)
    eq(strip:squareSize(), plain:squareSize())
    eq(strip:rects().window.h, plain:rects().window.h + 27)
    biggest(strip)
    assert(contains({ x = 0, y = 0, w = 632, h = 840 }, strip:rects().window), "off the screen")
    assert(strip:squareSize() <= biggest(plain):squareSize())
end)

test("H16 C7: at the minimum size the strip covers neither the board nor the buttons",
    function()
        for _, layout in ipairs(smallest_with_theme_sizes()) do
            local r = layout:rects()
            assert(r.notation, "no strip")
            assert(not overlap(r.notation, r.board) and not overlap(r.notation, r.files))
            for _, button in ipairs(layout:buttons()) do
                assert(not overlap(r.notation, button.rect), button.id)
            end
        end
    end)

test("H16: a tap on the strip is the window's and does nothing", function()
    local layout = with_sizes(632, 840, NOTATION)
    eq(layout:hit(center(layout:rects().notation)), { zone = "notation" })
end)

-- Decided on 16 November 2026: the color and the pieces go up, in the place of the strip of moves,
-- so they are not so narrow with a small board.
-- The edit row with a strip of moves and buttons of 39, and the board at its biggest or smallest.
local NOTATION_39 = { gutter = 14, notation = 26, button = 39, spacing = 8 }

local function edit_row(steps)
    local layout = with_sizes(632, 840, NOTATION_39)
    layout:resize(steps)
    layout:showRow("edit")
    return layout
end

test("Edit: when all its buttons fit under the board at their width, they go in one row and the "
    .. "window has no strip of moves", function()
    local layout = edit_row(100)
    local main_h = with_sizes(632, 840, NOTATION_39)
    main_h:resize(100)
    local r = layout:rects()
    eq(layout:isOneRow(), true); eq(r.notation, nil)
    eq(ids_of(layout), { "back", "clear", "erase", unpack(EDIT_UPPER) })
    for _, button in ipairs(layout:buttons()) do
        eq(button.rect.w, 41, button.id) -- 39 on the emulator
        assert(contains(r.buttons, button.rect), button.id)
    end
    -- A strip of 26 and a gap of 8 on the emulator.
    eq(r.buttons.y, r.board_frame.y + r.board_frame.h + 8)
    eq(r.window.h, main_h:rects().window.h - 27 + 8)
    eq(layout:hit(r.buttons.x + 2, r.buttons.y - 2, false), { zone = "board" })
end)

test("Edit: when they do not fit, the color and the pieces stay in the place of the strip",
    function()
        local layout = edit_row(-100)
        eq(layout:isOneRow(), false)
        eq(#buttons_in(layout, layout:rects().notation), #EDIT_UPPER)
    end)

test("Edit: showing the row says whether the window changed size and grew, and leaving it keeps "
    .. "the window on the screen", function()
    local layout = with_sizes(632, 840, NOTATION_39)
    layout:resize(100)
    eq({ layout:showRow("edit") }, { true, false })
    layout:moveTo(0, 10000)
    local bottom = layout:rects().window.y + layout:rects().window.h
    eq({ layout:showRow("main") }, { true, true })
    eq(layout:rects().window.y + layout:rects().window.h, bottom)
    eq({ layout:showRow("size") }, { false, false })
    eq({ edit_row(-100):showRow("main") }, { false, false })
end)

test("Edit: the color and the pieces are marked upper, and only those, wherever they go",
    function()
        local upper = {}
        for _, id in ipairs(EDIT_UPPER) do upper[id] = true end
        for _, layout in ipairs({ edit_row(100), edit_row(-100), new(632, 840) }) do
            layout:showRow("edit")
            for _, button in ipairs(layout:buttons()) do
                eq(button.upper, upper[button.id], button.id)
            end
        end
    end)

test("Edit, H16: the color and the six pieces take the place of the strip of moves", function()
    local layout = with_sizes(632, 840, NOTATION)
    layout:showRow("edit")
    eq(#layout:buttons(), 10)
    local strip = layout:rects().notation
    eq(#buttons_in(layout, strip), #EDIT_UPPER)
    for i, id in ipairs(EDIT_UPPER) do
        local rect = layout:buttonRect(id)
        assert(contains(strip, rect), id)
        eq(rect.x, strip.x + (i - 1) * rect.w)
        eq(tap_button(layout, id), { zone = "button", button = id })
    end
end)

-- Kept rects -------------------------------------------------------------------------------------

-- A layout with the sizes of ui/theme.lua, open.
local function themed(size)
    local layout = Layout.new{ screen_w = size[1], screen_h = size[2],
        scale = Layout.scaleFor(size[1], size[2]), sizes = THEME_SIZES }
    layout:setOpen(true)
    return layout
end

-- Checks that each change, made in turn, gives the layout fresh rects, and that until the next
-- one the same rects come back.
local function assert_fresh_after(layout, changes)
    for _, change in ipairs(changes) do
        local before = layout:rects()
        eq(layout:rects(), before, change[1] .. ": kept before")
        change[2](layout)
        assert(layout:rects() ~= before, change[1] .. ": the rects kept before came back")
        eq(layout:rects(), layout:rects(), change[1] .. ": kept after")
    end
end

test("the rects are worked out once and kept while nothing changes, a change undone or not",
    function()
        local layout = themed({ 632, 840 })
        local rects = layout:rects()
        eq(layout:rects(), rects)
        layout:buttons(); layout:hit(rects.board.x, rects.board.y); layout:chips()
        layout:moveTo(rects.window.x, rects.window.y)
        layout:setDrawer(false)
        layout:setChips({}, 0)
        eq(layout:rects(), rects)
        layout:setSplit(true)
        local split = layout:rects()
        eq(layout:rects(), split)
        eq(layout:splitRects(), layout:splitRects())
    end)

test("floating, the rects are fresh after each kind of change", function()
    local layout = themed({ 632, 840 })
    assert_fresh_after(layout, {
        { "move", function(l) l:moveTo(0, 0) end },
        { "resize", function(l) l:resize(1) end },
        { "row", function(l) l:showRow("edit") end },
        { "chips", function(l) l:showRow("main"); l:setChips({ 30, 40 }, 2) end },
        { "current chip", function(l) l:setChips({ 30, 40 }, 1) end },
        { "screen", function(l) l:setScreen(840, 632) end },
        { "split", function(l) l:setSplit(true) end },
    })
end)

test("split, the rects are fresh after each kind of change", function()
    local layout = themed({ 632, 840 })
    layout:setSplit(true)
    assert_fresh_after(layout, {
        { "swap", function(l) l:swapSplit() end },
        { "divider", function(l) l:moveDivider(40) end },
        { "drawer", function(l) l:setDrawer(true) end },
        { "row", function(l) l:showRow("edit") end },
        { "chips", function(l) l:showRow("main"); l:setChips({ 30, 40 }, 2) end },
        { "screen", function(l) l:setScreen(840, 632) end },
        { "float", function(l) l:setSplit(false) end },
    })
end)

test("split, the rects with the strips of coordinates leave those of the split as they were",
    function()
        local layout = themed({ 632, 840 })
        layout:setSplit(true)
        local split = layout:splitRects().rects
        local rects = layout:rects()
        assert(rects ~= split and rects.files and not split.files, "the split rects changed")
        eq(rects.board, split.board)
    end)

test("the chips of the position shown are given to the layout, which says whether they changed",
    function()
        local layout = themed({ 632, 840 })
        eq(layout:setChips({}, 0), false)
        eq(layout:setChips({ 30, 40 }, 2), true)
        eq(layout:setChips({ 30, 40 }, 2), false)
        eq(layout:setChips({ 30, 40 }, 1), true)
        eq(layout:setChips({ 30, 41 }, 1), true)
        eq(layout:setChips({}, 0), true)
    end)
