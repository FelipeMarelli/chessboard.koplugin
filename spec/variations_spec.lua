-- E01: variations in chess/game.lua: the tree, the current line, the forks and the saved form;
-- E01b: the whole tree, to read.
local Game = require("chess/game")
local Games = require("games")
local Helper = require("helper")
local Rules = require("chess/rules")
local eq, test = Helper.eq, Helper.test
local play = Games.play

-- The notation of some moves as lastMove gives them, in one string.
local function written(moves)
    local list = {}
    for _, m in ipairs(moves) do
        list[#list + 1] = (m.san.piece or "") .. m.san.text
    end
    return table.concat(list, " ")
end

-- The current line, written, with the position shown marked by a bar after its move.
local function line_of(game)
    local parts = { written(game:recentMoves(100)), "|", written(game:nextMoves(100)) }
    return table.concat(parts, " "):match("^%s*(.-)%s*$")
end

-- The continuations of the position shown, written, and the number of the current one.
local function continuations_of(game)
    local list, current = game:continuations()
    return written(list), current
end

-- 1. e4 e5 2. Nf3 Nc6 3. Bb5, with 2. Bc4 and 2. d4 played after it from 1... e5, and the cursor
-- after 2. d4.
local function forked()
    local game = Games.of(nil, "e2e4", "e7e5", "g1f3", "b8c6", "f1b5")
    game:back(); game:back(); game:back()
    play(game, "f1c4")
    game:back()
    play(game, "d2d4")
    return game
end

-- 1. Playing ------------------------------------------------------------------------------------

test("C1: another move than the next one keeps the line and becomes the current one", function()
    local game = forked()
    eq(line_of(game), "e4 e5 d4 |")
    eq(game:serialize().moves, { "e2e4", "e7e5", "g1f3", "b8c6", "f1b5" })
    game:back()
    eq(continuations_of(game), "Nf3 Bc4 d4")
end)

test("C1: a move that is already a continuation only enters it", function()
    local game = forked()
    game:back()
    play(game, "f1c4")
    eq(line_of(game), "e4 e5 Bc4 |")
    game:back()
    eq(continuations_of(game), "Nf3 Bc4 d4")
    play(game, "g1f3")
    eq(line_of(game), "e4 e5 Nf3 | nc6 Bb5")
end)

test("C1: at the end of a line a move extends it", function()
    local game = forked()
    play(game, "e5d4")
    eq(line_of(game), "e4 e5 d4 exd4 |")
    game:back()
    eq(select(2, continuations_of(game)), 1)
end)

-- 2. Order and depth ------------------------------------------------------------------------------

test("C2: the first continuation is the main one, the others in the order they were played",
    function()
        local game = forked()
        game:back()
        local _, current = continuations_of(game)
        eq(current, 3)
        eq(game:enter(1), true)
        eq(line_of(game), "e4 e5 Nf3 | nc6 Bb5")
    end)

test("C2: variations inside variations, with no limit of depth", function()
    local game = assert(Game.new())
    for _ = 1, 6 do
        play(game, "g1f3")
        game:back()
        play(game, "g1h3", "g8f6", "h3g1", "f6g8")
    end
    eq(game:canDeleteVariation(), true)
    local depth, line = 0, game:serialize()
    while line.variations and line.variations[1] do
        depth, line = depth + 1, line.variations[1]
    end
    eq(depth, 6)
    local copy = assert(Game.deserialize(game:serialize()))
    eq(copy:serialize(), game:serialize())
    eq(line_of(copy), line_of(game))
end)

-- 3. The current line -----------------------------------------------------------------------------

test("C3: after the position shown, the continuation last walked from each one", function()
    local game = forked()
    game:toStart()
    eq(line_of(game), "| e4 e5 d4")
    game:forward(); game:forward()
    eq(game:enter(2), true)
    game:toStart()
    eq(line_of(game), "| e4 e5 Bc4")
end)

test("C3: the main one where none was walked", function()
    local game = forked()
    game:toStart()
    eq(game:enter(1), true)
    eq(game:enter(1), true)
    eq(game:enter(1), true)
    eq(line_of(game), "e4 e5 Nf3 | nc6 Bb5")
end)

test("C3: stepping back and forward along the line does not change it", function()
    local game = forked()
    local line = game:line().moves
    game:toStart()
    eq(game:line().moves, line)
    game:forward()
    eq(game:line().moves, line)
    game:toEnd()
    eq(game:line().moves, line)
end)

-- 4. Continuations --------------------------------------------------------------------------------

test("C4: the continuations of the position shown, each as lastMove gives it", function()
    local game = forked()
    game:back()
    local list = game:continuations()
    eq(#list, 3)
    local bishop = list[2]
    eq({ bishop.number, bishop.color, bishop.san.piece, bishop.san.text }, { 2, "w", "B", "c4" })
    eq(game:enter(4), false)
    eq(game:enter(0), false)
    eq(line_of(game), "e4 e5 | d4")
end)

test("C4: at the end of a line there are none", function()
    local list, current = forked():continuations()
    eq(list, {}); eq(current, 0)
end)

test("C4: the forward arrow does not stop at a fork: it goes along the current line", function()
    local game = forked()
    game:back()
    eq(game:forward(), true)
    eq(line_of(game), "e4 e5 d4 |")
end)

-- 5. Held arrows ----------------------------------------------------------------------------------

test("C5: to the end of the current line, and back to the start of the game", function()
    local game = forked()
    game:back(); game:back()
    eq(game:toEnd(), true)
    eq(line_of(game), "e4 e5 d4 |")
    eq(game:toStart(), true)
    eq(game:canBack(), false)
end)

-- 6. Back to the last fork ------------------------------------------------------------------------

test("C6: back to the closest position before the one shown that has more than one continuation",
    function()
        local game = forked()
        play(game, "e5d4", "g1f3")
        eq(game:canBackToFork(), true)
        eq(game:backToFork(), true)
        eq(line_of(game), "e4 e5 | d4 exd4 Nf3")
    end)

test("C6: tapped again, to the fork before it; none behind, it cannot", function()
    local game = forked()
    game:toStart()
    play(game, "d2d4")
    game:toStart()
    play(game, "e2e4", "e7e5", "d2d4")
    eq(game:backToFork(), true)
    eq(line_of(game), "e4 e5 | d4")
    eq(game:backToFork(), true)
    eq(line_of(game), "| e4 e5 d4")
    eq(game:canBackToFork(), false)
    eq(game:backToFork(), false)
    eq(Games.of(nil, "e2e4"):canBackToFork(), false)
end)

-- 7. A new game -----------------------------------------------------------------------------------

test("C7: starting again drops every variation", function()
    local game = forked()
    assert(game:reset())
    eq(game:serialize(), { start = Rules.START_FEN, moves = {}, cursor = 0 })
    eq(game:canBackToFork(), false)
end)

-- 12. Deleting a variation -----------------------------------------------------------------------

test("C12: deleting the variation the position shown is in goes back to its fork", function()
    local game = forked()
    play(game, "e5d4")
    eq(game:canDeleteVariation(), true)
    eq(game:deleteVariation(), true)
    eq(line_of(game), "e4 e5 | Nf3 nc6 Bb5")
    eq(continuations_of(game), "Nf3 Bc4")
end)

test("C12: the closest move behind that is not a main continuation, with everything after it",
    function()
        local game = forked()
        game:back()
        game:enter(2)
        play(game, "g8f6", "d2d3")
        game:back()
        play(game, "d2d4")
        eq(game:deleteVariation(), true)
        eq(line_of(game), "e4 e5 Bc4 nf6 | d3")
        eq(game:deleteVariation(), true)
        eq(line_of(game), "e4 e5 | Nf3 nc6 Bb5")
        eq(continuations_of(game), "Nf3 d4")
    end)

test("C12: the variation to delete: its first moves along its main line, and how many moves it has"
    .. " with those inside it", function()
        local game = forked()
        play(game, "b8c6", "g1f3", "g8f6")
        local variation = game:variation(3)
        eq(written(variation.moves), "d4 nc6 Nf3")
        eq(variation.size, 4)
        Games.back(game, 3)
        play(game, "e5d4")
        eq(written(game:variation(3).moves), "exd4")
        eq(game:variation(3).size, 1)
        game:back()
        game:enter(1)
        eq(written(game:variation(2).moves), "d4 nc6")
        eq(game:variation(5).size, 5)
        game:toStart()
        eq(game:variation(3), nil)
    end)

test("the size of a game is how many moves it has, those of every variation included", function()
    eq(assert(Game.new()):size(), 0)
    local game = forked()
    eq(game:size(), 7)
    play(game, "b8c6")
    eq(game:size(), 8)
    game:toStart()
    eq(game:size(), 8)
end)

test("C12: on the main line there is nothing to delete", function()
    local game = forked()
    game:back()
    game:enter(1)
    eq(game:canDeleteVariation(), false)
    eq(game:deleteVariation(), false)
    eq(line_of(game), "e4 e5 Nf3 | nc6 Bb5")
    eq(Games.of(nil, "e2e4"):canDeleteVariation(), false)
end)

-- 9. The current line for the export ------------------------------------------------------------

test("C9: the current line in the saved form of a game of one line, at the position shown",
    function()
        local game = forked()
        game:back()
        eq(game:line(), { start = Rules.START_FEN, moves = { "e2e4", "e7e5", "d2d4" }, cursor = 2 })
    end)

-- 10. Saving and reading back ---------------------------------------------------------------------

test("C10: the variations, the continuations last walked and the cursor, saved", function()
    local game = forked()
    game:back()
    eq(game:serialize(), {
        start = Rules.START_FEN,
        moves = { "e2e4", "e7e5", "g1f3", "b8c6", "f1b5" },
        variations = { { at = 3, moves = { "f1c4" }, variations = {}, walked = {} },
            { at = 3, moves = { "d2d4" }, variations = {}, walked = {} } },
        walked = { { at = 3, continuation = 3 } },
        ply = 2,
        cursor = 2,
    })
end)

test("C10: in a variation, cursor is where its line leaves the main line, and ply the position",
    function()
        local data = forked():serialize()
        eq({ data.cursor, data.ply }, { 2, 3 })
    end)

test("C10: a variation of the first move, and one inside another, come back the same", function()
    local game = forked()
    play(game, "e5d4")
    game:back()
    play(game, "g8f6")
    game:toStart()
    play(game, "d2d4", "d7d5")
    local data = game:serialize()
    eq(data.variations[1], { at = 1, moves = { "d2d4", "d7d5" }, variations = {}, walked = {} })
    eq(data.variations[3].variations, { { at = 2, moves = { "g8f6" }, variations = {},
        walked = {} } })
    local copy = assert(Game.deserialize(data))
    eq(copy:serialize(), data)
    eq(line_of(copy), line_of(game))
    copy:toStart()
    game:toStart()
    eq(continuations_of(copy), continuations_of(game))
end)

test("C10: a game of one line is saved as before there were variations", function()
    local game = Games.of(nil, "e2e4", "e7e5")
    game:back()
    eq(game:serialize(), { start = Rules.START_FEN, moves = { "e2e4", "e7e5" }, cursor = 1 })
end)

test("C10: data from before variations is read as a single line", function()
    local game = assert(Game.deserialize({ start = Rules.START_FEN,
        moves = { "e2e4", "e7e5", "g1f3" }, cursor = 1 }))
    eq(line_of(game), "e4 | e5 Nf3")
    eq(game:canBackToFork(), false)
end)

test("C10: variations that cannot be read give nil and a message", function()
    local good = forked():serialize()
    local function with(field, value)
        local data = {}
        for key, each in pairs(good) do
            data[key] = each
        end
        data[field] = value
        return data
    end
    local bad = {
        with("variations", { { at = 9, moves = { "f1c4" } } }),
        with("variations", { { at = 3, moves = { "g1f3" } } }),
        with("variations", { { at = 3, moves = { "e2e4" } } }),
        with("variations", { { at = 3, moves = {} } }),
        with("variations", { "f1c4" }),
        with("walked", { { at = 3, continuation = 5 } }),
        with("walked", { { at = 0, continuation = 2 } }),
        with("ply", 9),
        with("ply", -1),
        with("ply", "2"),
        { start = Rules.START_FEN, moves = {}, cursor = 0, variations = { { at = 1,
            moves = { "e2e4" } } } },
    }
    assert(Game.deserialize(good))
    for i, data in ipairs(bad) do
        local ok, game, err = pcall(Game.deserialize, data)
        eq(ok, true, "case " .. i); eq(game, nil, "case " .. i); eq(type(err), "string")
    end
end)

-- E01b: the whole tree, to read ---------------------------------------------------------------

test("the tree of a game: every move, the main continuation first, the current line marked",
    function()
        local tree = Games.notes():tree()
        eq(#tree, 1)
        local qc7 = tree[1].continuations[1]
        eq({ qc7.number, qc7.color, qc7.san.text }, { 11, "b", "c7" })
        local after = qc7.continuations
        eq({ after[1].san.text, after[2].san.text, after[3].san.text }, { "bd2", "d5", "a4" })
        eq({ tree[1].on_line, qc7.on_line, after[1].on_line, after[3].on_line },
            { true, true, nil, true })
        eq({ after[3].current, after[3].continuations[1].current }, { nil, true })
        eq(after[3].continuations[1].continuations, {})
    end)

test("the tree of a game at its start, and of a game with no moves", function()
    local game = Games.back(Games.of(nil, "e2e4", "e7e5"), 2)
    local tree = game:tree()
    eq({ tree[1].on_line, tree[1].current, tree[1].continuations[1].on_line }, { true, nil, true })
    eq(Games.of(nil):tree(), {})
end)

test("the tree of a game deeper than a stack of calls", function()
    local game = Games.of(nil)
    for _ = 1, 300 do
        Games.play(game, "g1f3", "g8f6", "f3g1", "f6g8")
    end
    local depth, list = 0, game:tree()
    while list[1] do
        depth, list = depth + 1, list[1].continuations
    end
    eq(depth, 1200)
end)
