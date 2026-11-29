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

-- The lines of moves kept above the buttons beside the board, by the axis of the split: more in
-- portrait, where the room beside the board is narrow.
Split.NOTATION_LINES = { y = 3, x = 2 }

-- The least room beside the board, across the split, that the board gives way to: in portrait,
-- LEAST_COLUMNS comfortable cells side by side, so that the buttons keep their size and the tree
-- of moves room to indent; in landscape, a row of comfortable cells and LEAST_LINES lines of moves
-- over it, the gap between them included.
Split.LEAST_COLUMNS = 3
Split.LEAST_LINES = 2

-- The least room beside the board across the split, in the design pixels of sizes (as
-- Layout.new takes them; see Split.LEAST_COLUMNS), for the axis of the split.
function Split.leastRoom(sizes, axis)
    local cell = sizes.split_cell or 0
    if axis == "y" then
        return Split.LEAST_COLUMNS * cell
    end
    return cell + (sizes.spacing or 0) + Split.LEAST_LINES * (sizes.notation or 0)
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

-- The side of the smallest board, with its coordinates, that the board's part has to hold.
local function min_framed(px)
    return FILES * px.min_square + 2 * px.gutter
end

-- The least and the most room, along the split, the book can take on a screen: the board's part
-- keeps room for the smallest board, and the book keeps its least share.
function Split.textLimits(screen_w, screen_h, px)
    local long = lengths(Split.axis(screen_w, screen_h), screen_w, screen_h)
    local panel = min_framed(px) + 2 * px.border + px.divider
    local least = math.floor(Split.MIN_TEXT_SHARE * long + 0.5)
    return least, math.max(least, long - panel)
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
-- (px.least_room, by axis: see Split.leastRoom), and never smaller than its least size: on a
-- screen too small for both, the board keeps its least size and the room beside it gets what is
-- left. Past that, the board stops growing and stays centred.
local function place_board(axis, inner, px)
    local inner_along, inner_cross = lengths(axis, inner.w, inner.h)
    local inner_a, inner_b = lengths(axis, inner.x, inner.y)
    local room = math.min(inner_along, inner_cross - px.least_room[axis] - px.spacing)
    local square = math.max(px.min_square, math.floor((room - 2 * px.gutter) / FILES))
    local framed = FILES * square + 2 * px.gutter
    local frame = along(axis, inner_a + math.floor((inner_along - framed) / 2), framed, inner_b,
        framed)
    local controls_b = inner_b + framed + px.spacing
    local controls = along(axis, inner_a, inner_along, controls_b,
        inner_b + inner_cross - controls_b)
    return square, frame, controls
end

-- The grid of buttons at the foot of the room beside the board (see Split.grid), under some lines
-- of moves and the gap after them.
local function grid_under(axis, controls, px, count, lines)
    local below = controls.y + (lines > 0 and lines * px.notation + px.spacing or 0)
    local room = Rect.band(controls, below, controls.y + controls.h)
    return Split.grid(room, count, px.split_button, axis)
end

-- The buttons at the foot of the room beside the board, under the lines of moves kept for its axis,
-- and the moves over all the room left above them. The buttons are made smaller for the moves, down
-- to the least side of a button; below that, the moves give up lines, down to one.
local function place_controls(axis, controls, px, count)
    local lines = px.notation > 0 and Split.NOTATION_LINES[axis] or 0
    local cells = grid_under(axis, controls, px, count, lines)
    while lines > 1 and math.min(cells[1].w, cells[1].h) < px.min_square do
        lines = lines - 1
        cells = grid_under(axis, controls, px, count, lines)
    end
    local top = cells[1].y
    local buttons = Rect.band(controls, top, controls.y + controls.h)
    if lines == 0 then
        return nil, buttons
    end
    return Rect.band(controls, controls.y, top - px.spacing), buttons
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

-- The chips of a fork (args.chips, the least width of each one, and args.current, the number of
-- the one of the current line) in the room of controls above top, the gap of the moves under them:
-- rows of chips as high as px.chip, with the same edges as the grid, as many as they need while a
-- line of moves fits above them; one row when it does not, lower when the room is, but never lower
-- than a line of moves. Each chip spans the fewest columns of the grid that hold the widest one,
-- so that its edges are those of the cells under it; each row fills from the left. Returns the
-- chips placed (see Chips.place), the block of their rows and its top; none when there are no
-- chips or no room for them, as with the drawer open over it all.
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
    local block = { x = grid.left, y = bottom - fit.rows * h, w = grid.right - grid.left,
        h = fit.rows * h }
    local placed = Chips.place(fit, block, function(j) return column_edge(grid, j * span) end)
    return placed, block, block.y
end

-- The buttons by priority at the foot of the room beside the board, the drawer above them when
-- open (rows of the same cells), the chips of a fork above them (see place_chips), and the moves
-- over the room left above it all, when a line fits.
local function place_by_priority(controls, px, row)
    local grid = Split.priorityGrid(controls, px, row.count, row.navigation)
    local rows = grid.rows + (row.drawer and grid.drawer_rows or 0)
    local top = controls.y + controls.h - rows * grid.h
    local buttons = Rect.band(controls, top, controls.y + controls.h)
    local chips, block
    chips, block, top = place_chips(controls, grid, px, row, top)
    local moves = Rect.band(controls, controls.y, top - px.spacing)
    if px.notation > 0 and moves.h >= px.notation then
        return moves, buttons, grid, chips, block
    end
    return nil, buttons, grid, chips, block
end

