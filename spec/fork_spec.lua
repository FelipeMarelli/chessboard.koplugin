-- E01: where the chips of a fork go, floating and split, and which chip a tap hits
-- (Layout:setChips, Layout:chips and the chips of model/split.lua).
local Helper = require("helper")
local Layout = require("model/layout")
local Rects = require("rects")
local SIZES = require("model/sizes")
local Split = require("model/split")
local Splits = require("splits")
local eq, test = Helper.eq, Helper.test
local center, contains, overlap = Rects.center, Rects.contains, Rects.overlap

local PORTRAIT, LANDSCAPE = Splits.PORTRAIT, Splits.LANDSCAPE

-- The x of every edge between the columns of the grid of buttons of a split layout, its left and
-- right edges too, as a set.
local function column_edges(layout)
    local grid = layout:splitRects().grid
    local edges = { [grid.left] = true }
    for column = 1, grid.columns do
        local cell = Split.cell(grid, column, 1)
        edges[cell.x + cell.w] = true
    end
    return edges
end

-- Every chip shown starts and ends on an edge of the columns of the grid.
local function assert_on_columns(layout, where)
    local edges = column_edges(layout)
    for _, chip in ipairs(layout:chips()) do
        local rect = chip.rect
        assert(edges[rect.x] and edges[rect.x + rect.w],
            (where or "") .. "chip " .. chip.index .. " off the columns of the grid")
    end
end

-- Gives a layout count chips whose texts are width pixels wide, the one of current (the last one
-- when nil) that of the current line.
local function forked(layout, count, width, current)
    local widths = {}
    for i = 1, count do
        widths[i] = width
    end
    layout:setChips(widths, current or count)
    return layout
end

local function floating(size)
    local layout = Layout.new{ screen_w = size[1], screen_h = size[2],
        scale = Layout.scaleFor(size[1], size[2]), sizes = SIZES }
    layout:setOpen(true)
    return layout
end

-- The numbers of the chips shown, in order.
local function indexes(layout)
    local list = {}
    for i, chip in ipairs(layout:chips()) do
        list[i] = chip.index
    end
    return list
end

-- A tap in the middle of each chip hits it.
local function assert_hits(layout, where)
    for _, chip in ipairs(layout:chips()) do
        eq(layout:hit(center(chip.rect)), { zone = "chip", chip = chip.index },
            (where or "") .. "chip " .. chip.index)
    end
end

-- Floating ----------------------------------------------------------------------------------------

test("off a fork there are no chips, and the strip of moves is there", function()
    local layout = floating(PORTRAIT)
    eq(layout:chips(), {})
    eq(layout:rects().chips, nil)
    assert(layout:rects().notation, "no strip")
end)

test("floating, the chips take the place of the strip, in one row of chips as wide", function()
    local layout = floating(PORTRAIT)
    local strip = layout:rects().notation
    forked(layout, 3, 50)
    local r = layout:rects()
    eq(r.notation, nil)
    eq(r.chips, strip)
    local chips = layout:chips()
    eq(indexes(layout), { 1, 2, 3 })
    eq(chips[1].rect.x, strip.x)
    eq(chips[3].rect.x + chips[3].rect.w, strip.x + strip.w)
    for _, chip in ipairs(chips) do
        eq({ chip.rect.y, chip.rect.h }, { strip.y, strip.h })
        assert(math.abs(chip.rect.w - chips[1].rect.w) <= 1, "chips not as wide")
    end
    assert_hits(layout)
end)

