-- Geometry of the split screen: the book on one part of the screen and the board on the other.
--
-- The screen is split across its long side: in portrait the book is above or below the board, in
-- landscape on its left or its right. The board takes the whole of its part across the split, and
-- its buttons go beside it, on the far side from the book: to its right in portrait, under it in
-- landscape. A divider on the edge of the board's part, next to the book, is dragged to give
-- the book more or less room. Rectangles are plain tables { x, y, w, h } in whole pixels.
local Chips = require("model/chips")
local Rect = require("model/rect")

local Split = {}

local FILES = 8

-- The share of the screen, along the split, the book takes on first split.
Split.TEXT_SHARE = 0.5
-- The least share of the screen, along the split, kept for the book.
Split.MIN_TEXT_SHARE = 0.25

-- The least room beside the board, across the split, that the board gives way to: in portrait,
-- split_room of the sizes, so that the buttons keep a size to tap and the tree of moves room to
-- indent; in landscape, a row of comfortable cells and LEAST_LINES lines of moves over it, the gap
-- between them included.
Split.LEAST_LINES = 1

-- The least room beside the board across the split, in the design pixels of sizes (as
-- Layout.new takes them; see Split.LEAST_LINES), for the axis of the split.
function Split.leastRoom(sizes, axis)
    if axis == "y" then
        return sizes.split_room or 0
    end
    return (sizes.split_cell or 0) + (sizes.spacing or 0)
        + Split.LEAST_LINES * (sizes.notation or 0)
end

-- The axis the screen is split along: "y" when it is taller than wide, else "x".
function Split.axis(screen_w, screen_h)
    return screen_h >= screen_w and "y" or "x"
end

-- A rect from where it starts and how long it is along the axis of the split (a, len) and across
-- it (b, cross).
local function along(axis, a, len, b, cross)
    if axis == "y" then
        return { x = b, y = a, w = cross, h = len }
    end
    return { x = a, y = b, w = len, h = cross }
end

-- The length of the screen along the axis of the split, and across it.
local function lengths(axis, screen_w, screen_h)
    if axis == "y" then
        return screen_h, screen_w
    end
    return screen_w, screen_h
end

-- The side of a square of a board with its coordinates in room pixels, never under the least.
local function square_in(room, px)
    return math.max(px.min_square, math.floor((room - 2 * px.gutter) / FILES))
end

-- The side of a board of squares of a side with its coordinates.
local function framed(square, px)
    return FILES * square + 2 * px.gutter
end

-- How much the board leaves beside it across the split, on a screen split along axis: the least
-- room for the moves and the buttons, with the gap on both its sides, next to the board and next
-- to the edge of the screen, so that what is in it runs into neither.
local function left_beside(axis, px)
    return px.least_room[axis] + 2 * px.spacing
end

-- The biggest square of the board on a screen split along axis, whose length across the split
-- is cross: the board leaves the room beside it its least (see place_board).
local function biggest_square(axis, cross, px)
    return square_in(cross - 2 * px.border - left_beside(axis, px), px)
end

-- How long the board's part is, along the split, for a board of squares of a side: the board with
-- its coordinates, the borders and the divider.
local function panel_for(square, px)
    return framed(square, px) + 2 * px.border + px.divider
end

-- The least and the most room, along the split, the book can take on a screen: the board's part
-- keeps room for the smallest board, and is never longer than the biggest board needs, as no part
-- of it could use the rest; the book keeps its least share. The limits are those of the screen,
-- whatever row of buttons shows beside the board.
function Split.textLimits(screen_w, screen_h, px)
    local axis = Split.axis(screen_w, screen_h)
    local long, cross = lengths(axis, screen_w, screen_h)
    local least = math.max(math.floor(Split.MIN_TEXT_SHARE * long + 0.5),
        long - panel_for(biggest_square(axis, cross, px), px))
    return least, math.max(least, long - panel_for(px.min_square, px))
end

-- A room for the book along the split, kept within its limits.
function Split.fitText(screen_w, screen_h, px, text)
    local least, most = Split.textLimits(screen_w, screen_h, px)
    return math.max(least, math.min(most, math.floor(text + 0.5)))
end