-- The split placed: rects, every rect of the split, as Layout:rects names them (controls is the
-- room beside the board, for the moves and the buttons; for a row by priority, as long as the
-- board along the split; chips, the block of the chips of a fork); square, the side of a square;
-- frame, the board with its coordinates; grid, the grid of Split.priorityGrid when the row shown
-- is by priority; and chips, the chips placed (see place_chips). args: screen_w, screen_h, px (the sizes in pixels, as Layout keeps them),
-- text_first (the book above or on the left), text (its room along the split, from
-- Split.textLength), count (how many buttons the row shown has) and, for a row by priority,
-- navigation (how many of them step along the line), drawer (whether the drawer of the buttons
-- hidden is open), chips and current (the chips of a fork: see place_chips).
function Split.rects(args)
    local px = args.px
    local axis = Split.axis(args.screen_w, args.screen_h)
    local long, cross = lengths(axis, args.screen_w, args.screen_h)
    local rects = parts(axis, long, cross, px, args.text_first, args.text)
    local square, frame, controls = place_board(axis, rects.inner, px)
    local g, side = px.gutter, FILES * square
    rects.board = { x = frame.x + g, y = frame.y + g, w = side, h = side }
    local grid, chips
    if args.navigation then
        controls = beside_frame(axis, controls, frame)
        rects.notation, rects.buttons, grid, chips, rects.chips =
            place_by_priority(controls, px, args)
    else
        rects.notation, rects.buttons = place_controls(axis, controls, px, args.count)
    end
    rects.controls = controls
    return { rects = rects, square = square, frame = frame, grid = grid, chips = chips }
end

-- Buttons by priority ---------------------------------------------------------------------------
--
-- The main row while split shows as many buttons as fit at a comfortable size, the ones of most
-- priority, in a grid at the foot of the room beside the board; when not all fit, the last cell
-- has the three dots, which open a drawer with the others right above the grid, over the moves.

-- The most of the height of its room the grid takes, unless it needs more for its least cells.
Split.GRID_SHARE = 1 / 3
-- The buttons, besides those that step along the line and the three dots, the grid always has
-- room for.
Split.LEAST_OTHERS = 2
-- The fewest columns of the grid.
local MIN_COLUMNS = 2

-- The grid of want.count buttons with cells at most side high: columns as many as fit at the
-- comfortable size (want.comfortable), or at side when smaller; rows as many as its share of the
-- room holds, but never fewer than its least cells (want.least) need nor more than all the buttons
-- do; and how many rows the drawer takes.
local function grid_of(room, px, want, side)
    local count = want.count
    local columns = math.max(MIN_COLUMNS, math.floor(room.w / math.min(side, want.comfortable)))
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
-- room left for a line of moves and for the drawer. Returns columns, rows, the least size of a
-- cell (w, h), the left and right edges of the grid and its bottom (left, right, bottom), how many
-- buttons it shows (shown; the three dots are not counted) and how many it hides (hidden), and the
-- rows of the drawer. The grid spans the width of room unless its cells are at their most; then
-- it is at the right of room.
function Split.priorityGrid(room, px, count, navigation)
    local smallest = math.max(px.split_least, 1)
    local want = { count = count, least = math.min(count, navigation + Split.LEAST_OTHERS + 1),
        comfortable = math.max(px.split_cell, smallest) }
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

-- Where each button of a grid goes, as { id, column, row } for Split.cell. ids: the buttons by
-- priority; navigation: those of them that step along the line, from the left. Those that show
-- are the first ids: the navigation ones at the right end of the bottom row (from there up, if
-- the row is narrower), the others in the cells left, by priority, from the bottom row upwards and
-- from left to right. When some are hidden, the last of the cells left has the three dots (more),
-- and the hidden ones go in the drawer: rows of the same cells right above the grid, by priority
-- from the row nearest it and from left to right. A row not full is the top one, of the grid or of
-- the drawer, with its buttons on its right.
function Split.arrange(grid, ids, navigation)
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

-- The cells of a grid of count buttons in rect, from the top left, row by row: as many columns as
-- make the smaller side of a cell the biggest, all the same size and no bigger than max (none when
-- 0 or nil). The grid is centred in rect; given the axis of the split, it goes to the foot of rect
-- instead, and in portrait to its right, the far side from the board, so that the room left over
-- is between the board and the buttons, and above them for the moves.
function Split.grid(rect, count, max, axis)
    local cap = (max or 0) > 0 and max or math.huge
    local best
    for columns = 1, count do
        local rows = math.ceil(count / columns)
        local w = math.min(cap, math.floor(rect.w / columns))
        local h = math.min(cap, math.floor(rect.h / rows))
        if not best or math.min(w, h) > math.min(best.w, best.h) then
            best = { columns = columns, rows = rows, w = w, h = h }
        end
    end
    local spare_w, spare_h = rect.w - best.columns * best.w, rect.h - best.rows * best.h
    local x0 = rect.x + (axis == "y" and spare_w or math.floor(spare_w / 2))
    local y0 = rect.y + (axis and spare_h or math.floor(spare_h / 2))
    local cells = {}
    for i = 1, count do
        local col, row = (i - 1) % best.columns, math.floor((i - 1) / best.columns)
        cells[i] = { x = x0 + col * best.w, y = y0 + row * best.h, w = best.w, h = best.h }
    end
    return cells
end

-- How far the divider moved along the split when a finger went from one point to another.
function Split.travel(screen_w, screen_h, from_x, from_y, to_x, to_y)
    if Split.axis(screen_w, screen_h) == "y" then
        return to_y - from_y
    end
    return to_x - from_x
end

return Split
