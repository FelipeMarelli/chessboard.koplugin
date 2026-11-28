-- E01b: what the room of the moves shows (session:settleLines, session:notationLines,
-- layout:movesRoom): the tree of
-- moves split, the current line with marks floating, and the same as before with no variations;
-- wherever the room is.
local Games = require("games")
local Helper = require("helper")
local Layout = require("model/layout")
local Notation = require("model/notation")
local Parts = require("parts")
local Rects = require("rects")
local Session = require("model/session")
local SIZES = require("sizes")
local Splits = require("splits")
local Tree = require("model/tree")
local eq, test = Helper.eq, Helper.test
local show, width_of = Parts.show, Parts.widthOf
local contains, overlap = Rects.contains, Rects.overlap

-- The design pixels of ui/theme.lua the room of the moves is drawn with: the pad at its ends, the
-- gap between moves and the indent of a depth.
local PAD, GAP, INDENT, BAR, BAR_GAP = 6, 9, 20, 2, 4

-- A room of the moves room wide and rows lines high, as a tree or not.
local function room(width, rows, tree)
    return { width = width, rows = rows, indent = 2, tree = tree }
end

-- The lines a session draws in a room after the last change, as "indent:text" each: settled, as
-- the window does before it asks for a repaint, then read, as painting does.
local function drawn(session, where)
    session:settleLines(width_of, where)
    local list = {}
    for i, line in ipairs(session:notationLines(width_of, where)) do
        list[i] = line.indent .. ":" .. show(line.parts)
    end
    return list
end

-- A game of 30 moves of one line, the position shown at its 12th.
local function one_line()
    local game = Games.of(nil, unpack(Games.CHIGORIN))
    Games.play(game, "d2d4", "d8c7", "b1d2", "c5d4", "c3d4", "a5c6", "d2b3", "a6a5", "c1e3",
        "a5a4")
    return Games.back(game, 18)
end

-- 8. No variations ---------------------------------------------------------------------------------

test("C8: with no variations, the room of the moves split shows what it showed before", function()
    local session = Session.new(one_line())
    local notation = session:view().notation
    for _, case in ipairs({ { 20, 3 }, { 40, 2 }, { 12, 6 }, { 80, 1 } }) do
        local lines = {}
        for i, parts in ipairs(Notation.lines(notation.moves, true, width_of, case[1], case[2],
                notation.current)) do
            lines[i] = { indent = 0, parts = parts, bars = {} }
        end
        eq(session:notationLines(width_of, room(case[1], case[2], true)), lines,
            case[1] .. " by " .. case[2])
    end
end)

