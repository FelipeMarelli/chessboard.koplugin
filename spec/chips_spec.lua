-- E01: which chips of a fork show and where each one goes (model/chips.lua).
local Chips = require("model/chips")
local Helper = require("helper")
local eq, test = Helper.eq, Helper.test

-- count chips, each width wide.
local function widths(count, width)
    local list = {}
    for i = 1, count do
        list[i] = width
    end
    return list
end

test("all the chips in one row when they fit, each as wide as the widest needs", function()
    eq(Chips.fit({ 40, 60, 50 }, 200, 1, 1), { columns = 3, rows = 1, first = 1, last = 3 })
end)

test("more rows when they do not fit in one, as even as can be, the top ones full", function()
    eq(Chips.fit(widths(5, 50), 200, 3, 1), { columns = 3, rows = 2, first = 1, last = 5 })
    eq(Chips.fit(widths(4, 50), 160, 3, 1), { columns = 2, rows = 2, first = 1, last = 4 })
    eq(Chips.fit(widths(3, 50), 100, 3, 1), { columns = 2, rows = 2, first = 1, last = 3 })
end)

test("one chip per row when even one is wider than the room", function()
    eq(Chips.fit(widths(2, 90), 60, 3, 1), { columns = 1, rows = 2, first = 1, last = 2 })
end)

test("with too few rows, as many as fit, in order, the current one among them", function()
    eq(Chips.fit(widths(6, 50), 100, 1, 1), { columns = 2, rows = 1, first = 1, last = 2 })
    eq(Chips.fit(widths(6, 50), 100, 1, 2), { columns = 2, rows = 1, first = 1, last = 2 })
    eq(Chips.fit(widths(6, 50), 100, 1, 5), { columns = 2, rows = 1, first = 4, last = 5 })
    eq(Chips.fit(widths(6, 50), 100, 2, 6), { columns = 2, rows = 2, first = 3, last = 6 })
end)

test("the chips fill the block in rows from its top left, sharing its width", function()
    local placed = Chips.place(Chips.fit(widths(3, 50), 101, 2, 1),
        { x = 10, y = 20, w = 101, h = 80 })
    eq(placed, {
        { index = 1, rect = { x = 10, y = 20, w = 50, h = 40 } },
        { index = 2, rect = { x = 60, y = 20, w = 51, h = 40 } },
        { index = 3, rect = { x = 10, y = 60, w = 50, h = 40 } },
    })
end)

test("only the chips that show are placed, with their numbers", function()
    local placed = Chips.place(Chips.fit(widths(6, 50), 100, 1, 5),
        { x = 0, y = 0, w = 100, h = 30 })
    eq({ placed[1].index, placed[2].index, #placed }, { 4, 5, 2 })
    eq(placed[2].rect, { x = 50, y = 0, w = 50, h = 30 })
end)
