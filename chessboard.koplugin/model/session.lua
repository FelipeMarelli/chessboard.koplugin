-- What the reader does with the board and what has to be drawn for it: selecting a piece, moving
-- it with a second tap, and the marks that go with that.
local Editor = require("model/editor")
local Export = require("model/export")
local Notation = require("model/notation")
local Rules = require("chess/rules")
local Tree = require("model/tree")

local Session = {}
Session.__index = Session

-- chips_shown: whether the chips of the position shown, when it is a fork, are shown (see
-- Session:chips); a game given on a fork does not show them.
function Session.new(game)
    return setmetatable({ game = game, is_flipped = false, is_dark = false, chips_shown = false },
        Session)
end

-- Switches between the window drawn light and drawn dark. Returns whether it changed.
function Session:toggleDark()
    self.is_dark = not self.is_dark
    return true
end

function Session:isDark()
    return self.is_dark
end

function Session:flip()
    self.is_flipped = not self.is_flipped
end

function Session:flipped()
    return self.is_flipped
end

local function select(self, sq, moves)
    self.selected, self.moves = sq, moves
end

local function clear_selection(self)
    select(self, nil, nil)
end

-- A piece letter ("k", "q", ...) in a color.
local function colored(letter, color)
    return color == "w" and letter:upper() or letter:lower()
end

-- The legal moves of the piece on a square, when it is one of the side to move and has any.
local function movable(position, sq)
    local piece = Rules.pieceAt(position, sq)
    if not piece or Rules.colorOf(piece) ~= Rules.turn(position) then
        return nil
    end
    local moves = Rules.legalMovesFrom(position, sq)
    return #moves > 0 and moves or nil
end

-- The selected piece's move to a square, if it has one. A promotion has one move per piece; the
-- first stands for them all.
local function move_to(self, sq)
    for _, move in ipairs(self.moves or {}) do
        if move.to == sq then
            return move
        end
    end
end

-- What tapSquare and choosePromotion answer.
local function answer(changed, played, needs_promotion)
    return { changed = changed, played = played, needs_promotion = needs_promotion or false }
end

-- Drops the selected piece and the promotion waiting for its piece, if any.
local function forget_choice(self)
    clear_selection(self)
    self.pending = nil
end

-- A new game started: the tree shown in the room of the moves starts again from its first line.
-- first_line, the first line of the tree shown, is kept across positions so that the lines do not
-- jump while the current one stays among them (see settleLines); it is forgotten only here, on a
-- reset and when the game starts from an edited position, and is nil in a new session.
local function started(self)
    self.first_line = nil
end

-- After the position shown changed: drops the selection and a pending promotion, and shows the
-- chips of a fork or not, by how it was reached. Going on (forward, playing a move, a chip, the
-- fork button, a cut) shows them; going back does not, so that stepping back along the line does
-- not look like a call to choose a move. What was worked out for the position before is dropped
-- (see kept).
local function moved(self, shows_chips)
    forget_choice(self)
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

local function play(self, move)
    assert(self.game:play(move))
    moved(self, true)
    return answer(true, move)
end

-- The pieces a pawn can become, in the order lichess offers them.
local PROMOTION_PIECES = { "q", "n", "r", "b" }

-- A promotion waiting for its piece: the move, and the pieces to choose from in a column of
-- squares, from the one the pawn goes to towards the middle of the board.
local function pending_promotion(move, color)
    local file, rank = Rules.fileOf(move.to), Rules.rankOf(move.to)
    local toward_middle = rank == 8 and -1 or 1
    local choices = {}
    for i, letter in ipairs(PROMOTION_PIECES) do
        choices[i] = { square = Rules.square(file, rank + (i - 1) * toward_middle),
            piece = colored(letter, color) }
    end
    return { from = move.from, to = move.to, choices = choices }
end

-- The piece of the promotion offered on a square, if any.
local function choice_on(pending, sq)
    for _, choice in ipairs(pending.choices) do
        if choice.square == sq then
            return choice.piece:lower()
        end
    end
end

