-- The geometry of the window floating over the page: how big it is for a side of a square, where
-- it can go on the screen, and where its board, its strip and its buttons are in it. Sizes are in
-- whole pixels (px as model/layout.lua scales them); model/layout.lua keeps the place and the
-- square and asks this module.
local Rect = require("model/rect")

local Floating = {}

local BOARD_SHARE = 0.6 -- of the short side of the screen, on first open
local FILES = 8

-- The biggest square size that fits the screen with the controls, and never under the minimum.
function Floating.maxSquare(screen_w, screen_h, px)
    local room_w = screen_w - 2 * (px.margin + px.border + px.gutter)
    local room_h = screen_h - 2 * (px.margin + px.border + px.gutter) - px.notation - px.row
    return math.max(px.min_square, math.floor(math.min(room_w, room_h) / FILES))
end

-- A square size within the limits: the minimum and the biggest that fits.
function Floating.fittedSquare(size, screen_w, screen_h, px)
    return Rect.clamp(size, px.min_square, Floating.maxSquare(screen_w, screen_h, px))
end

-- The square size the window opens with: near the share of the short side asked for.
function Floating.defaultSquare(screen_w, screen_h, px)
    local size = math.floor(BOARD_SHARE * math.min(screen_w, screen_h) / FILES)
    return Floating.fittedSquare(size, screen_w, screen_h, px)
end

-- The side of the board with the strips of coordinates around it, as wide as the rows below it.
function Floating.framedSide(square, px)
    return FILES * square + 2 * px.gutter
end

-- Whether count buttons fit side by side under the board at their usual width.
function Floating.fitsOneRow(count, square, px)
    return count * px.button <= Floating.framedSide(square, px)
end

-- The height of the strip of moves, or, with one_row (the row shown takes all its buttons in one
-- row), of the gap that sets them apart from the board in its place.
function Floating.stripHeight(one_row, px)
    return one_row and px.spacing or px.notation
end

-- The width and the height of the window for a side of a square and a strip that high.
function Floating.size(square, px, strip)
    local framed = Floating.framedSide(square, px)
    return framed + 2 * px.border, framed + strip + px.row + 2 * px.border
end

-- The top left corner of a window w by h in its default place: centred, at the bottom.
function Floating.defaultPlace(w, h, screen_w, screen_h, px)
    return math.floor((screen_w - w) / 2), math.max(0, screen_h - px.margin - h)
end

-- One coordinate of the window, kept on the screen and off its edge by the margin when there is
-- room for it.
local function fit(pos, size, screen, margin)
    if size + 2 * margin > screen then
        margin = 0
    end
    return Rect.clamp(math.floor(pos + 0.5), margin, math.max(margin, screen - margin - size))
end

-- The rect of a window w by h with its top left corner at x, y, or at the nearest place that
-- keeps it on the screen.
function Floating.fitted(x, y, w, h, screen_w, screen_h, margin)
    return { x = fit(x, w, screen_w, margin), y = fit(y, h, screen_h, margin), w = w, h = h }
end

-- The parts of the window in rect window, for a side of a square and a strip strip high: window,
-- inner (inside the border), board, buttons and, when strip_kind names it ("notation" or "chips"),
-- the strip between the board and the buttons. Also frame, the board with the strips of
-- coordinates around it, for those to be added.
function Floating.rects(window, square, px, strip, strip_kind)
    local side = FILES * square
    local left, top = window.x + px.border, window.y + px.border
    local g = px.gutter
    local framed = Floating.framedSide(square, px)
    local rects = {
        window = window,
        inner = Rect.inset(window, px.border),
        board = { x = left + g, y = top + g, w = side, h = side },
        buttons = { x = left, y = top + framed + strip, w = framed, h = px.row },
    }
    if strip_kind then
        rects[strip_kind] = { x = left, y = top + framed, w = framed, h = strip }
    end
    return rects, { x = left, y = top, w = framed, h = framed }
end

-- Buttons side by side in rect, each { id, rect }: left ones from its left edge, in order, then
-- right ones from its right edge, the first one at it. When they do not all fit at width, they
-- are narrowed until they do.
function Floating.placeButtons(rect, left, right, width)
    local bw = math.min(width, math.floor(rect.w / (#left + #right)))
    local list = {}
    local function add(id, x)
        list[#list + 1] = { id = id, rect = { x = x, y = rect.y, w = bw, h = rect.h } }
    end
    for i, id in ipairs(left) do
        add(id, rect.x + (i - 1) * bw)
    end
    for i = #right, 1, -1 do
        add(right[i], rect.x + rect.w - i * bw)
    end
    return list
end

return Floating
