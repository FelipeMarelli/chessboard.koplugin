-- Geometry of the floating window: where it is, its parts, its buttons and which part a point hits.
--
-- Rectangles are plain tables { x, y, w, h } in whole pixels. Sizes come in design pixels, the
-- pixels of a reference screen of 600 by 800, and are scaled to the screen (Layout.scaleFor).
--
-- The window is either floating over the page or split: on a part of the screen of its own, with
-- the book on the other part (model/split.lua).
local Chips = require("model/chips")
local Rect = require("model/rect")
local Split = require("model/split")

local Layout = {}
Layout.__index = Layout

-- The reference screen of the design pixels: its short side and its long side.
local REFERENCE_SHORT, REFERENCE_LONG = 600, 800

local BOARD_SHARE = 0.6 -- of the short side of the screen, on first open
local FILES = 8

-- The rows of buttons under the board, by name. Each has its buttons from the left edge and from
-- the right edge, in order. The main row shows first; a button of OPENS shows another row instead
-- of acting, and the back button of any row shows the main one again. "peek" hides the window
-- while the finger is on it; "move" is the one to drag the window by; "fork" goes back to the last
-- fork of the line of moves, and "backward" and "forward" step along it; "more" opens a row with
-- the buttons used less often, among them "cut", which deletes the variation shown, "qr", which
-- shows the game as a QR code that opens it on lichess, and "close". A row with upper buttons puts
-- them after the others when they all fit there at their usual width, and the window has no strip
-- of moves while it shows; else, from the left, in the place of the strip.
local MAIN_ROW = "main"
local MOVE_BUTTON = "move"
local PEEK_BUTTON = "peek"
local BACK_BUTTON = "back"
local ROWS = {
    main = { left = { PEEK_BUTTON, MOVE_BUTTON, "flip", "edit", "more" },
        right = { "forward", "backward", "fork" } },
    more = { left = { BACK_BUTTON, "size", "reset", "cut", "split", "qr", "dark" },
        right = { "close" } },
    size = { left = { BACK_BUTTON, "smaller", "bigger" }, right = {} },
    edit = { left = { BACK_BUTTON, "clear", "erase" }, right = {},
        upper = { "color", "king", "queen", "rook", "bishop", "knight", "pawn" } },
}
local OPENS = { size = "size", edit = "edit", more = "more" }

-- The buttons of each row while split, beside the board. "swap" puts the book and the board the
-- other way round, and "float" takes the window back over the page. The eye has no page under the
-- board to show, and the window is moved and sized by the divider. The main row is by priority
-- (Split.priorityGrid): those that fit at a comfortable size show, the rest go in a drawer behind
-- the three dots; the others show all their buttons in a grid that makes them smaller, from the
-- top left.
local SPLIT_ROWS = {
    main = { "forward", "backward", "fork", "flip", "edit", "reset", "cut", "close", "float",
        "swap", "dark", "qr" },
    edit = { "color", "king", "queen", "rook", "bishop", "knight", "pawn", BACK_BUTTON, "clear",
        "erase" },
}
-- The rows by priority while split, with their buttons that step along the line, from the left:
-- they go at the right end of the bottom row of the grid.
local SPLIT_NAVIGATION = { main = { "fork", "backward", "forward" } }
-- The three dots that open the drawer, and the back button they turn into, which closes it.
local OPEN_DRAWER, CLOSE_DRAWER = "open_drawer", "close_drawer"

-- Buttons that resize the board, with how many steps each takes. Each is disabled at the limit it
-- goes towards.
local RESIZES = { smaller = -1, bigger = 1 }

local function contains_id(ids, id)
    for _, each in ipairs(ids or {}) do
        if each == id then
            return true
        end
    end
    return false
end

-- How many pixels of a screen a design pixel takes: as much as the reference screen grows to fit
-- in it, by its short and long sides, so turning the screen does not change it.
function Layout.scaleFor(screen_w, screen_h)
    local short, long = math.min(screen_w, screen_h), math.max(screen_w, screen_h)
    return math.min(short / REFERENCE_SHORT, long / REFERENCE_LONG)
end

-- A size in design pixels on a screen of a scale, in whole pixels and never under one.
function Layout.px(size, scale)
    return math.max(1, math.floor(size * scale + 0.5))
end

