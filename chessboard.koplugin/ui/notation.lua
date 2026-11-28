-- Paints the strip under the board with the moves of the line, as model/notation.lua writes them,
-- the one that led to the position shown in bold, with the chess characters of the font as
-- figurines (KOReader finds them in FreeSerif, one of its fallback fonts).
local Kit = require("ui/kit")
local Notation = require("model/notation")
local Rect = require("model/rect")
local Theme = require("ui/theme")

local Strip = {}

-- White's pieces, whichever side moved.
local FIGURINE = { K = "\u{2654}", Q = "\u{2655}", R = "\u{2656}", B = "\u{2657}", N = "\u{2658}" }

-- A figurine as the text of its character; other parts as they are.
local function as_text(part)
    if part.kind == "figurine" then
        return { kind = "text", text = FIGURINE[part.piece], current = part.current }
    end
    return part
end

-- The widget of a text part, in a gray (that of the strip when nil), bold when it is of the
-- current move. The caller frees it.
local function text_widget(part, sizes, color)
    return Theme.text(part.text, sizes.text, color or Theme.NOTATION.color, part.current)
end

-- The sizes of the parts on a strip of a height, in pixels.
local function sizes_of(height)
    local style = Theme.NOTATION
    return {
        text = math.floor(height * style.text_share),
        gap = Theme.px(style.gap),
        pad = Theme.px(style.pad),
    }
end

-- The measurers made, by the size of the text: each one keeps the widths it measured.
local measurers = {}

-- The width of each part, measuring each text once.
local function measurer(sizes)
    if measurers[sizes.text] then
        return measurers[sizes.text]
    end
    local widths = {}
    measurers[sizes.text] = function(part)
        part = as_text(part)
        if part.kind == "gap" then
            return sizes.gap
        end
        local key = (part.current and "b:" or "r:") .. part.text
        if not widths[key] then
            local text = text_widget(part, sizes)
            widths[key] = text:getSize().w
            text:free()
        end
        return widths[key]
    end
    return measurers[sizes.text]
end

-- How each kind of part is painted at x on the strip; a gap is only room.
local PAINT = {
    text = function(bb, part, x, rect, sizes, color)
        local text = text_widget(part, sizes, color)
        local _, y = Rect.centred(rect, 0, text:getSize().h)
        text:paintTo(bb, x, y)
        text:free()
    end,
    gap = function() end,
}

-- Paints parts side by side in rect from x, in a gray (see text_widget), up to right; the parts
-- that do not fit whole are left out.
local function paint_parts(bb, rect, parts, sizes, width_of, x, right, color)
    for _, part in ipairs(parts) do
        local w = width_of(part)
        if x + w > right then
            return
        end
        local shown = as_text(part)
        PAINT[shown.kind](bb, shown, x, rect, sizes, color)
        x = x + w
    end
end

-- Paints the parts of one line on the strip, from its left.
local function paint_line(bb, rect, parts, sizes, width_of)
    paint_parts(bb, rect, parts, sizes, width_of, rect.x + sizes.pad, rect.x + rect.w - sizes.pad)
end

-- The sizes of the parts of the moves as the strip under the board writes them, the height of a
-- line of it.
local function line_sizes()
    return sizes_of(Theme.px(Theme.SIZES.notation))
end

-- Paints the strip in rect with the moves of the session view (view.notation), in as many lines
-- of the height of the strip under the board as fit in it.
function Strip.paint(bb, rect, notation)
    Kit.fill(bb, rect, Theme.NOTATION.background)
    local line_h = math.min(rect.h, Theme.px(Theme.SIZES.notation))
    local sizes = sizes_of(line_h)
    local width_of = measurer(sizes)
    local lines = Notation.lines(notation.moves, notation.numbered, width_of,
        rect.w - 2 * sizes.pad, math.floor(rect.h / line_h), notation.current)
    for i, parts in ipairs(lines) do
        local line = { x = rect.x, y = rect.y + (i - 1) * line_h, w = rect.w, h = line_h }
        paint_line(bb, line, parts, sizes, width_of)
    end
end

-- Chips -------------------------------------------------------------------------------------------
--
-- The text of each chip of a fork is its move written as on the strip, in letters as big.

-- How wide the text of each chip of a fork is (chips as session:chips gives them, nil off a
-- fork), and the number of the one of the current line: what Layout:useChips asks for.
function Strip.chipWidths(chips)
    if not chips then
        return {}, 0
    end
    local width_of = measurer(line_sizes())
    local widths = {}
    for i, parts in ipairs(Notation.chips(chips.moves, chips.numbered, chips.current)) do
        widths[i] = Notation.width(parts, width_of)
    end
    return widths, chips.current
end

-- Paints the text of the chip of number index of a fork (chips as session:chips gives them)
-- centred in rect, in a gray.
function Strip.paintChip(bb, rect, chips, index, color)
    local sizes = line_sizes()
    local width_of = measurer(sizes)
    local parts = Notation.chips(chips.moves, chips.numbered, chips.current)[index]
    local x = Rect.centred(rect, Notation.width(parts, width_of), 0)
    paint_parts(bb, rect, parts, sizes, width_of, x, rect.x + rect.w, color)
end

return Strip