-- Editing the start position (see model/editor.lua). The color button chooses at once the color
-- of the pieces to put and the side to move, so the editor's turn is that color.

function Session:isEditing()
    return self.editor ~= nil
end

-- Starts editing from the position shown; the game is left as it is until editing ends. The board
-- shows White at the bottom while editing, and turns back to how it was when editing ends.
function Session:startEdit()
    forget_choice(self)
    self.editor = Editor.new(self.game:position())
    self.flipped_before_edit = self.is_flipped
    self.is_flipped = false
    return true
end

-- The trash of the editor: puts the usual start position, and on it, empties the board.
-- Returns whether it changed.
function Session:clearBoard()
    local editor = self.editor
    if editor:isStart() then
        return editor:clear()
    end
    return editor:setStart()
end

-- Switches the color of the pieces to put, which is also the side to move.
function Session:toggleColor()
    local editor = self.editor
    local color = editor:turn() == "w" and "b" or "w"
    editor:setTurn(color)
    local piece = editor:tool()
    if piece and piece ~= Editor.ERASER then
        editor:setTool(colored(piece, color))
    end
    return true
end

-- Chooses the eraser, to empty squares. Returns whether it changed.
function Session:chooseEraser()
    return self.editor:setTool(Editor.ERASER)
end

-- Chooses the piece to put: "k", "q", "r", "b", "n" or "p". Returns whether it changed.
function Session:choosePiece(letter)
    return self.editor:setTool(colored(letter, self.editor:turn()))
end

-- The buttons of the editor's tools, by id, and what each one chooses: a piece or the eraser.
local TOOL_BUTTONS = {
    king = "k", queen = "q", rook = "r", bishop = "b", knight = "n", pawn = "p",
    erase = Editor.ERASER,
}

