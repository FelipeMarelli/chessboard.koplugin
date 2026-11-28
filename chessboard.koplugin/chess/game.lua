-- A game: a start position, a tree of moves and a cursor on the current position.
--
-- Each node holds the move that leads to it, the position after it, its continuations in the order
-- they were first played (the first is the main one, the others are variations) and the one last
-- walked through. The current line runs from the start along the continuation last walked from
-- each position (the main one where none was): the cursor is always on it.
local Rules = require("chess/rules")

local Game = {}
Game.__index = Game

local function new_node(parent, move, position)
    return { parent = parent, move = move, position = position, children = {} }
end

local function same_move(a, b)
    return a.from == b.from and a.to == b.to and a.promotion == b.promotion
        and a.castle == b.castle
end

-- The start position of a FEN, or nil and why it cannot start a game.
local function start_position(start_fen)
    local position, err = Rules.fromFen(start_fen or Rules.START_FEN)
    if not position then
        return nil, err
    end
    local ok, reason = Rules.validate(position)
    if not ok then
        return nil, reason
    end
    return position
end

-- A game from a FEN, the usual start position when there is none.
function Game.new(start_fen)
    local game = setmetatable({}, Game)
    local ok, err = game:reset(start_fen)
    if not ok then
        return nil, err
    end
    return game
end

-- Starts again from a position, dropping every move and every variation. An invalid FEN changes
-- nothing.
function Game:reset(start_fen)
    local position, err = start_position(start_fen)
    if not position then
        return nil, err
    end
    self.root = new_node(nil, nil, position)
    self.cursor = self.root
    return true
end

function Game:position()
    return self.cursor.position
end

-- The continuation of a node along the current line: the one last walked, else the main one.
local function next_of(node)
    return node.walked or node.children[1]
end

-- The number of a child among the continuations of its node, from 1 (the main one).
local function index_of(node, child)
    for i, each in ipairs(node.children) do
        if each == child then
            return i
        end
    end
end

-- The continuation of a node that plays a legal move, if it has been played there.
local function child_with(node, move)
    for _, child in ipairs(node.children) do
        if same_move(child.move, move) then
            return child
        end
    end
end

