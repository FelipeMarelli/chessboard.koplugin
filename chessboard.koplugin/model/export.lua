-- The game as PGN, and as a link that opens it on the lichess analysis board.
--
-- lichess takes a game in the path of /analysis/pgn/ (lila's UserAnalysis.pgn): it decodes the
-- path, turns "_" and "+" into spaces, and reads the PGN in the browser, start position from the
-- FEN header included. A "#ply" after it opens the board at that ply, counted from the usual start
-- position, and without it at the end of the game.
local Rules = require("chess/rules")

local Export = {}

Export.LICHESS = "https://lichess.org/analysis/pgn/"

-- PGN's mark for a game with no result yet.
local NO_RESULT = "*"

-- Characters a path takes as they are; every other one but the space is percent encoded.
local PLAIN = "[%w%-%./~]"

-- The moves of the current line of a game from its start position, each as game:lastMove gives
-- it, and the line as game:line gives it: the one the strip shows, without the variations off it,
-- so that the link does not grow with them.
local function line(game)
    local data = game:line()
    local position = assert(Rules.fromFen(data.start))
    local moves = {}
    for _, uci in ipairs(data.moves) do
        local move = assert(Rules.parseUci(position, uci))
        moves[#moves + 1] = { move = move, number = position.fullmove, color = position.turn,
            san = assert(Rules.san(position, move)) }
        position = assert(Rules.apply(position, move))
    end
    return moves, data
end

-- The words of some moves in SAN, numbered as in a book: White's with "12.", Black's with "12..."
-- when it opens them. Without checks, "+" and "#" are left out.
local function words_of(moves, checks)
    local words = {}
    for index, move in ipairs(moves) do
        if move.color == "w" then
            words[#words + 1] = move.number .. "."
        elseif index == 1 then
            words[#words + 1] = move.number .. "..."
        end
        local san = Rules.sanString(move.san)
        words[#words + 1] = checks and san or (san:gsub("[+#]$", ""))
    end
    return words
end

-- Some moves, each as game:lastMove gives it, in plain text as the PGN of lichess writes them,
-- checks included: "3. g3 fxg3 4. hxg3".
function Export.movetext(moves)
    return table.concat(words_of(moves, true), " ")
end

-- The PGN of a line: the headers of its start position when it is not the usual one, then the
-- moves and no result.
local function pgn_of(start, moves, checks)
    local words = words_of(moves, checks)
    words[#words + 1] = NO_RESULT
    local text = table.concat(words, " ")
    if start == Rules.START_FEN then
        return text
    end
    return '[SetUp "1"]\n[FEN "' .. start .. '"]\n\n' .. text
end

-- The PGN of the whole current line of a game, with no result.
function Export.pgn(game)
    local moves, data = line(game)
    return pgn_of(data.start, moves, true)
end

-- Text as a path: spaces as "_", the rest that a path cannot hold percent encoded.
local function as_path(text)
    return (text:gsub(" ", "_"):gsub("[^_]", function(char)
        if char:match(PLAIN) then
            return char
        end
        return string.format("%%%02X", char:byte())
    end))
end

-- The ply of the current position counted from the usual start position, as lichess counts it.
local function ply(start, cursor)
    local position = assert(Rules.fromFen(start))
    return (position.fullmove - 1) * 2 + (position.turn == "b" and 1 or 0) + cursor
end

-- The link that opens the whole current line of a game on the lichess analysis board, at the
-- current position; nil and why when it is longer than max characters.
function Export.lichessUrl(game, max)
    local moves, data = line(game)
    local url = Export.LICHESS .. as_path(pgn_of(data.start, moves, false))
        .. "#" .. ply(data.start, data.cursor)
    if #url > max then
        return nil, "The game is too long for a QR code."
    end
    return url
end

return Export
