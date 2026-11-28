-- Moves and games written short, shared by the specs.
local Game = require("chess/game")
local Rules = require("chess/rules")

local Games = {}

-- A move in coordinate notation ("e2e4", "a7a8q") as a move table, legal or not.
function Games.move(uci)
    local from, to, promotion = uci:match("^(%a%d)(%a%d)(%a?)$")
    return { from = Rules.squareFromName(from), to = Rules.squareFromName(to),
        promotion = promotion ~= "" and promotion or nil }
end

-- Plays moves in coordinate notation on a game, each one legal; returns the game.
function Games.play(game, ...)
    for _, uci in ipairs({ ... }) do
        assert(game:play(Games.move(uci)))
    end
    return game
end

-- A game from a FEN (the usual start when nil) with moves in coordinate notation played.
function Games.of(fen, ...)
    return Games.play(assert(Game.new(fen)), ...)
end

-- Steps a game back some moves; returns the game.
function Games.back(game, count)
    for _ = 1, count do
        assert(game:back())
    end
    return game
end

-- How many moves a tree of moves has (as game:tree() gives it), at every depth.
function Games.size(moves)
    local count = 0
    for _, move in ipairs(moves) do
        count = count + 1 + Games.size(move.continuations)
    end
    return count
end

-- The shape of a tree of moves: each move in coordinate notation with its continuations, without
-- what tells where the game stands, to compare two trees.
function Games.shape(moves)
    local out = {}
    for i, move in ipairs(moves) do
        out[i] = { Rules.moveToUci(move.move), Games.shape(move.continuations) }
    end
    return out
end

-- The Chigorin Ruy Lopez up to 10...c5, in coordinate notation.
Games.CHIGORIN = { "e2e4", "e7e5", "g1f3", "b8c6", "f1b5", "a7a6", "b5a4", "g8f6", "e1g1", "f8e7",
    "f1e1", "b7b5", "a4b3", "d7d6", "c2c3", "e8g8", "h2h3", "c6a5", "b3c2", "c7c5" }

-- The game of the example of E01b, from 11. d4 on: 11. d4 Qc7 12. Nbd2 cxd4 13. cxd4 Nc6 14. Nb3
-- a5, with 12. d5 Nc4 13. a4 (13. b3 Nb6) and 12. a4 Bd7 played after it, in that order; the
-- position shown is the one after 12...Bd7. It starts from the position after 10...c5 as its FEN,
-- or, from_start, from the usual start with the Chigorin played up to there, on game when given
-- (at the usual start).
function Games.notes(from_start, game)
    local chigorin = Games.play(game or assert(Game.new()), unpack(Games.CHIGORIN))
    game = from_start and chigorin or Games.of(Rules.toFen(chigorin:position()))
    Games.play(game, "d2d4", "d8c7", "b1d2", "c5d4", "c3d4", "a5c6", "d2b3", "a6a5")
    Games.play(Games.back(game, 6), "d4d5", "a5c4", "a2a4")
    Games.play(Games.back(game, 1), "b2b3", "c4b6")
    return Games.play(Games.back(game, 4), "a2a4", "c8d7")
end

-- The King's Gambit with two variations one after another: 1. e4 e5 2. f4 exf4 3. Nf3 d5 4. exd5,
-- with 2...d5 3. fxe5 Qf6 4. exf6 Nxf6 instead of 2...exf4 and 3. g3 fxg3 4. hxg3 h5 5. Rxh5 Rxh5
-- instead of 3. Nf3; the position shown is the one after 3. g3.
function Games.twoForks()
    local game = Games.of(nil, "e2e4", "e7e5", "f2f4", "e5f4", "g1f3", "d7d5", "e4d5")
    Games.play(Games.back(game, 4), "d7d5", "f4e5", "d8f6", "e5f6", "g8f6")
    assert(Games.back(game, 5):enter(1))
    Games.play(game, "g2g3", "f4g3", "h2g3", "h7h5", "h1h5", "h8h5")
    return Games.back(game, 5)
end

return Games
