-- E01b: the tree of moves written to be read (model/tree.lua, and game:tree() it reads).
local Games = require("games")
local Helper = require("helper")
local Notation = require("model/notation")
local Parts = require("parts")
local Tree = require("model/tree")
local eq, test = Helper.eq, Helper.test
local show, show_with, width_of = Parts.show, Parts.showWith, Parts.widthOf

-- The lines of a tree drawn room wide with an indent step, as "indent:text" each, and the number
-- of the line with the current move.
local function drawn(game, room, step)
    local rows, current = Tree.lines(game:tree(), true, width_of, room, step)
    local list = {}
    for i, row in ipairs(rows) do
        list[i] = row.indent .. ":" .. show(row.parts)
    end
    return list, current
end

-- The parts of every line of a tree, one after another.
local function all_parts(rows)
    local list = {}
    for _, row in ipairs(rows) do
        for _, part in ipairs(row.parts) do
            list[#list + 1] = part
        end
        list[#list + 1] = { kind = "gap" }
    end
    return list
end

-- 1, 2. The lines ----------------------------------------------------------------------------------

test("C1: the example of the story", function()
    eq(drawn(Games.notes(), 20, 2), {
        "0:11.d4 [Q]c7 12.[N]bd2",
        "2:12.d5 [N]c4 13.a4",
        "4:13.b3 [N]b6",
        "2:12.a4 [B]d7",
        "0:12…cxd4 13.cxd4 [N]c6",
        "0:14.[N]b3 a5",
    })
end)

test("C1: alternatives of the first move go under it", function()
    local game = Games.back(Games.of(nil, "e2e4", "e7e5"), 2)
    Games.play(game, "d2d4", "d7d5")
    eq(drawn(game, 40, 2), { "0:1.e4", "2:1.d4 d5", "0:1…e5" })
end)

test("C1: a fork at the end of the line it is on leaves no empty line after its alternatives",
    function()
        local game = Games.of(nil, "e2e4", "e7e5")
        Games.play(Games.back(game, 1), "c7c5")
        eq(drawn(game, 40, 2), { "0:1.e4 e5", "2:1…c5" })
    end)

test("C2: a variation that wraps keeps its indent on every line", function()
    local game = Games.back(Games.of(nil, "e2e4"), 1)
    Games.play(game, "d2d4", "d7d5", "c2c4", "e7e6", "b1c3")
    eq(drawn(game, 12, 2), { "0:1.e4", "2:1.d4 d5", "2:2.c4 e6", "2:3.[N]c3" })
end)

test("C2: without numbers, the moves alone", function()
    local game = Games.of("4k3/8/8/8/8/8/4P3/4K3 w - - 0 1", "e2e4")
    Games.play(Games.back(game, 1), "e2e3")
    local rows = Tree.lines(game:tree(), false, width_of, 40, 2)
    eq({ show(rows[1].parts), show(rows[2].parts) }, { "e4", "e3" })
end)

-- 3. Bold and lighter ------------------------------------------------------------------------------

test("C3: the current move in bold, the moves off the current line lighter", function()
    local game = Games.notes()
    local rows, current = Tree.lines(game:tree(), true, width_of, 20, 2)
    eq(current, 4)
    eq(show_with(rows[4].parts, "current"), "[B]d7")
    local parts = all_parts(rows)
    eq(show_with(parts, "current"), "[B]d7")
    eq(show_with(parts, "off_line"), "12.[N]bd2 12.d5 [N]c4 13.a4 13.b3 [N]b6 12…cxd4 13.cxd4 [N]c6"
        .. " 14.[N]b3 a5")
end)

test("C3: the current line runs on after the position shown", function()
    local game = Games.back(Games.notes(), 3)
    local rows, current = Tree.lines(game:tree(), true, width_of, 20, 2)
    eq(current, 1)
    eq(show_with(rows[1].parts, "current"), "11.d4")
    eq(show_with(rows[4].parts, "off_line"), "")
end)

test("C3: at the start no move is current, and the first line counts as the current one",
    function()
        local rows, current = Tree.lines(Games.back(Games.notes(), 4):tree(), true, width_of, 20, 2)
        eq(current, 1)
        eq(show_with(all_parts(rows), "current"), "")
    end)

-- The width of a move does not depend on whether it is the current one (ui/notation.lua measures
-- every text at its bold width, as Parts.widthOf does not look at current either): stepping along
-- the current line changes which parts are bold, never how the lines wrap.
test("C3: stepping along the current line keeps every line, its text and its indent, in place",
    function()
        for _, room in ipairs({ 12, 20, 40 }) do
            local game = Games.back(Games.notes(), 4)
            local before = drawn(game, room, 2)
            local steps = 0
            while game:forward() do
                steps = steps + 1
                eq(drawn(game, room, 2), before, "room " .. room .. ", forward " .. steps)
            end
            while game:back() do
                eq(drawn(game, room, 2), before, "room " .. room .. ", back")
            end
            eq(steps, 4)
        end
    end)

-- 4. Which lines show ------------------------------------------------------------------------------

test("C4: all the lines when they fit", function()
    eq(Tree.window(3, 3, 3), 1)
    eq(Tree.window(3, 3, 5, 2), 1)
end)

test("C4: the current line shows, with a line before it when there is one", function()
    eq(Tree.window(10, 1, 3), 1)
    eq(Tree.window(10, 2, 3), 1)
    eq(Tree.window(10, 7, 3), 5)
    eq(Tree.window(10, 7, 3, 9), 6)
    eq(Tree.window(10, 10, 3, 9), 8)
    eq(Tree.window(10, 7, 1, 2), 7)
end)

test("C4: stepping inside the lines shown keeps them; leaving them moves them the least", function()
    local first = Tree.window(10, 4, 3)
    eq(first, 2)
    for _, current in ipairs({ 3, 4, 3 }) do
        first = Tree.window(10, current, 3, first)
        eq(first, 2, "current " .. current)
    end
    first = Tree.window(10, 5, 3, first)
    eq(first, 3)
    first = Tree.window(10, 3, 3, first)
    eq(first, 2)
    eq(Tree.window(10, 9, 3, 1), 7)
end)

test("C4: no line is left empty below the last one", function()
    eq(Tree.window(10, 10, 4, 9), 7)
    eq(Tree.window(10, 9, 4, 8), 7)
end)

-- 5. Narrow rooms ----------------------------------------------------------------------------------

test("C5: the indent step while every depth leaves room for the widest move", function()
    eq(Tree.indent(12, 3, 100, 60), { step = 12, depth = 3 })
    eq(Tree.indent(12, 0, 10, 60), { step = 12, depth = 0 })
end)

test("C5: in a narrow room the step gets smaller, down to half of it", function()
    eq(Tree.indent(12, 3, 90, 60), { step = 10, depth = 3 })
    eq(Tree.indent(12, 3, 78, 60), { step = 6, depth = 3 })
end)

test("C5: narrower still, it stops growing after a depth", function()
    eq(Tree.indent(12, 5, 78, 60), { step = 6, depth = 3 })
    eq(Tree.indent(12, 5, 65, 60), { step = 6, depth = 0 })
    eq(Tree.indent(12, 5, 50, 60), { step = 12, depth = 0 })
end)

test("C5: never smaller than the room a bar takes before the text", function()
    eq(Tree.indent(12, 3, 78, 60, 8), { step = 8, depth = 2 })
    eq(Tree.indent(12, 3, 78, 60, 4), { step = 6, depth = 3 })
end)

test("C5: every line keeps room for at least one move, at any depth", function()
    local game = Games.notes()
    for room = 8, 30 do
        local rows = Tree.lines(game:tree(), true, width_of, room, 4)
        for _, row in ipairs(rows) do
            local w = row.indent + Notation.width(row.parts, width_of)
            assert(w <= room, "room " .. room .. ": " .. show(row.parts) .. " " .. w)
        end
    end
end)

-- The bars of the variations ------------------------------------------------------------------------

-- The lines of a tree drawn room wide, an indent step a depth and bars one wide a gap of one before
-- the text, as "indent:text|bars" each, a bar as its x, with a star when on the current line and
-- a caret where it starts.
local function with_bars(game, room, step)
    local rows = Tree.lines(game:tree(), true, width_of, room, step, { width = 1, gap = 1 })
    local list = {}
    for i, row in ipairs(rows) do
        local bars = {}
        for j, bar in ipairs(row.bars) do
            eq(bar.w, 1)
            bars[j] = (bar.starts and "^" or "") .. bar.x .. (bar.on_line and "*" or "")
        end
        list[i] = row.indent .. ":" .. show(row.parts) .. "|" .. table.concat(bars, ",")
    end
    return list
end

test("C1: each variation has a bar on its left, on all its lines, right before its text",
    function()
        eq(with_bars(Games.twoForks(), 24, 4), {
            "0:1.e4 e5 2.f4 exf4|",
            "4:2…d5 3.fxe5 [Q]f6|^2",
            "4:4.exf6 [N]xf6|2",
            "0:3.[N]f3|",
            "4:3.g3 fxg3 4.hxg3 h5|^2*",
            "4:5.[R]xh5 [R]xh5|2*",
            "0:3…d5 4.exd5|",
        })
    end)

test("C1: a variation inside another adds its own bar further in, and the outer one runs on;"
    .. " the next variation starts a bar of its own",
    function()
        eq(with_bars(Games.notes(), 20, 4), {
            "0:11.d4 [Q]c7 12.[N]bd2|",
            "4:12.d5 [N]c4 13.a4|^2",
            "8:13.b3 [N]b6|2,^6",
            "4:12.a4 [B]d7|^2*",
            "0:12…cxd4 13.cxd4 [N]c6|",
            "0:14.[N]b3 a5|",
        })
    end)

test("C5: the bars stay right before the text when the step gets smaller, and go with the depth"
    .. " that indents", function()
        local rows = with_bars(Games.notes(), 18, 8)
        eq({ rows[3], rows[5], rows[7] }, { "5:12.d5 [N]c4|^3", "10:13.b3|3,^8",
            "5:12.a4 [B]d7|^3*" })
        rows = with_bars(Games.notes(), 13, 8)
        eq({ rows[3], rows[6], rows[8] }, { "4:12.d5|^2", "4:13.b3|2", "4:12.a4|^2*" })
        eq(Tree.lines(Games.notes():tree(), true, width_of, 20, 4)[2].bars, {})
    end)

-- 7. The current line with marks -------------------------------------------------------------------

-- The current line of a game as the strip writes it, and the number of the current move.
local function strip_of(game)
    local line, current = Tree.currentLine(game:tree())
    return show(Notation.parts(line, true)), current
end

test("C7: a mark after each move with alternatives, a parenthesis before the variation shown and"
    .. " no mark after its first move",
    function()
        local game = Games.notes()
        eq({ strip_of(game) }, { "11.d4 [Q]c7 (12.a4 [B]d7", 4 })
        Games.back(game, 2)
        game:enter(2)
        game:forward()
        game:enter(2)
        eq({ strip_of(game) }, { "11.d4 [Q]c7 12.d5° [N]c4 (13.b3 [N]b6", 5 })
        game:back()
        eq({ strip_of(game) }, { "11.d4 [Q]c7 (12.d5 [N]c4 13.b3° [N]b6", 4 })
    end)

test("C7: in a variation inside another, the parenthesis goes before the closest one", function()
    local game = Games.notes()
    Games.back(game, 2)
    game:enter(2)
    game:forward()
    game:enter(2)
    game:forward()
    eq(select(2, strip_of(game)), 6)
    Games.back(game, 3)
    eq({ strip_of(game) }, { "11.d4 [Q]c7 (12.d5 [N]c4 13.b3° [N]b6", 3 })
end)

test("C7: on the main line, no parenthesis; at the start, none either", function()
    local game = Games.notes()
    Games.back(game, 2)
    game:enter(1)
    eq({ strip_of(game) }, { "11.d4 [Q]c7 12.[N]bd2° cxd4 13.cxd4 [N]c6 14.[N]b3 a5", 3 })
    game:toStart()
    eq({ strip_of(game) }, { "11.d4 [Q]c7 12.[N]bd2° cxd4 13.cxd4 [N]c6 14.[N]b3 a5", 0 })
end)

test("C8: a game of one line has no marks", function()
    local game = Games.back(Games.of(nil, "e2e4", "e7e5", "g1f3"), 1)
    eq({ strip_of(game) }, { "1.e4 e5 2.[N]f3", 2 })
    eq(Tree.hasVariations(game:tree()), false)
    eq(Tree.hasVariations(Games.notes():tree()), true)
    eq(Tree.hasVariations({}), false)
end)
