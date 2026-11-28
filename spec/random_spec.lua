-- E01, E01b: random play through the session, with fixed seeds: legal moves tapped, steps along
-- the line, the fork button, chips and cut; after each action, what must always hold of the tree of
-- moves, its lines, the game saved and read again, and the chips.
local Game = require("chess/game")
local Games = require("games")
local Helper = require("helper")
local Notation = require("model/notation")
local Parts = require("parts")
local Rules = require("chess/rules")
local Session = require("model/session")
local Tree = require("model/tree")
local eq, test = Helper.eq, Helper.test

local SEEDS = { 1, 2, 3, 4, 5, 6 }
local ACTIONS = 150
-- Rooms of the moves, in pixels, from narrower than the biggest board leaves to wider than any,
-- with the indent step and the bar of the theme, and lines of the moves 20 pixels high.
local ROOMS = { 60, 90, 150, 230, 400 }
local STEP, BAR = 20, { width = 2, gap = 5 }
local MOST_ROWS = 6
local width_of = Parts.pixelWidthOf(20, 6)

-- The position shown, as its FEN.
local function fen_of(game)
    return Rules.toFen(game:position())
end

-- Whether some parts are one move alone: no gap between moves.
local function one_move(parts)
    for _, part in ipairs(parts) do
        if part.kind == "gap" then
            return false
        end
    end
    return true
end

-- The tree has one current move (none at the start), and the current line is one path from the
-- start: one move on it among each list of continuations, down to the end of the line.
local function assert_current(game, tree, where)
    local currents = 0
    local function count(list)
        for _, move in ipairs(list) do
            currents = currents + (move.current and 1 or 0)
            count(move.continuations)
        end
    end
    count(tree)
    eq(currents, game:canBack() and 1 or 0, where .. "current moves")
    local list, depth = tree, 0
    while #list > 0 do
        local on, next_list = 0, nil
        for _, move in ipairs(list) do
            if move.on_line then
                on, next_list = on + 1, move.continuations
            end
        end
        eq(on, 1, where .. "moves on the line at depth " .. depth)
        list, depth = next_list, depth + 1
    end
end

-- In each room, every line of the tree has parts, ends in a move and fits (a move too wide for
-- the room goes on a line alone); the current move is on the line the window keeps, in windows of
-- any height from any line shown before.
local function assert_lines(game, tree, where)
    for _, room in ipairs(ROOMS) do
        local rows, current = Tree.lines(tree, true, width_of, room, STEP, BAR)
        local here = where .. "room " .. room .. ": "
        local at_start = not game:canBack()
        local found = at_start
        for _, row in ipairs(rows) do
            assert(#row.parts > 0, here .. "an empty line")
            assert(row.parts[#row.parts].kind ~= "gap", here .. "a line ends in a gap")
            local w = row.indent + Notation.width(row.parts, width_of)
            assert(w <= room or one_move(row.parts), here .. Parts.show(row.parts) .. " too wide")
            found = found or Parts.showWith(row.parts, "current") ~= ""
        end
        assert(found, here .. "no current move")
        assert(at_start or Parts.showWith(rows[current].parts, "current") ~= "",
            here .. "the current line has no current move")
        for shown = 1, MOST_ROWS do
            local first = Tree.window(#rows, current, shown, math.random(math.max(1, #rows)))
            assert(#rows == 0 or (first <= current and current < first + shown),
                here .. "the window misses the current line")
        end
    end
end

-- The current line for the strip has the move that led to the position shown at its place, one
-- parenthesis at most, and no ring on the move that has it.
local function assert_strip(game, tree, where)
    local line, current = Tree.currentLine(tree)
    eq(current, #game:recentMoves(math.huge), where .. "the current move of the strip")
    local opens = 0
    for _, move in ipairs(line) do
        opens = opens + (move.opens and 1 or 0)
        assert(not (move.opens and move.marked), where .. "a ring after the parenthesis")
    end
    assert(opens <= 1, where .. opens .. " parentheses")
end

-- Saved and read again, the game has the same tree, position and line, and saves the same.
local function assert_saved(game, tree, where)
    local saved = game:serialize()
    local again = assert(Game.deserialize(saved))
    eq(Games.shape(again:tree()), Games.shape(tree), where .. "the tree read again")
    eq(fen_of(again), fen_of(game), where .. "the position read again")
    eq(again:serialize(), saved, where .. "saved again")
    eq(again:line(), game:line(), where .. "the line read again")
end

-- What the session shows: chips only on a fork, and cut only where there is a variation.
local function assert_view(session, game, where)
    local view = session:view()
    assert(not session:chips() or #game:continuations() > 1, where .. "chips off a fork")
    eq(view.buttons.cut, game:canDeleteVariation(), where .. "the cut button")
end

-- Taps a random legal move, a queen when it promotes.
local function play_random(session)
    local moves = Rules.legalMoves(session.game:position())
    if #moves == 0 then
        return
    end
    local move = moves[math.random(#moves)]
    session:tapSquare(move.from)
    session:tapSquare(move.to)
    if session:isPromoting() then
        session:choosePromotion("q")
    end
end

-- A step back that moved shows no chips.
local function back(direction)
    return function(session, where)
        if session:navigate(direction) then
            eq(session:chips(), nil, where .. "chips after going back")
        end
    end
end

-- The fork button on a fork with its chips hidden shows them where it is; else, when it moves,
-- it lands on a fork with its chips.
local function fork(session, where)
    local game = session.game
    local hidden = #game:continuations() > 1 and not session:chips()
    local before = fen_of(game)
    local changed = session:navigate("fork")
    if hidden then
        assert(changed and fen_of(game) == before and session:chips(), where .. "hidden chips")
    elseif changed then
        assert(#game:continuations() > 1 and session:chips(), where .. "the fork button")
    end
end

-- A random chip, when there are chips.
local function chip(session)
    local chips = session:chips()
    if chips then
        session:chooseContinuation(math.random(#chips.moves))
    end
end

-- Cut removes moves and lands on a position that goes on.
local function cut(session, where)
    local game = session.game
    if game:canDeleteVariation() then
        local size = Games.size(game:tree())
        session:deleteVariation()
        assert(Games.size(game:tree()) < size, where .. "cut removed nothing")
        assert(#game:continuations() >= 1, where .. "cut landed at the end of a line")
    end
end

-- The actions, moves more often than the rest so that the tree grows.
local ACTIONS_DONE = {
    play_random, play_random, play_random, play_random, back("back"), back("back"),
    back("start"), function(session) session:navigate("forward") end,
    function(session) session:navigate("end") end, fork, chip, cut,
}

for _, seed in ipairs(SEEDS) do
    test("E01, E01b: random play keeps the tree, its lines, the saved game and the chips right,"
        .. " seed " .. seed, function()
            math.randomseed(seed)
            local session = Session.new(assert(Game.new()))
            for step = 1, ACTIONS do
                local where = "step " .. step .. ": "
                ACTIONS_DONE[math.random(#ACTIONS_DONE)](session, where)
                local game = session.game
                local tree = game:tree()
                assert_current(game, tree, where)
                assert_lines(game, tree, where)
                assert_strip(game, tree, where)
                assert_saved(game, tree, where)
                assert_view(session, game, where)
            end
        end)
end