test("C8: with no variations, the strip has the moves it had, with no marks", function()
    local game = one_line()
    local notation = Session.new(game):view().notation
    local moves = game:recentMoves(40)
    eq(notation.current, #moves)
    for _, move in ipairs(game:nextMoves(40)) do
        moves[#moves + 1] = move
    end
    eq(show(Notation.parts(notation.moves, true)), show(Notation.parts(moves, true)))
end)

test("C8: the strip keeps 40 moves each side of the position shown", function()
    local game = Games.of(nil)
    for _ = 1, 30 do
        Games.play(game, "g1f3", "g8f6", "f3g1", "f6g8")
    end
    Games.back(game, 60)
    local notation = Session.new(game):view().notation
    eq({ #notation.moves, notation.current }, { 80, 40 })
end)

-- 1, 4, 7, 9. Variations ---------------------------------------------------------------------------

test("C1, C9: split, the tree of moves; floating, the current line with its marks", function()
    local session = Session.new(Games.notes())
    eq(drawn(session, room(14, 6, true)), { "0:d4 [Q]c7 [N]bd2", "2:d5 [N]c4 a4", "4:b3 [N]b6",
        "2:a4 [B]d7", "0:cxd4 cxd4 [N]c6", "0:[N]b3 a5" })
    eq(drawn(session, room(40, 1, false)), { "0:d4 [Q]c7 (a4° [B]d7" })
end)

test("C4: the lines around the current one, which stay while it is among them", function()
    local session = Session.new(Games.notes())
    local where = room(14, 4, true)
    local function first_line()
        return drawn(session, where)[1]
    end
    eq(first_line(), "0:d4 [Q]c7 [N]bd2")
    session:navigate("back")
    session:navigate("back")
    session:chooseContinuation(1)
    session:navigate("forward")
    eq(first_line(), "2:d5 [N]c4 a4")
    session:navigate("forward")
    session:navigate("forward")
    eq(first_line(), "2:d5 [N]c4 a4")
    session:navigate("forward")
    eq(first_line(), "4:b3 [N]b6")
    session:navigate("back")
    eq(first_line(), "4:b3 [N]b6")
    session:navigate("start")
    eq(first_line(), "0:d4 [Q]c7 [N]bd2")
end)

test("C4: a variation cut by the top of the lines shown keeps its bar from the top", function()
    local session = Session.new(Games.notes())
    session:navigate("back")
    session:navigate("back")
    session:chooseContinuation(2)
    session:navigate("forward")
    session:chooseContinuation(2)
    session:navigate("forward")
    local where = { width = 16, rows = 1, indent = 4, tree = true, bar = { width = 1, gap = 1 } }
    local lines = session:notationLines(width_of, where)
    eq(#lines, 1)
    eq({ lines[1].indent, show(lines[1].parts), #lines[1].bars }, { 8, "b3 [N]b6", 2 })
end)

test("C4: with one line of room, the line of the current move", function()
    local session = Session.new(Games.notes())
    eq(drawn(session, room(14, 1, true)), { "2:a4 [B]d7" })
end)

-- 9, 10. Worked out once -----------------------------------------------------------------------------

test("C9: the lines are worked out once for a position and a room, again when either changes",
    function()
        local session = Session.new(Games.notes())
        local lines = session:settleLines(width_of, room(20, 6, true))
        eq(session:notationLines(width_of, room(20, 6, true)) == lines, true)
        eq(session:notationLines(width_of, room(22, 6, true)) == lines, false)
        session:navigate("back")
        eq(session:notationLines(width_of, room(20, 6, true)) == lines, false)
    end)

-- Steps into the nested variation of the example, the lines of a room four lines high settled
-- after each step; peek is called after each one too, before settling.
local function into_nested(peek)
    local session = Session.new(Games.notes())
    local where = room(14, 4, true)
    local shown = {}
    local function settle()
        peek(session)
        shown[#shown + 1] = table.concat(drawn(session, where), " / ")
    end
    settle()
    for _, step in ipairs({ "back", "back", 2, "forward", 2, "forward", "back", "start" }) do
        if type(step) == "number" then
            session:chooseContinuation(step)
        else
            session:navigate(step)
        end
        settle()
    end
    return shown
end

test("C4: reading the lines, as painting does, changes nothing: twice, before settling or in"
    .. " another room", function()
        local function read_twice(session)
            for _, where in ipairs({ room(14, 1, true), room(14, 4, true), room(30, 2, true) }) do
                session:notationLines(width_of, where)
                session:notationLines(width_of, where)
            end
        end
        eq(into_nested(read_twice), into_nested(function() end))
    end)

test("C4: a new game shows its tree from its start, not from where the last one was", function()
    local where = room(30, 3, true)
    local session = Session.new(Games.notes(true))
    local fresh = drawn(session, where)
    session:navigate("back")
    session:navigate("back")
    session:chooseContinuation(1)
    session:navigate("forward")
    assert(drawn(session, where)[1] ~= fresh[1], "the lines did not move")
    session:reset()
    Games.notes(true, session.game)
    eq(drawn(session, where), fresh)
end)

test("C9: while editing, no lines", function()
    local session = Session.new(Games.notes())
    session:startEdit()
    eq(session:notationLines(width_of, room(20, 6, true)), {})
end)

-- The room of the moves ------------------------------------------------------------------------------

test("C9: floating, the room of the moves is the strip, one line of the current line", function()
    local layout = Layout.new{ screen_w = 632, screen_h = 840, scale = Layout.scaleFor(632, 840),
        sizes = SIZES }
    layout:setOpen(true)
    local moves = layout:movesRoom()
    eq(moves, { rect = layout:rects().notation, line = layout.px.notation, rows = 1, tree = false })
    layout:useChips(function() return { 10, 10 }, 1 end)
    eq(layout:movesRoom(), nil)
end)

test("C6, C9: split, the room of the moves is as before, in whole lines of the strip's height",
    function()
        for _, size in ipairs({ Splits.PORTRAIT, Splits.LANDSCAPE }) do
            local layout = Splits.new(size)
            local moves, rect = layout:movesRoom(), layout:rects().notation
            eq({ moves.rect, moves.line, moves.tree }, { rect, layout.px.notation, true })
            eq(moves.rows, math.floor(rect.h / layout.px.notation))
        end
    end)

-- Any room ---------------------------------------------------------------------------------------

-- A tree deep enough to need the window of lines in any room beside the board: the game of the
-- example with alternatives at the start, inside them, and at its end.
local function bushy()
    local game = Games.notes(true)
    Games.back(game, 4)
    Games.play(game, "a2a4", "c8b7", "d2d3")
    Games.back(game, 3)
    Games.play(game, "d2d4", "a5c4", "c2d3", "c8b7", "b2b3")
    Games.play(Games.back(game, 1), "d4d5", "c4b6")
    Games.play(Games.back(game, 1), "c4b2")
    while game:back() do
    end
    while game:enter(1) do
    end
    Games.play(game, "c1g5", "c8b7")
    Games.play(Games.back(game, 2), "c1e3", "c8e6")
    return Games.back(game, 1)
end

-- The room of the moves wherever it is: whole lines inside it, none wider than it once indented,
-- the line of the current move among them, and none on the board, the chips or the buttons.
local function assert_room(layout, session, where)
    local moves = layout:movesRoom()
    if not moves then
        return
    end
    local r = layout:rects()
    local scale = Layout.scaleFor(layout.screen_w, layout.screen_h)
    local measure = Parts.pixelWidthOf(moves.line, Layout.px(GAP, scale))
    local width = moves.rect.w - 2 * Layout.px(PAD, scale)
    local lines = session:notationLines(measure, { width = width, rows = moves.rows,
        indent = Layout.px(INDENT, scale), tree = moves.tree,
        bar = { width = Layout.px(BAR, scale), gap = Layout.px(BAR_GAP, scale) } })
    assert(#lines <= moves.rows and moves.rows * moves.line <= moves.rect.h, where .. "lines out")
    assert(contains(r.controls, moves.rect), where .. "the moves out of their room")
    assert(not overlap(moves.rect, r.board_frame), where .. "the moves on the board")
    assert(not (r.chips and overlap(moves.rect, r.chips)), where .. "the moves on the chips")
    for _, button in ipairs(layout:buttons()) do
        assert(not overlap(moves.rect, button.rect), where .. "the moves on " .. button.id)
    end
    local current = false
    for _, line in ipairs(lines) do
        local w = line.indent + Notation.width(line.parts, measure)
        assert(w <= width, where .. show(line.parts) .. " is " .. w .. " wide in " .. width)
        for _, bar in ipairs(line.bars) do
            assert(bar.x >= 0 and bar.x + bar.w < line.indent, where .. "a bar on the text")
        end
        current = current or Parts.showWith(line.parts, "current") ~= ""
    end
    assert(current or #lines == 0, where .. "no current move")
end

-- The chips of the session's fork, as wide as the strip writes them, for the layout.
local function chips_from(session)
    return function()
        local chips = session:chips()
        if not chips then
            return {}, 0
        end
        local widths = {}
        for i, parts in ipairs(Notation.chips(chips.moves, chips.numbered, chips.current)) do
            widths[i] = Notation.width(parts, Parts.pixelWidthOf(SIZES.notation, GAP))
        end
        return widths, chips.current
    end
end

for _, case in ipairs({ { "in a variation", function() end },
        { "on a fork with its chips", function(session) session:navigate("fork") end } }) do
    test("C4, C5, C6: wherever the divider is, on any screen and either way round, " .. case[1]
        .. ", the tree keeps its rules", function()
            local session = Session.new(bushy())
            case[2](session)
            Splits.sweep(function(layout, where)
                assert_room(layout, session, where)
                if layout:setDrawer(true) then
                    assert_room(layout, session, where .. "drawer ")
                    layout:setDrawer(false)
                end
            end, function(layout) layout:useChips(chips_from(session)) end)
        end)
end

test("C4: the tree of the sweep needs the window of lines", function()
    local rows = Tree.lines(bushy():tree(), true, width_of, 20, 2)
    assert(#rows > 14, #rows .. " lines")
end)