-- Adds a continuation to a node, after the ones it has: a legal move and the position after it.
local function append_child(node, move, position)
    local child = new_node(node, move, position)
    node.children[#node.children + 1] = child
    return child
end

-- Adds a continuation to a node, after the ones it has: a move in coordinate notation, legal there
-- and not one of them. The new node, or nil when it is not such a move.
local function add_child(node, uci)
    local move = type(uci) == "string" and Rules.parseUci(node.position, uci)
    local position, legal = nil, nil
    if move then
        position, legal = Rules.apply(node.position, move)
    end
    if not position or child_with(node, legal) then
        return nil
    end
    return append_child(node, legal, position)
end

-- Moves the cursor one step down, to a continuation of the position shown, which becomes the one
-- last walked from it.
local function enter(self, child)
    self.cursor.walked = child
    self.cursor = child
end

-- Plays a legal move from the current position. A move already played there only enters that
-- continuation; another one is added after them, a variation when there were any, and becomes the
-- current line.
function Game:play(move)
    local position, legal = Rules.apply(self.cursor.position, move)
    if not position then
        return nil, legal
    end
    enter(self, child_with(self.cursor, legal) or append_child(self.cursor, legal, position))
    return true
end

function Game:canBack()
    return self.cursor.parent ~= nil
end

function Game:canForward()
    return self.cursor.children[1] ~= nil
end

function Game:back()
    if not self:canBack() then
        return false
    end
    self.cursor = self.cursor.parent
    return true
end

-- One step along the current line: it never stops at a fork.
function Game:forward()
    if not self:canForward() then
        return false
    end
    enter(self, next_of(self.cursor))
    return true
end

function Game:toStart()
    local moved = self:canBack()
    self.cursor = self.root
    return moved
end

-- To the end of the current line.
function Game:toEnd()
    local moved = false
    while self:forward() do
        moved = true
    end
    return moved
end

-- The closest position before the current one with more than one continuation, or nil.
local function fork_behind(self)
    local node = self.cursor.parent
    while node and #node.children < 2 do
        node = node.parent
    end
    return node
end

-- True when some position before the current one has more than one continuation.
function Game:canBackToFork()
    return fork_behind(self) ~= nil
end

-- Goes back to the closest position before the current one that has more than one continuation;
-- from there, again, to the one before it. False when there is none.
function Game:backToFork()
    local fork = fork_behind(self)
    if not fork then
        return false
    end
    self.cursor = fork
    return true
end

-- The move that led to a node, with its move number, the color that played it and its notation
-- (see rules.san), worked out the first time it is asked for. Nil for the root.
local function move_of(node)
    if not node.parent then
        return nil
    end
    local before = node.parent.position
    if not node.san then
        node.san = Rules.san(before, node.move)
    end
    return { move = node.move, number = before.fullmove, color = before.turn, san = node.san }
end

-- The move that led to the current position (see move_of), or nil at the start.
function Game:lastMove()
    return move_of(self.cursor)
end

-- The continuations of the current position, each as lastMove gives it, the main one first and the
-- others in the order they were played; and the number of the one of the current line among them
-- (0 when there is none).
function Game:continuations()
    local list = {}
    for i, child in ipairs(self.cursor.children) do
        list[i] = move_of(child)
    end
    return list, index_of(self.cursor, next_of(self.cursor)) or 0
end

-- Enters a continuation of the current position by its number (see continuations), which becomes
-- the current line. False when there is no such continuation.
function Game:enter(index)
    local child = self.cursor.children[index]
    if not child then
        return false
    end
    enter(self, child)
    return true
end

-- The node of the move closest behind the cursor, the move that led to it included, that is not
-- the main continuation of its position: where the variation the cursor is in starts. Nil on the
-- main line.
local function variation_start(self)
    local node = self.cursor
    while node.parent and node.parent.children[1] == node do
        node = node.parent
    end
    return node.parent and node or nil
end

-- True when the current position is in a variation (see deleteVariation).
function Game:canDeleteVariation()
    return variation_start(self) ~= nil
end

-- How many moves there are from a node on, its own included: all of its continuations, and theirs.
local function size_of(node)
    local count, pending = 0, { node }
    while #pending > 0 do
        local each = table.remove(pending)
        count = count + 1
        for _, child in ipairs(each.children) do
            pending[#pending + 1] = child
        end
    end
    return count
end

-- How many moves the game has, those of every variation included.
function Game:size()
    return size_of(self.root) - 1
end

-- The variation the current position is in (see deleteVariation): its first moves, up to count,
-- from the one that starts it along the main continuation of each position, each as lastMove
-- gives it; and size, how many moves deleting it deletes, those of the variations inside it
-- included. Nil on the main line.
function Game:variation(count)
    local start = variation_start(self)
    if not start then
        return nil
    end
    local moves, node = {}, start
    while node and #moves < count do
        moves[#moves + 1] = move_of(node)
        node = node.children[1]
    end
    return { moves = moves, size = size_of(start) }
end

-- Deletes the variation the current position is in: the move closest behind it that is not the
-- main continuation of its position, with everything after it. The position it started from
-- becomes the current one; its current line goes back to the main continuation if it went along
-- the variation. False on the main line.
function Game:deleteVariation()
    local start = variation_start(self)
    if not start then
        return false
    end
    local fork = start.parent
    table.remove(fork.children, index_of(fork, start))
    if fork.walked == start then
        fork.walked = nil
    end
    self.cursor = fork
    return true
end

-- The last moves, up to count, that led to the current position, oldest first, each as lastMove
-- gives it. Empty at the start.
function Game:recentMoves(count)
    local list = {}
    local node = self.cursor
    while node.parent and #list < count do
        list[#list + 1] = move_of(node)
        node = node.parent
    end
    for i = 1, math.floor(#list / 2) do
        list[i], list[#list + 1 - i] = list[#list + 1 - i], list[i]
    end
    return list
end

-- The moves of the current line after the current position, up to count, in order, each as
-- lastMove gives it. Empty at the end of the line.
function Game:nextMoves(count)
    local list = {}
    local node = next_of(self.cursor)
    while node and #list < count do
        list[#list + 1] = move_of(node)
        node = next_of(node)
    end
    return list
end

-- The nodes of the current line: those from the start to the cursor and those after it, along the
-- continuation last walked from each position, as a set.
local function current_line(self)
    local set = {}
    local node = self.cursor
    while node do
        set[node] = true
        node = node.parent
    end
    node = next_of(self.cursor)
    while node do
        set[node] = true
        node = next_of(node)
    end
    return set
end

-- The whole tree of moves, to read: the continuations of the start position, the main one first
-- and the others in the order they were played; each one as lastMove gives it, with on_line when
-- it is on the current line, current when it led to the position shown, and continuations, those
-- of the position after it in the same form. Built without recursion, for lines of any length.
function Game:tree()
    local line, tree = current_line(self), {}
    local pending = { { self.root, tree } }
    while #pending > 0 do
        local node, list = unpack(table.remove(pending))
        for i, child in ipairs(node.children) do
            local move = move_of(child)
            move.on_line = line[child]
            move.current = child == self.cursor or nil
            move.continuations = {}
            list[i] = move
            pending[#pending + 1] = { child, move.continuations }
        end
    end
    return tree
end

-- The FEN of the position the game started from.
function Game:startFen()
    return Rules.toFen(self.root.position)
end

local function uci_of(node)
    return Rules.moveToUci(node.move, node.parent.position)
end

-- How many moves from the start a node is.
local function depth_of(node)
    local depth = 0
    while node.parent do
        depth, node = depth + 1, node.parent
    end
    return depth
end

-- The current line as serialize gives a game of one line: the start FEN, its moves in coordinate
-- notation, and the cursor as the number of moves played from the start.
function Game:line()
    local moves = {}
    local node = next_of(self.root)
    while node do
        moves[#moves + 1] = uci_of(node)
        node = next_of(node)
    end
    return { start = self:startFen(), moves = moves, cursor = depth_of(self.cursor) }
end

-- Saved form ------------------------------------------------------------------------------------
--
-- A line is a table { moves, variations, walked }: moves, in coordinate notation, from its first
-- one along the main continuation of each position; variations, the lines that leave it, each with
-- at, the number of the move of the line it is played instead of, in order (by at, and in the order
-- they were played); walked, the positions of the line whose continuation last walked is not the
-- main one, as { at, continuation }: the position before the move at, and the number of that
-- continuation there (2 for the first variation at that move). The game is the line of its main
-- moves with start (its FEN) and two cursors: ply, the moves from the start to the current
-- position along the current line, and cursor, the moves along the main line to the current
-- position, or to where the line it is in leaves the main line. A game of one line has no
-- variations, walked nor ply, as before there were variations (D5).

-- The line from first, a continuation of a position, along the main continuation of each one.
-- with_fork: the other continuations of that position are variations of the line too, at its first
-- move, as for the main line of the game.
local function line_from(first, with_fork)
    local line = { moves = {}, variations = {}, walked = {} }
    local node = first
    while node do
        local at = #line.moves + 1
        line.moves[at] = uci_of(node)
        local before = node.parent
        if node ~= first or with_fork then
            for k = 2, #before.children do
                local variation = line_from(before.children[k])
                variation.at = at
                line.variations[#line.variations + 1] = variation
            end
            local walked = index_of(before, next_of(before))
            if walked > 1 then
                line.walked[#line.walked + 1] = { at = at, continuation = walked }
            end
        end
        node = node.children[1]
    end
    return line
end

-- The moves along the main line to the cursor, or to where the line of the cursor leaves it.
local function main_cursor(self)
    local node, on_main = self.cursor, self.cursor
    while node.parent do
        if node.parent.children[1] ~= node then
            on_main = node.parent
        end
        node = node.parent
    end
    return depth_of(on_main)
end

-- A plain table to save (see Saved form above).
function Game:serialize()
    local data = { start = self:startFen(), moves = {}, cursor = main_cursor(self) }
    local first = self.root.children[1]
    if not first then
        return data
    end
    local line = line_from(first, true)
    data.moves = line.moves
    if #line.variations > 0 then
        data.variations, data.walked = line.variations, line.walked
        data.ply = depth_of(self.cursor)
    end
    return data
end

-- A whole number from 0 to most.
local function is_count(value, most)
    return type(value) == "number" and value % 1 == 0 and value >= 0 and value <= most
end

-- The node of the position before the move at of a line, from the nodes of its positions; nil when
-- the line has no such move.
local function before_move(nodes, at)
    return is_count(at, #nodes) and at > 0 and nodes[at - 1] or nil
end

-- Builds a saved line on the tree from node: its moves, the first one added after the
-- continuations node has, then its variations and the continuations last walked. True, or nil and
-- why it cannot be read.
local function build_line(node, line)
    if type(line) ~= "table" or type(line.moves) ~= "table" or #line.moves == 0 then
        return nil, "line"
    end
    local nodes = { [0] = node }
    for index, uci in ipairs(line.moves) do
        local child = add_child(nodes[index - 1], uci)
        if not child then
            return nil, "move " .. index .. ": " .. tostring(uci)
        end
        nodes[index] = child
    end
    for _, variation in ipairs(line.variations or {}) do
        local before = type(variation) == "table" and before_move(nodes, variation.at)
        if not before then
            return nil, "variation"
        end
        local ok, err = build_line(before, variation)
        if not ok then
            return nil, err
        end
    end
    for _, walked in ipairs(line.walked or {}) do
        local before = type(walked) == "table" and before_move(nodes, walked.at)
        local child = before and before.children[walked.continuation]
        if not child then
            return nil, "walked continuation"
        end
        before.walked = child
    end
    return true
end

-- The game a table from serialize stands for, or nil and why it cannot be read.
function Game.deserialize(data)
    if type(data) ~= "table" or type(data.start) ~= "string" or type(data.moves) ~= "table" then
        return nil, "invalid game data"
    end
    local game, err = Game.new(data.start)
    if not game then
        return nil, err
    end
    if #data.moves > 0 or data.variations then
        local ok, line_err = build_line(game.root, data)
        if not ok then
            return nil, "invalid " .. line_err
        end
    end
    if not is_count(data.cursor, #data.moves) then
        return nil, "invalid cursor"
    end
    local ply = data.ply or data.cursor
    if not is_count(ply, math.huge) then
        return nil, "invalid ply"
    end
    for _ = 1, ply do
        if not game:forward() then
            return nil, "invalid ply"
        end
    end
    return game
end

return Game