test("floating, chips that do not fit are left out, never the one of the current line", function()
    local layout = forked(floating(PORTRAIT), 12, 80, 9)
    local shown = indexes(layout)
    assert(#shown < 12, "they all fit")
    eq(shown[#shown], 9)
    for i = 2, #shown do
        eq(shown[i], shown[i - 1] + 1)
    end
    eq(indexes(forked(floating(PORTRAIT), 12, 80, 1))[1], 1)
end)

test("floating, the chips leave the strip to the editor's pieces", function()
    local layout = forked(floating(PORTRAIT), 2, 50)
    layout:showRow("edit")
    eq(layout:chips(), {})
    eq(layout:rects().chips, nil)
end)

-- Split -------------------------------------------------------------------------------------------

local function split(size, count, width, where)
    return forked(Splits.placeDivider(Splits.new(size), where), count, width)
end

test("split, the chips are rows between the moves and the buttons, as high as a button", function()
    local layout = split(PORTRAIT, 3, 50)
    local r, px = layout:rects(), layout.px
    local block = r.chips
    eq(block.y + block.h + px.spacing, r.buttons.y)
    eq(r.notation.y + r.notation.h + px.spacing, block.y)
    eq(#layout:chips(), 3)
    for _, chip in ipairs(layout:chips()) do
        eq(chip.rect.h, px.chip)
    end
    assert_hits(layout)
end)

test("split, the chips have the edges of the grid of buttons", function()
    for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
        local layout = split(size, 2, 50)
        local r, rows = layout:rects(), Rects.rowsOf(layout:buttons())
        local bottom = rows[#rows]
        eq(r.chips.x, bottom[1].rect.x)
        eq(r.chips.x + r.chips.w, bottom[#bottom].rect.x + bottom[#bottom].rect.w)
    end
end)

test("split, each chip spans the fewest columns of the grid that hold the widest, from the left",
    function()
        for _, case in ipairs({ { LANDSCAPE, "smallest" }, { LANDSCAPE }, { PORTRAIT } }) do
            local layout = split(case[1], 5, 50, case[2])
            local grid = layout:splitRects().grid
            local chips = layout:chips()
            assert_on_columns(layout)
            eq(chips[1].rect.x, grid.left)
            assert(chips[1].rect.w >= 50 + 2 * layout.px.chip_pad, "chip too narrow")
            assert(chips[1].rect.w < 2 * (50 + 2 * layout.px.chip_pad) or grid.columns == 1,
                "chip wider than it needs")
        end
    end)

test("split, a chip wider than the grid takes the whole of it", function()
    local layout = split(PORTRAIT, 2, 400)
    local grid = layout:splitRects().grid
    for _, chip in ipairs(layout:chips()) do
        eq({ chip.rect.x, chip.rect.x + chip.rect.w }, { grid.left, grid.right })
    end
end)

test("split, the moves give up their room on a fork and take it back off it", function()
    local layout = Splits.new(PORTRAIT)
    local before = layout:rects().notation
    forked(layout, 2, 50)
    assert(layout:rects().notation.h < before.h, "the moves kept their room")
    forked(layout, 0, 50)
    eq(layout:rects().notation, before)
end)

test("split, chips that need more rows than fit wrap, as many as fit", function()
    local layout = split(PORTRAIT, 3, 150)
    eq(#Rects.rowsOf(layout:chips()), 3)
    layout = split(LANDSCAPE, 12, 150, "biggest")
    assert(#layout:chips() < 12, "they all fit")
    eq(layout:chips()[#layout:chips()].index, 12)
end)

-- The least room under the board has a row of buttons and a line of moves: on a fork, a row of
-- chips as high as a button, and no room left for a line of moves over it.
test("split, under the biggest board in landscape the chips take the place of the moves", function()
    local layout = split(LANDSCAPE, 3, 50, "biggest")
    local r, px = layout:rects(), layout.px
    eq(r.notation, nil)
    eq(r.chips.h, px.chip)
    assert(r.chips.y - r.controls.y < px.notation + px.spacing, "a line of moves fits over them")
    assert_hits(layout)
end)

test("split, with the drawer open the chips do not show, and closing it shows them as before",
    function()
        for _, size in ipairs({ PORTRAIT, LANDSCAPE }) do
            local layout = split(size, 3, 50)
            local before = layout:chips()
            eq(layout:setDrawer(true), true)
            eq({ layout:chips(), layout:rects().chips }, { {} })
            layout:setDrawer(false)
            eq(layout:chips(), before)
        end
    end)

-- Any room ----------------------------------------------------------------------------------------

-- Every chip shown inside the room beside the board and the edges of the grid, at least a line of
-- moves high and no higher than a button, apart from the others, the buttons, the moves and the
-- board; the chips of a row as wide, but for a pixel; the block of them a gap above the buttons
-- and under the moves; and a tap on each one hits it.
local function assert_chips(layout, where)
    local r, px = layout:rects(), layout.px
    local chips, block = layout:chips(), r.chips
    if #chips == 0 then
        return
    end
    eq(block.y + block.h + px.spacing, r.buttons.y, where .. "the gap under the chips")
    if r.notation then
        eq(r.notation.y + r.notation.h + px.spacing, block.y, where .. "the gap over the chips")
    end
    for i, chip in ipairs(chips) do
        local rect = chip.rect
        assert(contains(block, rect) and contains(r.controls, rect), where .. "chip out of room")
        assert(rect.h >= px.notation and rect.h <= px.chip, where .. "chip " .. rect.h .. " high")
        assert(not overlap(rect, r.board_frame), where .. "chip on the board")
        assert(not (r.notation and overlap(rect, r.notation)), where .. "chip on the moves")
        for _, button in ipairs(layout:buttons()) do
            assert(not overlap(rect, button.rect), where .. "chip on " .. button.id)
        end
        for j = i + 1, #chips do
            assert(not overlap(rect, chips[j].rect), where .. "chips on each other")
        end
    end
    assert_on_columns(layout, where)
    for _, row in ipairs(Rects.rowsOf(chips)) do
        for _, chip in ipairs(row) do
            assert(math.abs(chip.rect.w - row[1].rect.w) <= 1, where .. "chips not as wide")
        end
    end
    assert_hits(layout, where)
end

-- The chips of a fork wherever the divider is, closed (the current one always shows), and none
-- with the drawer open.
local function assert_fork(layout, where)
    local shown = {}
    for _, index in ipairs(indexes(layout)) do
        shown[index] = true
    end
    local current = layout.fork.current
    assert(shown[current], where .. "the current chip is not shown")
    assert_chips(layout, where)
    if layout:setDrawer(true) then
        eq(layout:chips(), {}, where .. "chips with the drawer open")
        layout:setDrawer(false)
    end
end

for _, case in ipairs({ { 3, 90 }, { 8, 60 } }) do
    test(string.format("wherever the divider is, on any screen and either way round, %d chips"
        .. " keep their rules", case[1]), function()
        Splits.sweep(assert_fork, function(layout) forked(layout, case[1], case[2]) end)
    end)
end

-- The left and right edges of a rect.
local function sides(rect)
    return { rect.x, rect.x + rect.w }
end

-- The moves and the block of the chips, those there are, as wide as the grid of buttons under
-- them: from the left of its first column to the right of its last one, the cells of whose bottom
-- row are the ends of the room of the moves.
local function assert_as_wide_as_grid(layout, where)
    local r, grid = layout:rects(), layout:splitRects().grid
    local first, last = Split.cell(grid, 1, 1), Split.cell(grid, grid.columns, 1)
    local edges = { first.x, sides(last)[2] }
    for _, part in ipairs({ "notation", "chips" }) do
        if r[part] then
            eq(sides(r[part]), edges, where .. part)
        end
    end
    if r.notation then
        eq(layout:movesRoom().ends, { first, last }, where .. "the ends of the moves")
    end
end

test("wherever the divider is, on any screen and either way round, the moves and the chips are as"
    .. " wide as the grid of buttons, the editor's too, its cells at their most", function()
        Splits.sweep(assert_as_wide_as_grid, function(layout) forked(layout, 3, 90) end)
        Splits.sweep(assert_as_wide_as_grid, function(layout) layout:showRow("edit") end)
    end)

test("floating, the room of the moves has no ends to line up with", function()
    local room = floating(PORTRAIT):movesRoom()
    assert(room, "no room of the moves")
    eq(room.ends, nil)
end)