-- The room, along the split, the book takes with a share of the screen, within its limits.
function Split.textLength(screen_w, screen_h, px, share)
    local long = lengths(Split.axis(screen_w, screen_h), screen_w, screen_h)
    return Split.fitText(screen_w, screen_h, px, share * long)
end

-- The share of the screen, along the split, that a room for the book is.
function Split.shareOf(screen_w, screen_h, text)
    local long = lengths(Split.axis(screen_w, screen_h), screen_w, screen_h)
    return text / long
end

-- The book's part, the board's part with the divider at its edge next to the book, and the room
-- inside the board's part for the board and its buttons, along and across the split.
local function parts(axis, long, cross, px, text_first, text)
    local panel = long - text
    local book_at = text_first and 0 or panel
    local panel_at = text_first and text or 0
    local divider_at = text_first and panel_at or panel - px.divider
    local inner_at = panel_at + (text_first and px.divider or 0) + px.border
    return {
        reader = along(axis, book_at, text, 0, cross),
        window = along(axis, panel_at, panel, 0, cross),
        divider = along(axis, divider_at, px.divider, 0, cross),
        inner = along(axis, inner_at, panel - px.divider - 2 * px.border, px.border,
            cross - 2 * px.border),
    }
end

-- The board with its coordinate strips at the start of inner across the split, centred along it,
-- as big as fits while leaving the moves and the buttons their least room beside it
-- (px.least_room, by axis: see Split.leastRoom) between the gaps of left_beside, and never smaller
-- than its least size: on a screen too small for both, the board keeps its least size and the room
-- beside it gets what is left. The part is never longer than the biggest board needs (see
-- Split.textLimits), so the board at its biggest fills it.
local function place_board(axis, inner, px)
    local inner_along, inner_cross = lengths(axis, inner.w, inner.h)
    local inner_a, inner_b = lengths(axis, inner.x, inner.y)
    local room = math.min(inner_along, inner_cross - left_beside(axis, px))
    local square = square_in(room, px)
    local side = framed(square, px)
    local frame = along(axis, inner_a + math.floor((inner_along - side) / 2), side, inner_b, side)
    local controls_b = inner_b + side + px.spacing
    local controls = along(axis, inner_a, inner_along, controls_b,
        inner_b + inner_cross - px.spacing - controls_b)
    return square, frame, controls
end

-- The part of controls as long, along the split, as the board with its coordinates (frame), so
-- that what is in it lines up with the board.
local function beside_frame(axis, controls, frame)
    local frame_a = lengths(axis, frame.x, frame.y)
    local framed = lengths(axis, frame.w, frame.h)
    local _, b = lengths(axis, controls.x, controls.y)
    local _, cross = lengths(axis, controls.w, controls.h)
    return along(axis, frame_a, framed, b, cross)
end

-- The x of the left edge of column j + 1 of a grid (j from 0; j = grid.columns: its right edge).
local function column_edge(grid, j)
    if j >= grid.columns then
        return grid.right
    end
    return Split.cell(grid, j + 1, 1).x
end

-- The fewest columns of a grid side by side that are at least width wide wherever they start; all
-- of them when none are.
local function columns_for(grid, width)
    for span = 1, grid.columns do
        local narrowest = math.huge
        for j = 0, grid.columns - span do
            narrowest = math.min(narrowest, column_edge(grid, j + span) - column_edge(grid, j))
        end
        if narrowest >= width then
            return span
        end
    end
    return grid.columns
end

-- The band from top down to bottom (both from the top of the screen) as wide as a grid, so that
-- what is in it lines up with the cells under it.
local function over_grid(grid, top, bottom)
    return Rect.band({ x = grid.left, w = grid.right - grid.left }, top, bottom)
end

