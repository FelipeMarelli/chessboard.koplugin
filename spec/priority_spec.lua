-- H19: the split screen's buttons by priority (Split.priorityGrid, Split.arrange, Split.cell and
-- the drawer of model/layout.lua).
local Helper = require("helper")
local Layout = require("model/layout")
local Rects = require("rects")
local SIZES = require("model/sizes")
local Split = require("model/split")
local Splits = require("splits")
local eq, test = Helper.eq, Helper.test
local center, contains, overlap = Rects.center, Rects.contains, Rects.overlap
local ids_of = Rects.buttonIds

local PORTRAIT, LANDSCAPE = Splits.PORTRAIT, Splits.LANDSCAPE
-- The buttons of the main row split, by priority, and those that step along the line: E01 put the
-- fork button third, and cut after reset.
local PRIORITY = { "forward", "backward", "fork", "flip", "edit", "reset", "cut", "close", "float",
    "swap", "dark", "qr" }
local NAVIGATION = { "fork", "backward", "forward" }
local DOTS, BACK = "open_drawer", "close_drawer"

local split, place_divider = Splits.new, Splits.placeDivider

-- The ids of the buttons shown, row by row from the top, each row from the left.
local function grid_rows(layout)
    local rows = {}
    for i, row in ipairs(Rects.rowsOf(layout:buttons())) do
        rows[i] = {}
        for j, button in ipairs(row) do
            rows[i][j] = button.id
        end
    end
    return rows
end

-- The rows of the grid shown, closed and then with its drawer open.
local function grids(layout)
    local closed = grid_rows(layout)
    layout:setDrawer(true)
    local open = grid_rows(layout)
    layout:setDrawer(false)
    return closed, open
end

-- Buttons by priority, alone --------------------------------------------------------------------

-- Ten buttons by priority, the two arrows among them, to arrange in the grids of this part.
local TEN = { "forward", "backward", "flip", "edit", "reset", "close", "float", "swap", "dark",
    "qr" }
local ARROWS = { "backward", "forward" }

-- A grid of columns by rows of square cells of side, its bottom right corner at 300, 200, that
-- shows shown buttons of count.
local function plain_grid(columns, rows, count)
    local cells = columns * rows
    local hidden = cells < count and count - (cells - 1) or 0
    return { columns = columns, rows = rows, w = 50, h = 50, left = 300 - columns * 50,
        right = 300, bottom = 200,
        shown = hidden > 0 and cells - 1 or count, hidden = hidden,
        drawer_rows = math.ceil(hidden / columns) }
end

-- The editor's palette, to arrange in reading order.
local PALETTE = { "color", "king", "queen", "rook", "bishop", "knight", "pawn", "back", "clear",
    "erase" }

