-- The tree of moves written to be read: split, as indented lines, each variation on lines of its
-- own under the move it is played instead of; floating, the current line with marks where it has
-- alternatives and where the variation shown starts.
--
-- The tree is what game:tree() gives: the continuations of the start position, the main one
-- first, each a move as game:lastMove() gives it with on_line (on the current line), current (the
-- move that led to the position shown) and its own continuations. Lines are made of the parts of
-- model/notation.lua, as wide as width_of says each one is.
local Notation = require("model/notation")

local Tree = {}

-- Whether some position of a tree has more than one continuation.
function Tree.hasVariations(moves)
    local pending = { moves }
    while #pending > 0 do
        local list = table.remove(pending)
        if #list > 1 then
            return true
        end
        if list[1] then
            pending[#pending + 1] = list[1].continuations
        end
    end
    return false
end

-- The lines of a tree as a book's notes run, each { depth, moves, blocks }: the main line, broken
-- after each move that has alternatives; under it, each alternative on a line of its own, one
-- depth further in, with its own alternatives under it in the same way; then the line it left
-- goes on on a new line at its own depth. blocks has, for each depth from 1 to the line's, whether
-- the variation the line is inside at that depth is on the current line; starts, whether the line
-- is the first of its variation.
local function lines_of(moves)
    local out = {}
    local function add(list, k, blocks)
        local function new_line()
            return { depth = #blocks, moves = {}, blocks = blocks }
        end
        local line = new_line()
        line.starts = #blocks > 0
        while list[k] do
            local move = list[k]
            line.moves[#line.moves + 1] = move
            if k == 1 and #list > 1 then
                out[#out + 1] = line
                for j = 2, #list do
                    local inner = { unpack(blocks) }
                    inner[#inner + 1] = list[j].on_line or false
                    add(list, j, inner)
                end
                line = new_line()
            end
            list, k = move.continuations, 1
        end
        if #line.moves > 0 then
            out[#out + 1] = line
        end
    end
    add(moves, 1, {})
    return out
end

-- A move of the tree as model/notation.lua writes it: lighter when off the current line.
local function written(move)
    return { san = move.san, number = move.number, color = move.color,
        off_line = not move.on_line or nil }
end

-- The moves of a line as notation writes them, and the number of the current one among them.
local function written_line(line)
    local list, current = {}, nil
    for i, move in ipairs(line.moves) do
        list[i] = written(move)
        current = move.current and i or current
    end
    return list, current
end

-- The deepest of some lines, and the width of their widest move, written with its number.
local function extent(lines, numbered, width_of)
    local deepest, widest = 0, 0
    for _, line in ipairs(lines) do
        deepest = math.max(deepest, line.depth)
        for _, move in ipairs(line.moves) do
            widest = math.max(widest, Notation.width(Notation.parts({ move }, numbered), width_of))
        end
    end
    return deepest, widest
end

-- The indent step and the deepest depth that still indents, so that a line at any depth keeps
-- room for the widest move: step while it fits; smaller, down to half of it (or to least, when
-- that is more: the room a bar takes before the text), when the deepest line would not leave that
-- room; and at that, no deeper than leaves that room.
function Tree.indent(step, deepest, room, widest, least)
    local free = room - widest
    if deepest == 0 or free <= 0 then
        return { step = step, depth = 0 }
    end
    least = math.max(math.ceil(step / 2), least or 0)
    local fitting = math.min(step, math.floor(free / deepest))
    if fitting >= least then
        return { step = fitting, depth = deepest }
    end
    return { step = least, depth = math.min(deepest, math.floor(free / least)) }
end

-- Whether some parts are of the current move.
local function has_current(parts)
    for _, part in ipairs(parts) do
        if part.current then
            return true
        end
    end
    return false
end

-- No bars: the lines of a tree drawn with their indent alone.
local NO_BAR = { width = 0, gap = 0 }

-- The bars of a row of a line of the tree as Tree.lines gives them: one for each depth it is
-- indented to, right before the text of that depth, a gap away; the one of its own depth starts
-- on the first row of the first line of its variation.
local function bars_of(line, indent, bar, first_row)
    local bars = {}
    if bar.width > 0 then
        for depth = 1, math.min(line.depth, indent.depth) do
            bars[depth] = { x = depth * indent.step - bar.gap - bar.width, w = bar.width,
                on_line = line.blocks[depth],
                starts = first_row and line.starts and depth == line.depth or nil }
        end
    end
    return bars
end

-- Every line of a tree, as it is drawn room wide: { indent, parts, bars }, indent in pixels, each
-- line of the tree cut between moves into lines no wider than room once indented (see
-- Notation.wrap); and the number of the line with the current move (1 when there is none, at the
-- start). Each line of the tree starts with the number of its first move, Black's with an
-- ellipsis; the parts of the current move carry current = true, and those of the moves off the
-- current line off_line = true. step: the indent of a depth, made smaller in a narrow room (see
-- Tree.indent). bar = { width, gap } (none when nil): each variation has a bar on its left, from
-- its first line to its last, the lines of the variations inside it included, bar.gap before the
-- text of its depth; bars = { { x, w, on_line, starts }, ... } has those of the line, the outer
-- first, x from the left of the room, on_line when the variation is on the current line and
-- starts on the first line of the variation. Bars of lines one under another join, but for the
-- start of another variation.
function Tree.lines(moves, numbered, width_of, room, step, bar)
    bar = bar or NO_BAR
    local lines = lines_of(moves)
    local deepest, widest = extent(lines, numbered, width_of)
    local indent = Tree.indent(step, deepest, room, widest, bar.width + bar.gap)
    local rows, current = {}, 1
    for _, line in ipairs(lines) do
        local x = math.min(line.depth, indent.depth) * indent.step
        local written_moves, current_move = written_line(line)
        local parts = Notation.parts(written_moves, numbered, current_move)
        for i, row in ipairs(Notation.wrap(parts, width_of, room - x)) do
            rows[#rows + 1] = { indent = x, parts = row, bars = bars_of(line, indent, bar, i == 1) }
            current = has_current(row) and #rows or current
        end
    end
    return rows, current
end

-- The first of rows lines shown out of count, so that the line current shows with at least one
-- line before it when there is one, and no line is left empty below: first, the one shown before,
-- when that still does it, else the nearest that does (1 when none was shown).
function Tree.window(count, current, rows, first)
    if count <= rows then
        return 1
    end
    local least = math.max(1, current - rows + 1)
    local most = math.min(count - rows + 1, rows > 1 and current - 1 or current)
    return math.max(least, math.min(math.max(least, most), first or 1))
end

-- The current line of a tree as the strip under the board writes it: its moves, with opens on the
-- first move of the variation the position shown is in (the closest move behind it, or the one
-- that led to it, that is not the main continuation of its position) and marked on every other
-- one that has alternatives, as the parenthesis already says so; and the number of the move that
-- led to the position shown (0 at the start).
function Tree.currentLine(moves)
    local line, current, starts = {}, 0, {}
    local list = moves
    while list do
        local k = 1
        while list[k] and not list[k].on_line do
            k = k + 1
        end
        local move = list[k]
        if not move then
            break
        end
        local shown = { move = move.move, san = move.san, number = move.number,
            color = move.color, marked = #list > 1 or nil }
        line[#line + 1] = shown
        starts[#line] = k > 1
        current = move.current and #line or current
        list = move.continuations
    end
    for i = current, 1, -1 do
        if starts[i] then
            line[i].opens, line[i].marked = true, nil
            break
        end
    end
    return line, current
end

return Tree