-- The chips of a fork (args.chips, the least width of each one, and args.current, the number of
-- the one of the current line) in the room of controls above top, the gap of the moves under them:
-- rows of chips as high as px.chip, with the same edges as the grid, as many as they need while a
-- line of moves fits above them; one row when it does not, lower when the room is, but never lower
-- than a line of moves. Each chip spans the fewest columns of the grid that hold the widest one,
-- so that its edges are those of the cells under it; each row fills from the left. Returns the
-- chips placed (see Chips.place), the block of their rows and its top; none when there are no
-- chips or no room for them.
local function place_chips(controls, grid, px, args, top)
    local needs = args.chips or {}
    local bottom = top - px.spacing
    local room = bottom - controls.y
    if #needs == 0 or room < math.max(px.notation, 1) then
        return nil, nil, top
    end
    local h = math.min(px.chip, room)
    local most = math.max(1, math.floor((room - px.notation - px.spacing) / h))
    local span = columns_for(grid, Chips.widest(needs))
    local fit = Chips.fitPerRow(#needs, math.floor(grid.columns / span), most, args.current)
    local block = over_grid(grid, bottom - fit.rows * h, bottom)
    local placed = Chips.place(fit, block, function(j) return column_edge(grid, j * span) end)
    return placed, block, block.y
end

-- The buttons by priority at the foot of the room beside the board, in a grid of at least columns
-- (see Split.priorityGrid), the chips of a fork above them (see place_chips), and the moves over
-- the room left above it all, as wide as the grid, when a line fits. With the drawer open, its
-- rows of the same cells right above the grid, and neither moves nor chips: the room above the
-- drawer is left empty.
local function place_by_priority(controls, px, row, columns)
    local grid = Split.priorityGrid(controls, px, row.count, row.navigation, row.all, columns)
    local rows = grid.rows + (row.drawer and grid.drawer_rows or 0)
    local top = controls.y + controls.h - rows * grid.h
    local buttons = Rect.band(controls, top, controls.y + controls.h)
    if row.drawer then
        return nil, buttons, grid
    end
    local chips, block
    chips, block, top = place_chips(controls, grid, px, row, top)
    local moves = over_grid(grid, controls.y, top - px.spacing)
    if px.notation > 0 and moves.h >= px.notation then
        return moves, buttons, grid, chips, block
    end
    return nil, buttons, grid, chips, block
end

-- The parts of the screen with the book text long along the split (see parts), the side of a square
-- of the board, the board with its coordinates (frame) and the room beside it as long as the board
-- along the split (controls), for the args of Split.rects.
local function place_parts(args, text)
    local axis = Split.axis(args.screen_w, args.screen_h)
    local long, cross = lengths(axis, args.screen_w, args.screen_h)
    local rects = parts(axis, long, cross, args.px, args.text_first, text)
    local square, frame, controls = place_board(axis, rects.inner, args.px)
    return rects, square, frame, beside_frame(axis, controls, frame)
end

-- The least columns of the grid of the row shown (args of Split.rects): while the board is bigger
-- than at the default split (the book at Split.TEXT_SHARE), those of the grid there, so that a
-- board that grows makes the cells smaller instead of dropping a column; none else.
local function kept_columns(args)
    local default = Split.textLength(args.screen_w, args.screen_h, args.px, Split.TEXT_SHARE)
    if args.text >= default then
        return nil
    end
    local _, _, _, controls = place_parts(args, default)
    return Split.priorityGrid(controls, args.px, args.count, args.navigation, args.all).columns
end

-- The split placed: rects, every rect of the split, as Layout:rects names them (controls is the
-- room beside the board, for the moves and the buttons, as long as the board along the split;
-- chips, the block of the chips of a fork); square, the side of a square; frame, the board with
-- its coordinates; grid, the grid of Split.priorityGrid the buttons of the row shown go in; and
-- chips, the chips placed (see place_chips). args: screen_w, screen_h, px (the sizes in pixels, as
-- Layout keeps them), text_first (the book above or on the left), text (its room along the split,
-- from Split.textLength), count (how many buttons the row shown has), navigation (how many of
-- them step along the line), all (whether the row shows all its buttons, hiding none), drawer
-- (whether the drawer of the buttons hidden is open), chips and current (the chips of a fork: see
-- place_chips).
function Split.rects(args)
    local px = args.px
    local rects, square, frame, controls = place_parts(args, args.text)
    local g, side = px.gutter, FILES * square
    rects.board = { x = frame.x + g, y = frame.y + g, w = side, h = side }
    local grid, chips
    rects.notation, rects.buttons, grid, chips, rects.chips =
        place_by_priority(controls, px, args, kept_columns(args))
    rects.controls = controls
    return { rects = rects, square = square, frame = frame, grid = grid, chips = chips }
end

-- Buttons by priority ---------------------------------------------------------------------------
--
-- The main row while split shows as many buttons as fit at a comfortable size, the ones of most
-- priority, in a grid at the foot of the room beside the board; when not all fit, the last cell
-- has the three dots, which open a drawer with the others right above the grid, in place of the
-- moves. A row that hides none, as the editor's, shows them all in the same grid, its cells up to
-- their most instead of the comfortable size. A board bigger than at the default split leaves the
-- grid the columns it has there, its cells smaller (see kept_columns).

-- The most of the height of its room the grid takes, unless it needs more for its least cells.
Split.GRID_SHARE = 1 / 3
-- The buttons, besides those that step along the line and the three dots, the grid always has
-- room for.
Split.LEAST_OTHERS = 2
-- The fewest columns of the grid.
local MIN_COLUMNS = 2

-- How many columns a grid has in room with cells at most side wide: as many as fit at the
-- comfortable size (want.comfortable), or at side when smaller, and never fewer than want.columns
-- while they fit at the least side (want.smallest).
local function columns_in(room, want, side)
    local fit = math.floor(room.w / math.min(side, want.comfortable))
    local kept = math.min(want.columns or 0, math.floor(room.w / want.smallest))
    return math.max(MIN_COLUMNS, fit, kept)
end

-- The grid of want.count buttons with cells at most side high: its columns (see columns_in); rows
-- as many as its share of the room holds, but never fewer than its least cells (want.least) need
-- nor more than all the buttons do; and how many rows the drawer takes.
local function grid_of(room, px, want, side)
    local count = want.count
    local columns = columns_in(room, want, side)
    local w = math.floor(room.w / columns)
    local capped = px.split_button > 0 and w >= px.split_button
    if capped then
        w = px.split_button
    end
    local h = math.min(side, w)
    local by_share = math.floor(Split.GRID_SHARE * room.h / h)
    local rows = math.min(math.ceil(count / columns),
        math.max(math.ceil(want.least / columns), by_share))
    local cells = rows * columns
    local hidden = cells < count and count - (cells - 1) or 0
    local right = room.x + room.w
    return { columns = columns, rows = rows, w = w, h = h,
        left = capped and right - columns * w or room.x,
        right = right, bottom = room.y + room.h, shown = hidden > 0 and cells - 1 or count,
        hidden = hidden, drawer_rows = math.ceil(hidden / columns) }
end

-- Whether a grid leaves a line of moves above it, and the drawer, open, inside the room.
local function grid_fits(grid, room, px)
    local line = px.notation > 0 and px.notation + px.spacing or 0
    return grid.rows * grid.h + line <= room.h
        and (grid.rows + grid.drawer_rows) * grid.h <= room.h
end

-- The grid of count buttons by priority at the foot of room, navigation of them the ones that
-- step along the line, with the sizes of px: split_cell (the comfortable side of a cell, the least
-- before a column is dropped), split_button (the most; 0 for no limit) and split_least (the least
-- side of a cell). Its cells are as big as fit, from the comfortable size down to the least, with
-- room left for a line of moves and for the drawer. With all, it hides none: it has rows for all
-- of them, and its cells start from the most instead of the comfortable size. With columns, it
-- keeps at least that many, their cells under the comfortable size, while they fit at the least.
-- Returns columns, rows, the least size of a cell (w, h), the left and right edges of the grid and
-- its bottom (left, right, bottom), how many buttons it shows (shown; the three dots are not
-- counted) and how many it hides (hidden), and the rows of the drawer. The grid spans the width of
-- room unless its cells are at their most; then it is at the right of room.
function Split.priorityGrid(room, px, count, navigation, all, columns)
    local smallest = math.max(px.split_least, 1)
    local least = all and count or math.min(count, navigation + Split.LEAST_OTHERS + 1)
    local want = { count = count, least = least, columns = columns, smallest = smallest,
        comfortable = math.max(all and px.split_button or px.split_cell, smallest) }
    local side = math.floor(room.w / math.max(MIN_COLUMNS, math.floor(room.w / want.comfortable)))
    local grid
    repeat
        grid = grid_of(room, px, want, side)
        side = side - 1
    until grid_fits(grid, room, px) or side < smallest
    return grid
end

-- The cell of a grid at a column (1 on the left) and a row (1 at the bottom; the rows above the
-- grid are the drawer's). The columns share the width of the grid: some may be a pixel wider.
function Split.cell(grid, column, row)
    local span = grid.right - grid.left
    local x = grid.left + math.floor((column - 1) * span / grid.columns)
    return { x = x, y = grid.bottom - row * grid.h,
        w = grid.left + math.floor(column * span / grid.columns) - x, h = grid.h }
end

-- The cell number k (from 0) of the rows of a grid from first_row upwards, each row from its left,
-- or from its right when from_right.
local function nth_cell(grid, k, first_row, from_right)
    local column = 1 + k % grid.columns
    return { column = from_right and grid.columns + 1 - column or column,
        row = first_row + math.floor(k / grid.columns) }
end

local function key_of(at)
    return at.column .. "," .. at.row
end

-- The cells of a list, in the order they are filled, that n buttons take: those left empty are
-- the first ones of the top row, so that its buttons are on its right, like those of the rows
-- under it, and the hole is at the top left.
local function right_aligned(cells, n)
    local first = #cells
    while first > 1 and cells[first - 1].row == cells[#cells].row do
        first = first - 1
    end
    for _ = 1, #cells - n do
        table.remove(cells, first)
    end
    return cells
end

-- The orders Split.arrange puts buttons in a grid: by priority, or as a palette is read.
Split.BY_PRIORITY, Split.READING = "priority", "reading"

-- The buttons of a grid that hides none, in reading order: from the top left, row by row
-- downwards, in as few rows as they take at the foot of the grid; a row not full is the bottom
-- one, with its buttons from the left.
local function in_reading_order(grid, ids)
    local rows = math.ceil(#ids / grid.columns)
    local placed = { shown = {}, drawer = {} }
    for i, id in ipairs(ids) do
        local k = i - 1
        placed.shown[i] = { id = id, column = 1 + k % grid.columns,
            row = rows - math.floor(k / grid.columns) }
    end
    return placed
end

-- Where each button of a grid goes, as { id, column, row } for Split.cell. order: Split.READING
-- for a grid that hides none and has no navigation, as a palette is read (see in_reading_order);
-- else, and by default, Split.BY_PRIORITY. By priority, ids are the buttons by priority, and
-- navigation those of them that step along the line, from the left. Those that show are the first
-- ids: the navigation ones at the right end of the bottom row (from there up, if the row is
-- narrower), the others in the cells left, by priority, from the bottom row upwards and from left
-- to right. When some are hidden, the last of the cells left has the three dots (more), and the
-- hidden ones go in the drawer: rows of the same cells right above the grid, by priority from the
-- row nearest it and from left to right. A row not full is the top one, of the grid or of the
-- drawer, with its buttons on its right.
function Split.arrange(grid, ids, navigation, order)
    if order == Split.READING then
        assert(grid.hidden == 0 and #navigation == 0, "a grid read in order hides none")
        return in_reading_order(grid, ids)
    end
    local at_navigation, taken = {}, {}
    for i, id in ipairs(navigation) do
        local at = nth_cell(grid, #navigation - i, 1, true)
        at_navigation[id], taken[key_of(at)] = at, true
    end
    local free = {}
    for k = 0, grid.rows * grid.columns - 1 do
        local at = nth_cell(grid, k, 1)
        if not taken[key_of(at)] then
            free[#free + 1] = at
        end
    end
    local drawer = {}
    for k = 0, grid.drawer_rows * grid.columns - 1 do
        drawer[#drawer + 1] = nth_cell(grid, k, grid.rows + 1)
    end
    local placed = { shown = {}, drawer = {} }
    placed.more = grid.hidden > 0 and table.remove(free) or nil
    right_aligned(free, grid.shown - #navigation)
    right_aligned(drawer, grid.hidden)
    for i, id in ipairs(ids) do
        local list, cells = placed.shown, free
        if i > grid.shown then
            list, cells = placed.drawer, drawer
        end
        local at = at_navigation[id] or table.remove(cells, 1)
        list[#list + 1] = { id = id, column = at.column, row = at.row }
    end
    return placed
end

-- How far the divider moved along the split when a finger went from one point to another.
function Split.travel(screen_w, screen_h, from_x, from_y, to_x, to_y)
    if Split.axis(screen_w, screen_h) == "y" then
        return to_y - from_y
    end
    return to_x - from_x
end

return Split