-- A size that may be left out: 0 when it is nil or 0.
local function optional_px(size, scale)
    return (size or 0) > 0 and Layout.px(size, scale) or 0
end


local function clamp(value, low, high)
    return math.max(low, math.min(high, value))
end

-- A layout for a screen. scale: Layout.scaleFor the screen. sizes, in design pixels: row (height
-- of the button row under the board), button (width of a button), border, margin (to the screen
-- edge), min_square, size_step (how much the side of a square changes with each step of resize),
-- gutter (the strips around the board where the coordinates go; 0 or nil to put them on the
-- squares), notation (height of the strip with the last moves, between the board and
-- the buttons; 0 or nil for none), spacing (the gap left in place of the strip when a row
-- takes it, and between the board and its buttons while split; 0 or nil for none), divider (how
-- thick the divider of the split is), split_button (the biggest side of a button while split; 0
-- or nil for no limit), split_cell (the comfortable side of a button by priority while split, the
-- least before a column of them is dropped, and what the least room beside the board is made of:
-- see Split.leastRoom), split_least (the least side of a button while split), chip (the
-- height of a row of the chips of a fork while split) and chip_pad (the least room on each side of
-- the text of a chip).
function Layout.new(args)
    local self = setmetatable({}, Layout)
    local scale = args.scale
    local sizes = args.sizes
    local px = Layout.px
    self.px = {
        row = px(sizes.row, scale),
        button = px(sizes.button, scale),
        border = px(sizes.border, scale),
        margin = px(sizes.margin, scale),
        min_square = px(sizes.min_square, scale),
        size_step = px(sizes.size_step, scale),
        gutter = optional_px(sizes.gutter, scale),
        notation = optional_px(sizes.notation, scale),
        spacing = optional_px(sizes.spacing, scale),
        divider = optional_px(sizes.divider, scale),
        -- The least room beside the board while split, by the axis of the split.
        least_room = { x = optional_px(Split.leastRoom(sizes, "x"), scale),
            y = optional_px(Split.leastRoom(sizes, "y"), scale) },
        split_button = optional_px(sizes.split_button, scale),
        split_cell = optional_px(sizes.split_cell, scale),
        split_least = optional_px(sizes.split_least, scale),
        chip = optional_px(sizes.chip, scale),
        chip_pad = optional_px(sizes.chip_pad, scale),
    }
    self.chip_source = function() return {}, 0 end
    self.open = false
    self.row = MAIN_ROW
    self.split = false
    self.drawer = false
    self.text_first = true
    self.text_share = Split.TEXT_SHARE
    self:setScreen(args.screen_w, args.screen_h)
    return self
end

-- The biggest square size that fits the screen with the controls, and never under the minimum.
function Layout:maxSquare()
    local p = self.px
    local room_w = self.screen_w - 2 * (p.margin + p.border + p.gutter)
    local room_h = self.screen_h - 2 * (p.margin + p.border + p.gutter) - p.notation - p.row
    return math.max(p.min_square, math.floor(math.min(room_w, room_h) / FILES))
end

-- A square size within the limits: the minimum and the biggest that fits.
function Layout:fittedSquare(size)
    return clamp(size, self.px.min_square, self:maxSquare())
end

-- The square size the window opens with: near the share of the short side asked for.
function Layout:defaultSquare()
    return self:fittedSquare(
        math.floor(BOARD_SHARE * math.min(self.screen_w, self.screen_h) / FILES))
end

-- Sets the screen size. The same size keeps the window where it is, and its size; a new one (the
-- screen turned) puts it back in the default place and size, until each orientation keeps its own
-- (H14). Split, it stays split. True when the size is new.
function Layout:setScreen(screen_w, screen_h)
    local same = screen_w == self.screen_w and screen_h == self.screen_h
    self.screen_w, self.screen_h = screen_w, screen_h
    if self.split then
        -- The floating window goes back to the default place on a turned screen.
        self.floating = same and self.floating or nil
        self.drag = same and self.drag or nil
        self.drawer = same and self.drawer
        self:fitSplit()
        return not same
    elseif same then
        self.square = self:fittedSquare(self.square)
        self:moveTo(self.x, self.y)
    else
        self.square = self:defaultSquare()
        self:placeDefault()
        self.drag = nil
    end
    return not same
end