-- The ids of the buttons that choose a tool of the editor.
function Session.toolButtons()
    local ids = {}
    for id in pairs(TOOL_BUTTONS) do
        ids[#ids + 1] = id
    end
    table.sort(ids)
    return ids
end

-- Chooses the tool of a button of the editor, by its id. Returns whether it changed.
function Session:chooseTool(id)
    local tool = TOOL_BUTTONS[id]
    if tool == Editor.ERASER then
        return self:chooseEraser()
    end
    return self:choosePiece(tool)
end

-- The piece each piece button of the editor puts now, in the color chosen; and the tool buttons
-- not chosen while another one is, so that the chosen one stands out.
local function tools_view(editor)
    local pieces, unchosen, chosen = {}, {}, editor:tool()
    for id, tool in pairs(TOOL_BUTTONS) do
        local put = tool == Editor.ERASER and tool or colored(tool, editor:turn())
        pieces[id] = put ~= Editor.ERASER and put or nil
        unchosen[id] = (chosen ~= nil and put ~= chosen) or nil
    end
    return pieces, unchosen
end

-- Ends editing: when the position was changed and is valid, the game starts from it; else the
-- game and its line stay as they were. The board turns back as it was. False when there was
-- nothing being edited.
function Session:finishEdit()
    local editor = self.editor
    if not editor then
        return false
    end
    self.editor = nil
    self.is_flipped = self.flipped_before_edit
    local position = editor:isChanged() and editor:result()
    if position then
        assert(self.game:reset(Rules.toFen(position)))
        self.chips_shown = false
        started(self)
    end
    return true
end

-- A tap on a square of the board. It selects a piece of the side to move, plays the selected
-- one to a legal target, or clears the selection. A move that promotes waits for the piece:
-- meanwhile a tap on a piece offered completes it, and a tap anywhere else cancels it.
function Session:tapSquare(sq)
    if self.editor then
        return answer(self.editor:tapSquare(sq))
    end
    if self.pending then
        local letter = choice_on(self.pending, sq)
        if letter then
            return self:choosePromotion(letter)
        end
        return answer(self:cancelPromotion())
    end
    local move = move_to(self, sq)
    if move and move.promotion then
        clear_selection(self)
        self.pending = pending_promotion(move, Rules.turn(self.game:position()))
        return answer(true, nil, true)
    elseif move then
        return play(self, move)
    end
    local moves = sq ~= self.selected and movable(self.game:position(), sq)
    if moves then
        select(self, sq, moves)
        return answer(true)
    elseif self.selected then
        clear_selection(self)
        return answer(true)
    end
    return answer(false)
end

-- Completes a pending promotion with a piece: "q", "r", "b" or "n".
function Session:choosePromotion(letter)
    local pending = self.pending
    if not pending then
        return answer(false)
    end
    return play(self, { from = pending.from, to = pending.to, promotion = letter })
end

-- Drops a pending promotion: the pawn stays where it was and no move is played. Returns whether
-- there was one.
function Session:cancelPromotion()
    if not self.pending then
        return false
    end
    self.pending = nil
    return true
end

function Session:isPromoting()
    return self.pending ~= nil
end

-- Ends what was left going: an edit of the start position (see finishEdit) and a promotion waiting
-- for its piece. Returns whether either was going.
function Session:interrupt()
    local edited = self:finishEdit()
    local promoting = self:cancelPromotion()
    return edited or promoting
end

-- True when a reset would change nothing: the usual start position, no moves, nothing chosen.
local function is_fresh(self)
    local saved = self.game:serialize()
    return saved.start == Rules.START_FEN and #saved.moves == 0 and not self.selected
        and not self.pending
end

-- The question to ask before reset, as deletion words its own: text, the i18n key, with %1 for
-- count, how many moves reset deletes, those of every variation included, in the singular or the
-- plural. Nil when the game has no moves: then reset deletes none, and does not ask.
function Session:resetting()
    local count = self.game:size()
    if count == 0 then
        return nil
    end
    return {
        text = count == 1 and "Start over? The game's %1 move is deleted."
            or "Start over? The game's %1 moves are deleted.",
        count = count,
    }
end

-- Starts again from the usual start position, dropping every move, the selection and a pending
-- promotion. Returns whether anything changed.
function Session:reset()
    if is_fresh(self) then
        return false
    end
    assert(self.game:reset())
    moved(self, false)
    started(self)
    return true
end

-- The link that opens the game on the lichess analysis board, at the current position; nil and
-- why when it is longer than max characters (see Export.lichessUrl).
function Session:lichessUrl(max)
    return Export.lichessUrl(self.game, max)
end

-- Whether the moves of a game are written with their numbers: only when it started from the usual
-- position, as the book's would not match otherwise.
local function is_numbered(game)
    return game:startFen() == Rules.START_FEN
end

-- The game's step for each way to go along the line, and whether the chips of a fork reached by
-- it show.
local STEPS = {
    back = { "back", false },
    forward = { "forward", true },
    start = { "toStart", false },
    ["end"] = { "toEnd", true },
    fork = { "backToFork", true },
}

-- The chips of the position shown as Session:chips gives them when shown, or nil off a fork, kept
-- for the position shown (false there off a fork).
local function fork_chips(self)
    local now = kept(self)
    if now.chips == nil then
        local moves, current = self.game:continuations()
        now.chips = #moves > 1
            and { moves = moves, current = current, numbered = is_numbered(self.game) } or false
    end
    return now.chips or nil
end

-- Whether the position shown has more than one continuation.
local function is_fork(self)
    return fork_chips(self) ~= nil
end

-- Whether the fork button shows the hidden chips of the position shown, instead of going back.
local function shows_hidden_chips(self)
    return not self.chips_shown and is_fork(self)
end

-- Goes along the line: "back", "forward" (along the current line, past forks), "start", "end"
-- (of the current line) or "fork" (back to the last position with more than one continuation;
-- see game:backToFork). It drops the selection and a pending promotion. Returns whether the
-- position changed; at the end it goes towards, nothing changes. On a fork whose chips are
-- hidden, "fork" only shows them, and returns true.
function Session:navigate(direction)
    local step = assert(STEPS[direction], "no such direction")
    if direction == "fork" and shows_hidden_chips(self) then
        self.chips_shown = true
        return true
    end
    if not self.game[step[1]](self.game) then
        return false
    end
    moved(self, step[2])
    return true
end

-- Whether the fork button does something: shows the hidden chips of the position shown, or goes
-- back to a fork behind it.
local function can_fork(self)
    return shows_hidden_chips(self) or self.game:canBackToFork()
end

-- The chips of the position shown when it is a fork: { moves, current, numbered }, the
-- continuations as game:continuations gives them, the number of the one of the current line and
-- whether to write move numbers. Nil off a fork, while editing, and when hidden: a fork reached
-- going back, or the one of a game just given, shows none until the fork button shows them.
function Session:chips()
    if self.editor or not self.chips_shown then
        return nil
    end
    return fork_chips(self)
end

-- A tap on a chip, by its number among the continuations: it enters that one, which becomes the
-- current line, and drops the selection. While a promotion waits for its piece it only cancels it,
-- as a tap on a button does. Returns whether anything changed.
function Session:chooseContinuation(index)
    if self.pending then
        return self:cancelPromotion()
    end
    if not self.game:enter(index) then
        return false
    end
    moved(self, true)
    return true
end

-- How many moves of the variation to delete the question names, before an ellipsis when it has
-- more.
local DELETION_MOVES = 3
local ELLIPSIS = "…"

-- What to ask before deleting the variation the position shown is in, as plain texts to
-- translate: text, the question with %1 for the variation and %2 for how many moves it has, in
-- the singular or the plural by count; moves, its first moves in plain text as the PGN of lichess
-- writes them ("3. g3 fxg3 4. hxg3…", see Export.movetext); and count, how many moves deleting it
-- deletes, those of the variations inside it included (see game:variation). Nil on the main line.
function Session:deletion()
    local variation = self.game:variation(DELETION_MOVES)
    if not variation then
        return nil
    end
    local count = variation.size
    local moves = Export.movetext(variation.moves)
    return {
        text = count == 1 and "Delete the variation %1 (%2 move)?"
            or "Delete the variation %1 (%2 moves)?",
        moves = count > #variation.moves and moves .. ELLIPSIS or moves,
        count = count,
    }
end

-- Deletes the variation the position shown is in (see game:deleteVariation), and drops the
-- selection. Returns whether there was one.
function Session:deleteVariation()
    if not self.game:deleteVariation() then
        return false
    end
    moved(self, true)
    return true
end

-- a1 is dark.
local function is_light(sq)
    return (Rules.fileOf(sq) + Rules.rankOf(sq)) % 2 == 1
end

local function mark(squares, sq, name)
    squares[sq].marks[name] = true
end

local function mark_selection(squares, position, selected, moves)
    if not selected then
        return
    end
    mark(squares, selected, "selected")
    for _, move in ipairs(moves) do
        mark(squares, move.to, Rules.isCapture(position, move) and "capture" or "target")
    end
end

local function mark_check(squares, position)
    if Rules.isCheck(position) then
        mark(squares, Rules.kingSquare(position, Rules.turn(position)), "check")
    end
end

local function promotion_view(pending, position)
    if pending then
        return { square = Rules.squareName(pending.to), color = Rules.turn(position),
            choices = pending.choices }
    end
end

-- Each square of a position with its piece, whether it is a light one and no marks yet.
local function squares_of(position)
    local squares = {}
    for sq = 1, 64 do
        squares[sq] = { piece = Rules.pieceAt(position, sq), marks = {}, light = is_light(sq) }
    end
    return squares
end

-- The most moves the strip can show: more than fit in the widest window, or in the lines of moves
-- beside the board while split.
local NOTATION_MOVES = 40

-- The moves of the current line around the position shown, for the strip under the board (see
-- model/notation.lua), kept for the position shown: the last ones up to it and the next ones,
-- each one with alternatives marked and the first of the variation the position shown is in
-- opening it (see Tree.currentLine), current the index of the one that led to it (0 at the
-- start), with move numbers only when the game started from the usual position.
local function notation_of(self)
    local now = kept(self)
    if not now.notation then
        local line, current = Tree.currentLine(tree_of(self))
        local first = math.max(1, current - NOTATION_MOVES + 1)
        now.notation = { moves = { unpack(line, first, math.min(#line, current + NOTATION_MOVES)) },
            current = current - first + 1, numbered = is_numbered(self.game) }
    end
    return now.notation
end

-- While editing: the pieces put so far, the chosen color as the side to move, no marks and no
-- moves.
local function edit_view(self)
    local editor = self.editor
    local piece = editor:tool()
    local tool_pieces, unchosen = tools_view(editor)
    return {
        squares = squares_of(editor:position()),
        turn = editor:turn(),
        status = "ongoing",
        flipped = self.is_flipped,
        dark = self.is_dark,
        edit = { color = editor:turn(), piece = piece and piece:lower() },
        notation = { moves = {}, current = 0, numbered = false },
        buttons = {},
        tool_pieces = tool_pieces,
        unchosen = unchosen,
    }
end

-- What tells one room of the moves from another, for the lines kept for it.
local function room_key(room)
    local bar = room.bar or {}
    return table.concat({ room.width, room.rows, room.indent or 0, tostring(room.tree),
        bar.width or 0, bar.gap or 0 }, ",")
end

-- The lines of moves a room of the moves shows (see Session:notationLines), and the first line of
-- the tree shown when it shows the tree, from first, the one shown before (see Tree.window).
local function lines_for(self, width_of, room, first)
    local list, moves = {}, tree_of(self)
    if room.tree and Tree.hasVariations(moves) then
        local all, current = Tree.lines(moves, is_numbered(self.game), width_of, room.width,
            room.indent, room.bar)
        first = Tree.window(#all, current, room.rows, first)
        return { unpack(all, first, first + room.rows - 1) }, first
    end
    local notation = notation_of(self)
    for i, parts in ipairs(Notation.lines(notation.moves, notation.numbered, width_of,
            room.width, room.rows, notation.current)) do
        list[i] = { indent = 0, parts = parts, bars = {} }
    end
    return list, first
end

-- Settles the lines of moves a room of the moves shows after a change (see
-- Session:notationLines): the first line of the tree shown moves only when the current one would
-- leave the lines shown, and the lines are kept for the position shown and the room until either
-- changes. Called when something changed, before the window is painted; returns the lines.
function Session:settleLines(width_of, room)
    if self.editor then
        return {}
    end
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
-- variations, the moves of the current line that fit (see Notation.lines). None while editing.
-- It changes nothing, to be called while painting: the lines settled for the position shown and
-- the room (see settleLines), or else worked out from the first line settled last.
function Session:notationLines(width_of, room)
    if self.editor then
        return {}
    end
    local now = self.kept
    local settled = now and now.position == self.game:position() and now.lines
    if settled and settled.key == room_key(room) and settled.width_of == width_of then
        return settled.list
    end
    return (lines_for(self, width_of, room, self.first_line))
end

-- What there is to draw: each square with its piece, its marks and whether it is a light one,
-- whose turn it is, how the game stands, its last move and the ones before it, the chips of a fork
-- (see chips), and which buttons can be used: "fork" shows the hidden chips of a fork or goes back
-- to the last fork, "cut" deletes the variation the position shown is in. While editing, see
-- edit_view: tool_pieces has the piece each piece button of the editor puts, and unchosen the tool
-- buttons to draw lighter.
function Session:view()
    if self.editor then
        return edit_view(self)
    end
    local position = self.game:position()
    local last_move = self.game:lastMove()
    local squares = squares_of(position)
    mark_check(squares, position)
    mark_selection(squares, position, self.selected, self.moves)
    return {
        squares = squares,
        turn = Rules.turn(position),
        status = Rules.status(position),
        last_move = last_move,
        notation = notation_of(self),
        promotion = promotion_view(self.pending, position),
        flipped = self.is_flipped,
        dark = self.is_dark,
        chips = self:chips(),
        buttons = { close = true, flip = true, reset = true,
            backward = self.game:canBack(), forward = self.game:canForward(),
            fork = can_fork(self), cut = self.game:canDeleteVariation() },
        tool_pieces = {},
        unchosen = {},
    }
end

return Session