-- The buttons of an arrangement row by row from the top of the grid, each row from the left; an
-- empty row of the grid as an empty list.
local function rows_from_top(placed, grid)
    local rows = {}
    for row = grid.rows, 1, -1 do
        local line = {}
        for column = 1, grid.columns do
            for _, at in ipairs(placed.shown) do
                if at.column == column and at.row == row then
                    line[#line + 1] = at.id
                end
            end
        end
        rows[#rows + 1] = line
    end
    return rows
end

test("a palette reads from the top left, row by row, the row not full at the bottom from the left",
    function()
        local function read(columns, rows)
            local grid = plain_grid(columns, rows, #PALETTE)
            local placed = Split.arrange(grid, PALETTE, {}, Split.READING)
            eq(placed.more, nil)
            eq(placed.drawer, {})
            return rows_from_top(placed, grid)
        end
        eq(read(3, 4), { { "color", "king", "queen" }, { "rook", "bishop", "knight" },
            { "pawn", "back", "clear" }, { "erase" } })
        eq(read(4, 3), { { "color", "king", "queen", "rook" },
            { "bishop", "knight", "pawn", "back" }, { "clear", "erase" } })
        eq(read(5, 2), { { "color", "king", "queen", "rook", "bishop" },
            { "knight", "pawn", "back", "clear", "erase" } })
        -- More rows than it takes: the palette at the foot, the top row empty.
        eq(read(5, 3), { {}, { "color", "king", "queen", "rook", "bishop" },
            { "knight", "pawn", "back", "clear", "erase" } })
    end)

test("only a grid that hides none and steps along nothing is read in order", function()
    assert(not pcall(Split.arrange, plain_grid(3, 2, 10), PALETTE, {}, Split.READING),
        "a palette hid some")
    assert(not pcall(Split.arrange, plain_grid(5, 2, 10), PALETTE, { "back" }, Split.READING),
        "a palette had navigation")
end)

test("a cell of a grid by priority is counted from the bottom right, and the drawer above",
    function()
        local grid = plain_grid(3, 2, 10)
        eq(Split.cell(grid, 3, 1), { x = 250, y = 150, w = 50, h = 50 })
        eq(Split.cell(grid, 1, 2), { x = 150, y = 100, w = 50, h = 50 })
        eq(Split.cell(grid, 1, 3), { x = 150, y = 50, w = 50, h = 50 })
    end)

test("the arrows at the right end of the bottom row, the rest by priority from the bottom, and"
    .. " the dots last", function()
        local placed = Split.arrange(plain_grid(3, 2, 10), TEN, ARROWS)
        eq(placed.shown, {
            { id = "forward", column = 3, row = 1 }, { id = "backward", column = 2, row = 1 },
            { id = "flip", column = 1, row = 1 }, { id = "edit", column = 1, row = 2 },
            { id = "reset", column = 2, row = 2 } })
        eq(placed.more, { column = 3, row = 2 })
        eq(placed.drawer, {
            { id = "close", column = 1, row = 3 }, { id = "float", column = 2, row = 3 },
            { id = "swap", column = 3, row = 3 }, { id = "dark", column = 2, row = 4 },
            { id = "qr", column = 3, row = 4 } })
    end)

test("in one row the dots are the last cell left of the arrows", function()
    local placed = Split.arrange(plain_grid(5, 1, 10), TEN, ARROWS)
    eq(placed.more, { column = 3, row = 1 })
    eq(placed.shown[3], { id = "flip", column = 1, row = 1 })
end)

test("when every button fits there are no dots and no drawer", function()
    local placed = Split.arrange(plain_grid(3, 4, 10), TEN, ARROWS)
    eq(placed.more, nil)
    eq(placed.drawer, {})
    eq(#placed.shown, 10)
end)

test("one more button to step along the line goes left of the arrows", function()
    local ids = { "forward", "backward", "fork", "flip", "edit", "reset", "close" }
    local placed = Split.arrange(plain_grid(4, 2, #ids), ids, { "fork", "backward", "forward" })
    eq(placed.shown[3], { id = "fork", column = 2, row = 1 })
    eq(placed.shown[4], { id = "flip", column = 1, row = 1 })
end)

test("a grid by priority takes as many columns as fit at the comfortable size, never fewer than"
    .. " two, and cells no bigger than the most", function()
        local px = { split_cell = 60, split_button = 80, split_least = 39, notation = 26,
            spacing = 8 }
        local grid = Split.priorityGrid({ x = 0, y = 0, w = 250, h = 400 }, px, 10, 2)
        eq({ grid.columns, grid.w, grid.h }, { 4, 62, 62 })
        grid = Split.priorityGrid({ x = 0, y = 0, w = 90, h = 400 }, px, 10, 2)
        eq({ grid.columns, grid.w }, { 2, 45 })
        grid = Split.priorityGrid({ x = 0, y = 0, w = 170, h = 600 }, px, 10, 2)
        eq({ grid.columns, grid.w, grid.h }, { 2, 80, 80 })
    end)

test("a grid by priority keeps the columns it is given, its cells under the comfortable size, while"
    .. " they fit at the least", function()
        local px = { split_cell = 60, split_button = 80, split_least = 39, notation = 26,
            spacing = 8 }
        local room = { x = 0, y = 0, w = 150, h = 400 }
        eq(Split.priorityGrid(room, px, 10, 2).columns, 2)
        local kept = Split.priorityGrid(room, px, 10, 2, false, 3)
        eq({ kept.columns, kept.w, kept.h }, { 3, 50, 50 })
        -- More columns than fit at the least: as many as do, the rest in the drawer.
        kept = Split.priorityGrid({ x = 0, y = 0, w = 100, h = 400 }, px, 10, 2, false, 3)
        eq({ kept.columns, kept.w }, { 2, 50 })
        -- Fewer than fit at the comfortable size: as many as fit.
        eq(Split.priorityGrid({ x = 0, y = 0, w = 250, h = 400 }, px, 10, 2, false, 3).columns, 4)
    end)

test("a grid by priority gets smaller cells where the drawer or a line of moves would not fit",
    function()
        local px = { split_cell = 60, split_button = 80, split_least = 39, notation = 26,
            spacing = 8 }
        local grid = Split.priorityGrid({ x = 0, y = 0, w = 170, h = 400 }, px, 10, 2)
        eq({ grid.rows, grid.drawer_rows, grid.h }, { 3, 3, 66 })
        grid = Split.priorityGrid({ x = 0, y = 0, w = 600, h = 80 }, px, 10, 2)
        eq({ grid.columns, grid.rows, grid.h, grid.hidden }, { 13, 1, 46, 0 })
    end)

-- Expected grids --------------------------------------------------------------------------------

-- The grid in portrait at the default split, closed and with its drawer open.
local PORTRAIT_CLOSED = { { "flip", "edit", DOTS }, { "fork", "backward", "forward" } }
local PORTRAIT_OPEN = { { "qr" }, { "float", "swap", "dark" }, { "reset", "cut", "close" },
    { "flip", "edit", BACK }, { "fork", "backward", "forward" } }

test("at the default split, two rows of three in portrait, one row in landscape", function()
    local closed, open = grids(split(PORTRAIT))
    eq(closed, PORTRAIT_CLOSED)
    eq(open, PORTRAIT_OPEN)
    closed, open = grids(split(LANDSCAPE))
    eq(closed, { { "flip", "edit", DOTS, "fork", "backward", "forward" } })
    eq(open, { { "qr" }, { "reset", "cut", "close", "float", "swap", "dark" },
        { "flip", "edit", BACK, "fork", "backward", "forward" } })
end)

-- The board gives way to the least room beside it (Split.leastRoom): in portrait the grid keeps
-- the columns of the default split, its cells smaller; in landscape the room is wider, a row of
-- cells and a line of moves.
test("the board at its biggest: two rows of three in portrait, as at the default split, one row in"
    .. " landscape, with the dots", function()
        local closed, open = grids(place_divider(split(PORTRAIT), "biggest"))
        eq(closed, PORTRAIT_CLOSED)
        eq(open, PORTRAIT_OPEN)
        closed, open = grids(place_divider(split(LANDSCAPE), "biggest"))
        eq(closed, { { "flip", "edit", "reset", "cut", "close", "float", DOTS, "fork", "backward",
            "forward" } })
        eq(open, { { "swap", "dark", "qr" }, { "flip", "edit", "reset", "cut", "close", "float",
            BACK, "fork", "backward", "forward" } })
    end)

-- With the fork button among those that step along the line (E01), the least cells are six: in
-- portrait two rows of five, where they were one before E01.
test("the board at its smallest: two rows of five in portrait, two of four in landscape",
    function()
        local closed = grids(place_divider(split(PORTRAIT), "smallest"))
        eq(closed, { { "reset", "cut", "close", "float", DOTS },
            { "flip", "edit", "fork", "backward", "forward" } })
        closed = grids(place_divider(split(LANDSCAPE), "smallest"))
        eq(closed, { { "edit", "reset", "cut", DOTS }, { "flip", "fork", "backward", "forward" } })
    end)

test("the grid takes at most its share of the room, unless its least cells need more", function()
    -- A board a little smaller than its biggest: three columns, two rows of them in the share.
    local layout = split(PORTRAIT)
    layout:setTextLength(385)
    local r = layout:rects()
    eq({ layout:splitRects().grid.columns, layout:splitRects().grid.rows }, { 3, 2 })
    assert(r.buttons.h <= Split.GRID_SHARE * r.controls.h, "more than its share")
    layout = split(PORTRAIT)
    r = layout:rects()
    assert(r.buttons.h > Split.GRID_SHARE * r.controls.h, "the least cells fit in the share")
    eq(#layout:buttons(), 6)
end)

test("a row not full is the top one, with its buttons on the right and the hole at the top left",
    function()
        local layout = split(PORTRAIT)
        layout:setDrawer(true)
        local rows = Rects.rowsOf(layout:buttons())
        local room, top, below = layout:rects().controls, rows[1], rows[2]
        local last = top[#top].rect
        assert(#top < #below, "the top row is full")
        eq(last.x + last.w, room.x + room.w)
        eq(top[1].rect.x, below[#below - #top + 1].rect.x)
    end)

-- The drawer ------------------------------------------------------------------------------------

test("the dots open the drawer and turn into back in the same cell, which closes it", function()
    local layout = split(PORTRAIT)
    local dots = layout:buttonRect(DOTS)
    local shown = layout:buttons()
    eq(layout:hit(center(dots)), { zone = "button", button = DOTS })
    eq(layout:setDrawer(true), true)
    eq(layout:isDrawerOpen(), true)
    eq(layout:buttonRect(DOTS), nil)
    eq(layout:buttonRect(BACK), dots)
    eq(layout:hit(center(dots)), { zone = "button", button = BACK })
    for _, button in ipairs(shown) do
        if button.id ~= DOTS then
            eq(layout:buttonRect(button.id), button.rect, button.id)
        end
    end
    eq(layout:hit(center(layout:buttonRect("swap"))), { zone = "button", button = "swap" })
    eq(layout:setDrawer(true), false)
    eq(layout:setDrawer(false), true)
    eq(layout:buttonRect("swap"), nil)
end)

-- Comfortable cells as small as the least ones: every button fits in a row under the board at its
-- biggest in landscape.
local function all_in_one_row()
    local sizes = {}
    for key, value in pairs(SIZES) do
        sizes[key] = value
    end
    sizes.split_cell = SIZES.split_least
    local layout = Layout.new{ screen_w = LANDSCAPE[1], screen_h = LANDSCAPE[2],
        scale = Layout.scaleFor(LANDSCAPE[1], LANDSCAPE[2]), sizes = sizes }
    layout:setOpen(true)
    layout:setSplit(true)
    return place_divider(layout, "biggest")
end

test("with every button showing there is no drawer to open", function()
    local layout = all_in_one_row()
    eq(#layout:buttons(), #PRIORITY)
    eq(layout:setDrawer(true), false)
    eq(layout:isDrawerOpen(), false)
    eq(split(PORTRAIT):setDrawer(false), false)
end)

test("with the drawer open the moves do not show: the room above the buttons is empty", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = split(size)
        local closed = layout:rects()
        layout:setDrawer(true)
        local open = layout:rects()
        eq(open.controls, closed.controls)
        assert(open.buttons.h > closed.buttons.h, "the buttons did not grow")
        eq({ open.notation, layout:movesRoom() }, {})
        assert(contains(open.controls, open.buttons), "out of the room beside the board")
    end
end)

test("opening and closing the drawer changes only the buttons and the moves, and closing it shows"
    .. " the moves as before", function()
        local layout = split(LANDSCAPE)
        local closed = layout:rects()
        local room = layout:movesRoom()
        layout:setDrawer(true)
        local open = layout:rects()
        for key, rect in pairs(closed) do
            if key ~= "buttons" and key ~= "notation" then
                eq(open[key], rect, key)
            end
        end
        layout:setDrawer(false)
        eq(layout:rects(), closed)
        eq(layout:movesRoom(), room)
    end)

-- The drawer open, and closed by something done to the window.
local function closes_drawer(name, act)
    test(name .. " closes the drawer", function()
        local layout = split(PORTRAIT)
        layout:setDrawer(true)
        act(layout)
        eq(layout:isDrawerOpen(), false)
        assert(layout:buttonRect(DOTS), "no dots")
    end)
end

closes_drawer("closing and opening the window", function(layout)
    layout:setOpen(false)
    layout:setOpen(true)
end)
closes_drawer("moving the divider", function(layout) layout:moveDivider(-10) end)
closes_drawer("the edit row and back", function(layout)
    layout:showRow("edit")
    layout:showRow("main")
end)
closes_drawer("floating and splitting again", function(layout)
    layout:setSplit(false)
    layout:setSplit(true)
end)
closes_drawer("turning the screen", function(layout)
    layout:setScreen(840, 632)
    layout:setScreen(632, 840)
end)

test("a divider let go where it was leaves the drawer open", function()
    local layout = split(PORTRAIT)
    layout:setDrawer(true)
    eq(layout:moveDivider(0), false)
    eq(layout:isDrawerOpen(), true)
end)

test("swapping the book and the board keeps the drawer", function()
    local layout = split(PORTRAIT)
    layout:setDrawer(true)
    layout:swapSplit()
    eq(layout:isDrawerOpen(), true)
    assert(layout:buttonRect("qr"), "the drawer lost its buttons")
end)

test("the editor's buttons split are as they were: all of them, in order, in a grid", function()
    local layout = split(PORTRAIT)
    layout:showRow("edit")
    eq(ids_of(layout), PALETTE)
    eq(layout:setDrawer(true), false)
end)

-- Whether buttons, in order, read as a palette: each one right of the one before in its row, or
-- first in the row under it, at the left of the grid; every row as long as the first but the
-- bottom one, which may be shorter.
local function reads_in_order(buttons)
    local left, widths = buttons[1].rect.x, { 1 }
    for i = 2, #buttons do
        local before, rect = buttons[i - 1].rect, buttons[i].rect
        if rect.y == before.y and rect.x > before.x then
            widths[#widths] = widths[#widths] + 1
        elseif rect.y > before.y and rect.x == left then
            widths[#widths + 1] = 1
        else
            return false, buttons[i].id
        end
    end
    for i = 2, #widths - 1 do
        if widths[i] ~= widths[1] then
            return false, "row " .. i
        end
    end
    return widths[#widths] <= widths[1], "the bottom row"
end

test("a grid that hides none has rows for all its buttons, its cells from their most down",
    function()
        local px = { split_cell = 60, split_button = 80, split_least = 39, notation = 26,
            spacing = 8 }
        local room = { x = 0, y = 0, w = 180, h = 400 }
        local some = Split.priorityGrid(room, px, 10, 0)
        eq({ some.columns, some.rows, some.w, some.shown, some.hidden }, { 3, 2, 60, 5, 5 })
        local all = Split.priorityGrid(room, px, 10, 0, true)
        eq({ all.columns, all.rows, all.w, all.h, all.shown, all.hidden, all.drawer_rows },
            { 2, 5, 80, 73, 10, 0, 0 })
        eq({ all.left, all.right }, { 20, 180 })
    end)

test("wherever the divider is, on any screen and either way round, the editor's buttons split all"
    .. " show, apart, inside the room beside the board, no smaller than the least", function()
        Splits.sweep(function(layout, where)
            local buttons = layout:buttons()
            eq(#buttons, 10, where)
            local room = layout:rects().controls
            for i, button in ipairs(buttons) do
                local rect = button.rect
                assert(contains(room, rect), where .. button.id .. " out of the room")
                assert(math.min(rect.w, rect.h) >= layout.px.split_least,
                    where .. button.id .. " small")
                for j = i + 1, #buttons do
                    assert(not overlap(rect, buttons[j].rect), where .. button.id)
                end
            end
            local ok, out_of_order = reads_in_order(buttons)
            assert(ok, where .. tostring(out_of_order) .. " out of reading order")
        end, function(layout) layout:showRow("edit") end)
    end)

-- Any room ----------------------------------------------------------------------------------------

-- Every id once in a list, and nothing else.
local function same_set(list, ids)
    local count = {}
    for _, id in ipairs(list) do
        count[id] = (count[id] or 0) + 1
    end
    for _, id in ipairs(ids) do
        if count[id] ~= 1 then
            return false
        end
        count[id] = nil
    end
    return next(count) == nil
end

local function assert_apart_and_inside(buttons, room, least, where)
    for i, button in ipairs(buttons) do
        local rect = button.rect
        assert(rect.w >= least and rect.h >= least, where .. button.id .. " too small")
        assert(contains(room, rect), where .. button.id .. " out of the room")
        for j = i + 1, #buttons do
            local other = buttons[j]
            assert(not overlap(rect, other.rect), where .. button.id .. " on " .. other.id)
        end
    end
end

-- The buttons shown read as one block at the foot of the room beside the board, lined up with
-- the board: rows one on another with no gap, every one ending at the right of the room, every
-- one but the top starting where the bottom one does, at the left of the room unless the cells are
-- at their most; and the moves the gap above it.
local function assert_block(layout, where)
    local r, px = layout:rects(), layout.px
    local rows = Rects.rowsOf(layout:buttons())
    local bottom = rows[#rows]
    local left = bottom[1].rect.x
    assert(left == r.controls.x or bottom[1].rect.w == px.split_button, where .. "not at the left")
    for i, row in ipairs(rows) do
        local first, last = row[1].rect, row[#row].rect
        eq(last.x + last.w, r.controls.x + r.controls.w, where .. "row " .. i .. " right")
        assert(i == 1 or first.x == left, where .. "row " .. i .. " not full")
        eq(first.y + first.h, i == #rows and r.controls.y + r.controls.h or rows[i + 1][1].rect.y,
            where .. "row " .. i .. " bottom")
    end
    eq(rows[1][1].rect.y, r.buttons.y, where .. "the top of the buttons")
    if r.notation then
        eq(r.notation.y + r.notation.h + px.spacing, r.buttons.y, where .. "the gap of the moves")
    end
end

-- The room beside the board is as long as the board with its coordinates, along the split.
local function assert_lined_up(layout, where)
    local r = layout:rects()
    local a, len = "y", "h"
    if layout:splitAxis() == "x" then
        a, len = "x", "w"
    end
    eq({ r.controls[a], r.controls[len] }, { r.board_frame[a], r.board_frame[len] },
        where .. "the room beside the board")
end

-- The arrows at the right end of the bottom row, backward left of forward; the dots, when there
-- are, on the top row, right of every other button on it but the arrows.
local function assert_places(layout, where)
    local buttons = layout:buttons()
    local rows = Rects.rowsOf(buttons)
    local bottom = rows[#rows]
    local forward, backward = layout:button("forward").rect, layout:button("backward").rect
    eq(bottom[#bottom].rect, forward, where .. "forward not at the right of the bottom row")
    eq(bottom[#bottom - 1].rect, backward, where .. "backward not left of forward")
    local fork = layout:button("fork").rect
    if #bottom > 2 then
        eq(bottom[#bottom - 2].rect, fork, where .. "fork not left of backward")
    else
        local above = rows[#rows - 1]
        eq(above[#above].rect, fork, where .. "fork not at the right of the row above the arrows")
    end
    local dots = layout:button(DOTS)
    if not dots then
        return
    end
    local steps = {}
    for _, id in ipairs(NAVIGATION) do
        steps[id] = true
    end
    for _, button in ipairs(buttons) do
        local r = button.rect
        assert(r.y >= dots.rect.y, where .. button.id .. " above the dots")
        assert(r.y > dots.rect.y or r.x <= dots.rect.x or steps[button.id],
            where .. button.id .. " right of the dots")
    end
end

-- The invariants of a split layout wherever its divider is (criterion 10).
local function assert_any_room(layout, where)
    local least = Layout.px(SIZES.split_least, Layout.scaleFor(layout.screen_w, layout.screen_h))
    local r = layout:rects()
    assert(r.notation and r.notation.h >= layout.px.notation, where .. "no line of moves")
    assert(not overlap(r.notation, r.buttons), where .. "moves on the buttons")
    assert(not overlap(r.controls, r.board_frame), where .. "the room on the board")
    for _, id in ipairs(NAVIGATION) do
        assert(layout:button(id), where .. id .. " hidden")
    end
    assert_places(layout, where)
    assert_block(layout, where)
    assert_lined_up(layout, where)
    local shown = ids_of(layout)
    assert_apart_and_inside(layout:buttons(), r.controls, least, where)
    if not layout:setDrawer(true) then
        assert(same_set(shown, PRIORITY), where .. "not every button: " .. table.concat(shown, " "))
        return
    end
    local open = ids_of(layout)
    eq(table.remove(open, #shown), BACK, where .. "back in place of the dots")
    assert(same_set(open, PRIORITY),
        where .. "not every button in the grid or the drawer: " .. table.concat(open, " "))
    r = layout:rects()
    assert_apart_and_inside(layout:buttons(), r.controls, least, where .. "drawer ")
    assert_block(layout, where .. "drawer ")
    eq({ r.notation, r.chips, layout:movesRoom() }, {}, where .. "moves with the drawer open")
    assert(contains(r.controls, r.buttons), where .. "the drawer out of the room")
    assert(not overlap(r.buttons, r.board_frame), where .. "the drawer on the board")
    layout:setDrawer(false)
end

test("wherever the divider is, on any screen and either way round, the grid keeps its rules",
    function()
        Splits.sweep(assert_any_room)
    end)

-- The grid of a row at the default split on a screen, kept by the screen and the row.
local default_grids = {}
local function default_grid(layout)
    local key = layout.screen_w .. "x" .. layout.screen_h .. " " .. layout:shownRow()
    if not default_grids[key] then
        local fresh = split({ layout.screen_w, layout.screen_h })
        fresh:showRow(layout:shownRow())
        default_grids[key] = fresh:splitRects().grid
    end
    return default_grids[key]
end

-- In portrait the grid keeps the columns of the default split. In landscape the least room is a
-- row of cells and a line of moves; the drawer, open, needs a row of its own over the grid where
-- the line was, so the cells are as high as half the room.
test("the sweep reaches the least room beside the board, where the cells keep the columns of the"
    .. " default split in portrait, and in landscape are as big as the grid and its drawer fit",
    function()
        for _, size in ipairs(Splits.SWEEP) do
            local layout = place_divider(split(size), "biggest")
            local r, axis = layout:rects(), layout:splitAxis()
            local across = axis == "y" and r.controls.w or r.controls.h
            local least = layout.px.least_room[axis]
            local where = size[1] .. "x" .. size[2] .. ": "
            assert(across >= least and across < least + 8, where .. "room " .. across
                .. ", least " .. least)
            local grid = layout:splitRects().grid
            local rows = grid.rows + grid.drawer_rows
            if axis == "y" then
                eq(grid.columns, default_grid(layout).columns, where .. "columns")
            end
            for _, button in ipairs(layout:buttons()) do
                local side = math.min(button.rect.w, button.rect.h)
                assert(side >= layout.px.split_least, where .. button.id .. " too small")
                assert(axis == "y" or rows * (button.rect.h + 1) > across, where .. button.id
                    .. " could be bigger")
            end
            assert(rows * grid.h <= r.controls.h, where .. "the drawer does not fit")
        end
    end)

-- The grid of the row shown never has fewer columns, nor shows fewer buttons, than at the default
-- split while the board is bigger.
local function assert_keeps_columns(layout, where)
    local default_text = Split.textLength(layout.screen_w, layout.screen_h, layout.px,
        Split.TEXT_SHARE)
    if layout:textLength() >= default_text then
        return
    end
    local grid, default = layout:splitRects().grid, default_grid(layout)
    assert(grid.columns >= default.columns, where .. "fewer columns: " .. grid.columns)
    assert(grid.shown >= default.shown, where .. "fewer buttons: " .. grid.shown)
end

test("wherever the divider is, on any screen and either way round, a board bigger than at the"
    .. " default split leaves the grid its columns there, the main row's and the editor's",
    function()
        Splits.sweep(assert_keeps_columns)
        Splits.sweep(assert_keeps_columns, function(layout) layout:showRow("edit") end)
    end)