-- Centred, at the bottom.
function Layout:placeDefault()
    local w, h = self:windowSize()
    self.x = math.floor((self.screen_w - w) / 2)
    self.y = math.max(0, self.screen_h - self.px.margin - h)
end

-- One coordinate of the window, kept on the screen and off its edge by the margin when there is
-- room for it.
local function fit(pos, size, screen, margin)
    if size + 2 * margin > screen then
        margin = 0
    end
    return clamp(math.floor(pos + 0.5), margin, math.max(margin, screen - margin - size))
end

-- The window rect with its top left corner at x, y, or at the nearest place that keeps it on the
-- screen.
function Layout:fittedRect(x, y)
    local w, h = self:windowSize()
    local margin = self.px.margin
    return { x = fit(x, w, self.screen_w, margin), y = fit(y, h, self.screen_h, margin),
        w = w, h = h }
end

function Layout:moveTo(x, y)
    local rect = self:fittedRect(x, y)
    self.x, self.y = rect.x, rect.y
end

-- The side of the board with the strips of coordinates around it, as wide as the rows below it.
function Layout:framedSide()
    return FILES * self.square + 2 * self.px.gutter
end

-- True when the row shown has upper buttons and there is room for all of them in the row under
-- the board, at their usual width.
function Layout:isOneRow()
    local row = ROWS[self.row]
    local count = #row.left + #row.right + #(row.upper or {})
    return row.upper ~= nil and count * self.px.button <= self:framedSide()
end

-- The height of the strip of moves, or, while the row shown takes all its buttons in one row, of
-- the gap that sets them apart from the board in its place.
function Layout:stripHeight()
    return self:isOneRow() and self.px.spacing or self.px.notation
end

function Layout:windowSize()
    local p = self.px
    local framed = self:framedSide()
    return framed + 2 * p.border, framed + self:stripHeight() + p.row + 2 * p.border
end

-- Drops the drag going on, and shows the main row with the drawer closed.
local function back_to_main(self)
    self.drag = nil
    self.row = MAIN_ROW
    self.drawer = false
end

-- Opening or closing the window drops the drag and shows the main row, its drawer closed.
function Layout:setOpen(open)
    self.open = open and true or false
    back_to_main(self)
end

function Layout:isOpen()
    return self.open
end

function Layout:squareSize()
    return self.square
end

-- The square size after some steps of resize (negative to shrink), within the limits.
function Layout:resizedSquare(steps)
    return self:fittedSquare(self.square + steps * self.px.size_step)
end

-- True when some steps of resize would change the size: false at the limit they go towards.
function Layout:canResize(steps)
    return self:resizedSquare(steps) ~= self.square
end

-- Grows (steps > 0) or shrinks the board by some steps, up to its limits. The top left corner
-- stays, unless the window would go off the screen. True when the size changed.
function Layout:resize(steps)
    if not self:canResize(steps) then
        return false
    end
    self.square = self:resizedSquare(steps)
    self:moveTo(self.x, self.y)
    return true
end

-- Split ----------------------------------------------------------------------------------------

function Layout:isSplit()
    return self.split
end

-- True when the book is above the board (portrait) or on its left (landscape).
function Layout:isTextFirst()
    return self.text_first
end

-- The axis the screen is split along: "y" in portrait, "x" in landscape.
function Layout:splitAxis()
    return Split.axis(self.screen_w, self.screen_h)
end

-- The room the book takes along the split.
function Layout:textLength()
    return Split.textLength(self.screen_w, self.screen_h, self.px, self.text_share)
end

-- Chips -------------------------------------------------------------------------------------------
--
-- On a fork, the continuations of the position shown show as chips to tap: split, in rows between
-- the moves and the buttons; floating, in one row in the place of the strip of moves.

-- Tells the layout where to find the chips of the position shown: source() gives the width the
-- text of each one takes, in pixels, in order, and the number of the one of the current line; an
-- empty list off a fork.
function Layout:useChips(source)
    self.chip_source = source
end

-- The least width of each chip of the position shown, its text with room on both sides, and the
-- number of the one of the current line.
local function chip_needs(self)
    local widths, current = self.chip_source()
    local needs = {}
    for i, w in ipairs(widths) do
        needs[i] = w + 2 * self.px.chip_pad
    end
    return needs, current
end

