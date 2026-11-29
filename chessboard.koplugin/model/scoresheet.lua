-- The moves of a game as the window shows them: the chips of a fork, the moves of the current
-- line for the strip under the board, and the lines of the room of the moves, worked out for the
-- position shown and kept until it changes. model/session.lua owns one and asks it.
local Notation = require("model/notation")
local Rules = require("chess/rules")
local Tree = require("model/tree")

local Scoresheet = {}
Scoresheet.__index = Scoresheet

-- The most moves the strip can show: more than fit in the widest window, or in the lines of moves
-- beside the board while split.
local NOTATION_MOVES = 40

-- chips_shown: whether the chips of the position shown, when it is a fork, are shown (see chips);
-- a game given on a fork does not show them. first_line: the first line of the tree shown, kept
-- across positions so that the lines do not jump while the current one stays among them (see
-- settleLines); nil until lines are settled.
function Scoresheet.new(game)
    return setmetatable({ game = game, chips_shown = false }, Scoresheet)
end

-- A new game started, from the start position or another one: its chips are hidden, and the tree
-- shown in the room of the moves starts again from its first line.
function Scoresheet:started()
    self.chips_shown = false
    self.first_line = nil
    self.kept = nil
end

-- After the position shown changed: shows the chips of a fork or not, by how it was reached.
-- Going on (forward, playing a move, a chip, the fork button, a cut) shows them; going back does
-- not, so that stepping back along the line does not look like a call to choose a move. What was
-- worked out for the position before is dropped (see kept).
function Scoresheet:moved(shows_chips)
    self.chips_shown = shows_chips
    self.kept = nil
end

-- What is worked out for the position shown, kept until it changes, as the layout and the drawing
-- ask for it on every placing and every paint: its chips, its tree of moves, its moves for the
-- strip and the lines of moves drawn last. The game only changes its tree when the position shown
-- changes too (see moved; a position given by the game is another table after it started again).
local function kept(self)
    local position = self.game:position()
    if not self.kept or self.kept.position ~= position then
        self.kept = { position = position }
    end
    return self.kept
end

-- The tree of moves of the game (see game:tree), kept for the position shown.
local function tree_of(self)
    local now = kept(self)
    now.tree = now.tree or self.game:tree()
    return now.tree
end

-- Whether the moves of the game are written with their numbers: only when it started from the
-- usual position, as the book's would not match otherwise.
function Scoresheet:isNumbered()
    return self.game:startFen() == Rules.START_FEN
end

-- The chips of the position shown as chips gives them when shown, or nil off a fork, kept for the
-- position shown (false there off a fork).
local function fork_chips(self)
    local now = kept(self)
    if now.chips == nil then
        local moves, current = self.game:continuations()
        now.chips = #moves > 1
            and { moves = moves, current = current, numbered = self:isNumbered() } or false
    end
    return now.chips or nil
end

-- Whether the fork button shows the hidden chips of the position shown, instead of going back.
function Scoresheet:hidesChips()
    return not self.chips_shown and fork_chips(self) ~= nil
end

-- Shows the chips of the position shown, hidden until now.
function Scoresheet:showChips()
    self.chips_shown = true
end

-- Whether the fork button does something: shows the hidden chips of the position shown, or goes
-- back to a fork behind it.
function Scoresheet:canFork()
    return self:hidesChips() or self.game:canBackToFork()
end

-- The chips of the position shown when it is a fork: { moves, current, numbered }, the
-- continuations as game:continuations gives them, the number of the one of the current line and
-- whether to write move numbers. Nil off a fork and when hidden: a fork reached going back, or the
-- one of a game just given, shows none until the fork button shows them.
function Scoresheet:chips()
    if not self.chips_shown then
        return nil
    end
    return fork_chips(self)
end

-- The moves of the current line around the position shown, for the strip under the board (see
-- model/notation.lua), kept for the position shown: the last ones up to it and the next ones,
-- each one with alternatives marked and the first of the variation the position shown is in
-- opening it (see Tree.currentLine), current the index of the one that led to it (0 at the
-- start), with move numbers only when the game started from the usual position.
function Scoresheet:notation()
    local now = kept(self)
    if not now.notation then
        local line, current = Tree.currentLine(tree_of(self))
        local first = math.max(1, current - NOTATION_MOVES + 1)
        now.notation = { moves = { unpack(line, first, math.min(#line, current + NOTATION_MOVES)) },
            current = current - first + 1, numbered = self:isNumbered() }
    end
    return now.notation
end

-- What tells one room of the moves from another, for the lines kept for it.
local function room_key(room)
    local bar = room.bar or {}
    return table.concat({ room.width, room.rows, room.indent or 0, tostring(room.tree),
        bar.width or 0, bar.gap or 0 }, ",")
end

-- The lines of moves a room of the moves shows (see notationLines), and the first line of the
-- tree shown when it shows the tree, from first, the one shown before (see Tree.window).
local function lines_for(self, width_of, room, first)
    local list, moves = {}, tree_of(self)
    if room.tree and Tree.hasVariations(moves) then
        local all, current = Tree.lines(moves, self:isNumbered(), width_of, room.width,
            room.indent, room.bar)
        first = Tree.window(#all, current, room.rows, first)
        return { unpack(all, first, first + room.rows - 1) }, first
    end
    local notation = self:notation()
    for i, parts in ipairs(Notation.lines(notation.moves, notation.numbered, width_of,
            room.width, room.rows, notation.current)) do
        list[i] = { indent = 0, parts = parts, bars = {} }
    end
    return list, first
end

-- Settles the lines of moves a room of the moves shows after a change (see notationLines): the
-- first line of the tree shown moves only when the current one would leave the lines shown, and
-- the lines are kept for the position shown and the room until either changes. Called when
-- something changed, before the window is painted; returns the lines.
function Scoresheet:settleLines(width_of, room)
    local list, first = lines_for(self, width_of, room, self.first_line)
    self.first_line = first
    kept(self).lines = { key = room_key(room), width_of = width_of, list = list }
    return list
end

-- The lines of moves the room of the moves shows, each { indent, parts, bars } as model/tree.lua
-- gives them: in room.rows lines room.width wide, parts as wide as width_of says. With room.tree,
-- the tree of moves, indented by room.indent a depth, with the bars of its variations room.bar =
-- { width, gap } (see Tree.lines), in whole lines around the one with the current move: those
-- shown before while it stays among them (see Tree.window). Else, and for a game with no
-- variations, the moves of the current line that fit (see Notation.lines). It changes nothing, to
-- be called while painting: the lines settled for the position shown and the room (see
-- settleLines), or else worked out from the first line settled last.
function Scoresheet:notationLines(width_of, room)
    local now = self.kept
    local settled = now and now.position == self.game:position() and now.lines
    if settled and settled.key == room_key(room) and settled.width_of == width_of then
        return settled.list
    end
    return (lines_for(self, width_of, room, self.first_line))
end

return Scoresheet