-- Kept rects ------------------------------------------------------------------------------------
--
-- The rects of the window are worked out once and kept, the same tables, until the state they
-- depend on changes: those who ask for them must not change them.

-- The state of the layout the rects depend on, besides the chips of the position shown.
local SHAPE = { "screen_w", "screen_h", "split", "text_first", "text_share", "row", "drawer",
    "square", "x", "y" }

local function same_list(a, b)
    if #a ~= #b then
        return false
    end
    for i, value in ipairs(a) do
        if b[i] ~= value then
            return false
        end
    end
    return true
end

-- Whether what was kept was kept for the state the layout is in, with those chips.
local function still_holds(self, keep, needs, current)
    for _, field in ipairs(SHAPE) do
        if keep.state[field] ~= self[field] then
            return false
        end
    end
    return keep.current == current and same_list(keep.needs, needs)
end

-- What is kept for the state the layout is in: what was kept before while it still holds, else a
-- new keep with nothing in it yet but that state and the chips. The one place where the kept rects
-- are forgotten.
local function kept(self)
    local needs, current = chip_needs(self)
    local keep = self.keep
    if not (keep and still_holds(self, keep, needs, current)) then
        keep = { state = {}, needs = needs, current = current }
        for _, field in ipairs(SHAPE) do
            keep.state[field] = self[field]
        end
        self.keep = keep
    end
    return keep
end

-- What Split.rects gives for the state the layout is in (see Split.rects), kept.
function Layout:splitRects()
    local keep = kept(self)
    if not keep.split then
        local navigation = SPLIT_NAVIGATION[self.row]
        keep.split = { Split.rects{ screen_w = self.screen_w, screen_h = self.screen_h,
            px = self.px, text_first = self.text_first, text = self:textLength(),
            count = #SPLIT_ROWS[self.row], navigation = navigation and #navigation,
            drawer = self.drawer, chips = keep.needs, current = keep.current } }
    end
    return unpack(keep.split, 1, 5)
end

-- The board takes the biggest square that fits its part of the screen.
function Layout:fitSplit()
    local _, square = self:splitRects()
    self.square = square
end

-- Splits the screen (true) or takes the window back over the page (false), with the main row.
-- The floating window comes back where it was and as big, unless the screen turned meanwhile.
-- True when it changed.
function Layout:setSplit(split)
    split = split and true or false
    if split == self.split then
        return false
    end
    back_to_main(self)
    self.split = split
    if split then
        self.floating = { square = self.square, x = self.x, y = self.y }
        self:fitSplit()
        return true
    end
    local floating = self.floating
    self.floating = nil
    if floating then
        self.square = self:fittedSquare(floating.square)
        self:moveTo(floating.x, floating.y)
    else
        self.square = self:defaultSquare()
        self:placeDefault()
    end
    return true
end

-- Puts the book and the board the other way round. True when split.
function Layout:swapSplit()
    if not self.split then
        return false
    end
    self.text_first = not self.text_first
    return true
end

-- Gives the book a room along the split, within its limits. True when the divider moved; then the
-- drawer of the buttons is closed.
function Layout:setTextLength(text)
    local before = self:textLength()
    local fitted = Split.fitText(self.screen_w, self.screen_h, self.px, text)
    self.text_share = Split.shareOf(self.screen_w, self.screen_h, fitted)
    self:fitSplit()
    local moved = self:textLength() ~= before
    self.drawer = self.drawer and not moved
    return moved
end

-- True while the drawer of the buttons hidden by priority is open, split.
function Layout:isDrawerOpen()
    return self.drawer
end

-- Opens or closes the drawer of the buttons hidden by priority, while split and showing a row by
-- priority that hides some. True when it changed.
function Layout:setDrawer(open)
    open = open and true or false
    if open == self.drawer or (open and not self:button(OPEN_DRAWER)) then
        return false
    end
    self.drawer = open
    return true
end

-- A share of a screen, a number above 0 and up to 1; nil when it is anything else.
local function share(value)
    if type(value) == "number" and value > 0 and value <= 1 then
        return value
    end
end

-- The side of a square of the floating window: kept aside while split, unless the screen turned.
local function floating_square(self)
    if self.split then
        return self.floating and self.floating.square
    end
    return self.square
end

-- The choices of the window kept across books: split or floating, the book first or second and its
-- share of the screen while split, and the side of a square of the floating window as a share of
-- the short side of the screen, so that it fits a turned or another screen too.
function Layout:preferences()
    local square = floating_square(self)
    return {
        split = self.split,
        text_first = self.text_first,
        text_share = self.text_share,
        square_share = square and square / math.min(self.screen_w, self.screen_h),
    }
end

-- Takes up the choices of Layout:preferences, on a new layout; what is missing or not understood
-- is left as it is. The floating window goes to its default place.
function Layout:usePreferences(prefs)
    local square_share = share(prefs.square_share)
    if square_share and not self.split then
        local short = math.min(self.screen_w, self.screen_h)
        self.square = self:fittedSquare(math.floor(square_share * short + 0.5))
        self:placeDefault()
    end
    if type(prefs.text_first) == "boolean" then
        self.text_first = prefs.text_first
    end
    local text_share = share(prefs.text_share)
    if text_share then
        local w, h = self.screen_w, self.screen_h
        self.text_share = Split.shareOf(w, h, Split.textLength(w, h, self.px, text_share))
    end
    if type(prefs.split) == "boolean" then
        self:setSplit(prefs.split)
    end
end

-- Moves the divider by some pixels along the split, towards the board when positive.
function Layout:moveDivider(travel)
    local text = self:textLength()
    return self:setTextLength(self.text_first and text + travel or text - travel)
end

-- The part of the screen the book is to be shown in while split and open; nil when it has the
-- whole screen.
function Layout:readerRect()
    if self.open and self.split then
        return self:splitRects().reader
    end
end

-- The name of the row of buttons shown.
function Layout:shownRow()
    return self.row
end

-- Shows a row of buttons by its name. The window is shorter while a row fits in one line (see
-- ROWS), and is kept on the screen when it grows back. Returns whether the window changed size, or
-- its buttons their place while split (they take more or less room from the moves), and whether
-- it grew.
function Layout:showRow(name)
    assert(ROWS[name] and (SPLIT_ROWS[name] or not self.split), "no such row")
    local _, before = self:windowSize()
    local buttons = self:rects().buttons
    self.row = name
    self.drawer = false
    self:moveTo(self.x, self.y)
    local _, after = self:windowSize()
    local moved = not Rect.same(buttons, self:rects().buttons) and self.split
    return after ~= before or moved, after > before
end

-- The name of the row a button shows when tapped, or nil when the button acts instead.
function Layout.rowOpenedBy(id)
    return OPENS[id] or (id == BACK_BUTTON and MAIN_ROW or nil)
end

-- False for a button that would do nothing now, such as shrinking a board at its minimum.
function Layout:isEnabled(id)
    local steps = RESIZES[id]
    return steps == nil or self:canResize(steps)
end

-- Adds to rects the board with the strips of coordinates around it, in frame: ranks left and
-- right, files under and over it. g: the width of a strip.
local function add_gutters(rects, frame, g)
    if g <= 0 then
        return
    end
    local left, top, side = frame.x, frame.y, frame.w - 2 * g
    rects.board_frame = frame
    rects.ranks = { x = left, y = top + g, w = g, h = side }
    rects.ranks_right = { x = left + g + side, y = top + g, w = g, h = side }
    rects.files = { x = left + g, y = top + g + side, w = side, h = g }
    rects.files_top = { x = left + g, y = top, w = side, h = g }
    -- The corner where the left and the bottom strips meet shows whose turn it is.
    rects.status = { x = left, y = top + g + side, w = g, h = g }
end

-- The rects of the window while split: those of Split.rects, in a table of their own so that
-- those kept by splitRects stay as they are, and the strips of coordinates.
local function split_rects(self)
    local split, _, frame = self:splitRects()
    local rects = {}
    for name, rect in pairs(split) do
        rects[name] = rect
    end
    add_gutters(rects, frame, self.px.gutter)
    return rects
end

-- The rects of the floating window.
local function floating_rects(self, needs)
    local p = self.px
    local w, h = self:windowSize()
    local side = FILES * self.square
    local left, top = self.x + p.border, self.y + p.border
    local g, n = p.gutter, self:stripHeight()
    local framed = self:framedSide()
    local rects = {
        window = { x = self.x, y = self.y, w = w, h = h },
        inner = Rect.inset({ x = self.x, y = self.y, w = w, h = h }, p.border),
        board = { x = left + g, y = top + g, w = side, h = side },
        buttons = { x = left, y = top + framed + n, w = framed, h = p.row },
    }
    if n > 0 and not self:isOneRow() then
        local strip = { x = left, y = top + framed, w = framed, h = n }
        local forked = #needs > 0 and not ROWS[self.row].upper
        rects[forked and "chips" or "notation"] = strip
    end
    add_gutters(rects, { x = left, y = top, w = framed, h = framed }, g)
    return rects
end

-- The rects of the window: window, board, buttons (the row or the grid of buttons), inner (inside
-- the border, where a point is taken to the nearest part), and notation, chips (the block of the
-- chips of a fork), board_frame and the strips of coordinates when there are. While split, also
-- reader (the book's part of the screen) and divider. Floating, the chips take the place of the
-- strip of moves, unless the row shown has upper buttons to put there. Kept: the same table comes
-- back until the layout changes, and must not be changed.
function Layout:rects()
    local keep = kept(self)
    if not keep.rects then
        keep.rects = self.split and split_rects(self) or floating_rects(self, keep.needs)
    end
    return keep.rects
end

-- The room of the moves, when the window has one (rects().notation): rect, line (how high a line
-- of moves is: as the strip under the board, or as the room when it is lower), rows (how many
-- whole lines fit in it, at least one) and tree (whether it shows the tree of moves, as it does
-- split, or the current line, as the strip under the board does).
function Layout:movesRoom()
    local rect = self:rects().notation
    if not rect then
        return nil
    end
    local line = math.max(1, math.min(rect.h, self.px.notation))
    return { rect = rect, line = line, rows = math.floor(rect.h / line), tree = self.split }
end

local function concat(a, b)
    local all = { unpack(a) }
    for _, id in ipairs(b) do
        all[#all + 1] = id
    end
    return all
end

-- A button as buttons() gives it, at the end of list.
local function add_button(self, list, id, rect)
    list[#list + 1] = { id = id, enabled = self:isEnabled(id), rect = rect }
end

-- Adds to list the buttons side by side in rect: left ones from its left edge, right ones from
-- its right edge. When they do not all fit at their usual width, they are narrowed until they do.
local function add_buttons(self, list, rect, left, right)
    local bw = math.min(self.px.button, math.floor(rect.w / (#left + #right)))
    local function add(id, x)
        add_button(self, list, id, { x = x, y = rect.y, w = bw, h = rect.h })
    end
    for i, id in ipairs(left) do
        add(id, rect.x + (i - 1) * bw)
    end
    for i = #right, 1, -1 do
        add(right[i], rect.x + rect.w - i * bw)
    end
end

-- The buttons of a row by priority while split (Split.arrange): those that show in the grid by
-- priority, the three dots, or the back button they turn into, and, open, those of the drawer.
local function by_priority(self, grid)
    local placed = Split.arrange(grid, SPLIT_ROWS[self.row], SPLIT_NAVIGATION[self.row])
    local list = {}
    local function add(id, at)
        add_button(self, list, id, Split.cell(grid, at.column, at.row))
    end
    for _, at in ipairs(placed.shown) do
        add(at.id, at)
    end
    if placed.more then
        add(self.drawer and CLOSE_DRAWER or OPEN_DRAWER, placed.more)
    end
    for _, at in ipairs(self.drawer and placed.drawer or {}) do
        add(at.id, at)
    end
    return list
end

-- The buttons of the row shown while split, in a grid beside the board.
local function split_buttons(self)
    local rects, _, _, grid = self:splitRects()
    if grid then
        return by_priority(self, grid)
    end
    local ids, row = SPLIT_ROWS[self.row], ROWS[self.row]
    local list = {}
    local cells = Split.grid(rects.buttons, #ids, self.px.split_button, self:splitAxis())
    for i, cell in ipairs(cells) do
        add_button(self, list, ids[i], cell)
        list[i].upper = contains_id(row.upper, ids[i]) or nil
    end
    return list
end

-- Every button of the row shown, with its id, its rect and whether it is enabled: those of the
-- row under the board from left to right, then the upper ones (see ROWS), marked upper wherever
-- they go. Split, those of the grid beside the board (for the main row, by priority: see
-- by_priority).
function Layout:buttons()
    if self.split then
        return split_buttons(self)
    end
    local rects = self:rects()
    local row = ROWS[self.row]
    local left, upper = row.left, row.upper
    if upper and not rects.notation then
        left, upper = concat(left, upper), nil
    end
    local list = {}
    add_buttons(self, list, rects.buttons, left, row.right)
    if upper then
        add_buttons(self, list, rects.notation, upper, {})
    end
    for _, button in ipairs(list) do
        button.upper = contains_id(row.upper, button.id) or nil
    end
    return list
end

-- One button of the row shown, as buttons() gives it, or nil when the row has no such button.
function Layout:button(id)
    for _, button in ipairs(self:buttons()) do
        if button.id == id then
            return button
        end
    end
end

function Layout:buttonRect(id)
    local button = self:button(id)
    return button and button.rect
end

-- The chips of the position shown, each as { index, rect }: index, its number among the
-- continuations. Those that do not fit are left out, never the one of the current line. Empty off
-- a fork.
function Layout:chips()
    if self.split then
        local _, _, _, _, chips = self:splitRects()
        return chips or {}
    end
    local block = self:rects().chips
    if not block then
        return {}
    end
    local keep = kept(self)
    return Chips.place(Chips.fit(keep.needs, block.w, 1, keep.current), block)
end

-- The column and row on screen (0 to 7, from the top left) of a square.
local function cell(sq, flipped)
    local file, rank = (sq - 1) % FILES, math.floor((sq - 1) / FILES)
    if flipped then
        return FILES - 1 - file, rank
    end
    return file, FILES - 1 - rank
end

function Layout:squareRect(sq, flipped)
    local board = self:rects().board
    local col, row = cell(sq, flipped)
    local s = self.square
    return { x = board.x + col * s, y = board.y + row * s, w = s, h = s }
end

-- The squares that carry the coordinate labels: the bottom row shows its file and the left column
-- its rank, whichever way round the board is.
function Layout.labelSquares(flipped)
    local list = {}
    for i = 1, FILES do
        local bottom = flipped and (FILES * FILES + 1 - i) or i
        local left = flipped and (FILES * FILES - (i - 1) * FILES) or ((i - 1) * FILES + 1)
        list[#list + 1] = { square = bottom, kind = "file" }
        list[#list + 1] = { square = left, kind = "rank" }
    end
    return list
end

-- The cell of a gutter strip next to a square: in line with its column for a strip of files, with
-- its row for one of ranks.
local function gutter_cell(strip, sq, kind)
    if kind == "file" then
        return { x = sq.x, y = strip.y, w = sq.w, h = strip.h }
    end
    return { x = strip.x, y = sq.y, w = strip.w, h = sq.h }
end

-- The strips each kind of label goes in when there are gutters: both sides of the board.
local STRIPS = { file = { "files", "files_top" }, rank = { "ranks", "ranks_right" } }

-- Each coordinate label with its square, its kind and the rect it is centred in: without gutters
-- the square itself; with them, the cell next to the square in each strip of its kind, so every
-- file shows over and under the board and every rank on its left and its right.
function Layout:labels(flipped)
    local r = self:rects()
    local list = {}
    for _, label in ipairs(Layout.labelSquares(flipped)) do
        local sq = self:squareRect(label.square, flipped)
        if not r.files then
            list[#list + 1] = { square = label.square, kind = label.kind, rect = sq }
        else
            for _, strip in ipairs(STRIPS[label.kind]) do
                list[#list + 1] = { square = label.square, kind = label.kind,
                    rect = gutter_cell(r[strip], sq, label.kind) }
            end
        end
    end
    return list
end

local function square_at(board, square, x, y, flipped)
    local col, row = math.floor((x - board.x) / square), math.floor((y - board.y) / square)
    if flipped then
        return row * FILES + (FILES - 1 - col) + 1
    end
    return (FILES - 1 - row) * FILES + col + 1
end

-- Which part of the window a point falls on, or nil when the window is closed or the point is
-- outside it. The thin border counts as the part next to it, and the gutters as the board,
-- without a square; the strip of moves is its own zone, which does nothing. A disabled button is
-- like the row between buttons; one that shows another row says which, in opens. A chip of a fork
-- says the number of its continuation, in chip.
function Layout:hit(x, y, flipped)
    local r = self:rects()
    if not (self.open and Rect.hasPoint(r.window, x, y)) then
        return nil
    elseif r.divider and Rect.hasPoint(r.divider, x, y) then
        return { zone = "divider" }
    end
    local board, inner = r.board, r.inner
    x = clamp(x, inner.x, inner.x + inner.w - 1)
    y = clamp(y, inner.y, inner.y + inner.h - 1)
    for _, button in ipairs(self:buttons()) do
        if Rect.hasPoint(button.rect, x, y) and button.enabled then
            return { zone = "button", button = button.id, opens = Layout.rowOpenedBy(button.id) }
        end
    end
    for _, chip in ipairs(self:chips()) do
        if Rect.hasPoint(chip.rect, x, y) then
            return { zone = "chip", chip = chip.index }
        end
    end
    if Rect.hasPoint(board, x, y) then
        return { zone = "board", square = square_at(board, self.square, x, y, flipped) }
    elseif r.notation and Rect.hasPoint(r.notation, x, y) then
        return { zone = "notation" }
    elseif not Rect.hasPoint(r.buttons, x, y) then
        return { zone = "board" }
    end
    return { zone = "button" }
end

-- Drags. A drag runs from the finger down to the finger up and is the window's when it starts on
-- the window, wherever the finger goes after. Only a drag that starts on the move button moves the
-- window, and one that starts on the divider of the split screen moves the divider; one that
-- starts on the eye hides the window until the finger is lifted; from anywhere else it does
-- nothing, and from the board above all, which is for playing.

-- Starts a drag with the finger down at x, y. False when the point is off the window: the drag is
-- the reader's. Called again with the same point, it goes on with the drag already started. With
-- locked, not even the move button moves the window, as while a promotion waits for its piece.
function Layout:startDrag(x, y, flipped, locked)
    local d = self.drag
    if d and d.x == x and d.y == y then
        return true
    end
    local hit = self:hit(x, y, flipped)
    if not hit then
        self.drag = nil
        return false
    end
    local moves = not locked and hit.button == MOVE_BUTTON
    self.drag = { x = x, y = y, moves = moves, divides = not locked and hit.zone == "divider",
        hides = hit.button == PEEK_BUTTON }
    return true
end

function Layout:isDragging()
    return self.drag ~= nil
end

-- Whether a drag is going on that started as name says ("moves", "divides" or "hides").
local function drag_is(self, name)
    local d = self.drag
    return d ~= nil and d[name]
end

-- True while the finger that went down on the divider of the split screen is still down, so that
-- it can be marked.
function Layout:isDividing()
    return drag_is(self, "divides")
end

-- True while the finger that went down on the eye is still down: the window is not shown.
function Layout:isHidden()
    return drag_is(self, "hides")
end

-- The id of the button held down to drag the window, so that it can be marked while the finger is
-- on it; nil when no drag that moves the window is going on.
function Layout:pressedButton()
    return drag_is(self, "moves") and MOVE_BUTTON or nil
end

-- Where the window would be if the finger, now at x, y, were lifted: a window rect, kept on the
-- screen. Nil when no drag that moves the window is going on.
function Layout:dragRect(x, y)
    if not drag_is(self, "moves") then
        return nil
    end
    local d = self.drag
    return self:fittedRect(self.x + x - d.x, self.y + y - d.y)
end

-- Ends the drag with the finger lifted at x, y, and leaves the window, or the divider, there. True
-- when it moved; else false, and true after it when the window was held by the move button and let
-- go where it was: the reader may not know that the button is dragged.
function Layout:endDrag(x, y)
    local d = self.drag
    local target = self:dragRect(x, y)
    self.drag = nil
    if d and d.divides then
        return self:moveDivider(Split.travel(self.screen_w, self.screen_h, d.x, d.y, x, y))
    elseif not target or (target.x == self.x and target.y == self.y) then
        return false, target ~= nil
    end
    self:moveTo(target.x, target.y)
    return true
end

-- The smallest rect that covers both the window as it was (rects taken before a change) and as
-- it is now. Without previous rects, the window as it is.
function Layout:dirtyRect(previous)
    local now = self:rects().window
    return Rect.union(now, previous and previous.window or now)
end

return Layout
