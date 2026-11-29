-- Paints the room of the moves with the lines model/session.lua gives for it, made of the parts
-- of model/notation.lua: the move that led to the position shown in bold, the moves off the
-- current line lighter, with the chess characters of the font as figurines (KOReader finds them in
-- FreeSerif, one of its fallback fonts).
local Kit = require("ui/kit")
local Notation = require("model/notation")
local Rect = require("model/rect")
local Theme = require("ui/theme")

local Strip = {}

-- White's pieces, whichever side moved.
local FIGURINE = { K = "\u{2654}", Q = "\u{2655}", R = "\u{2656}", B = "\u{2657}", N = "\u{2658}" }

-- The start of the variation shown, lighter and never bold, so that it is not read as part of the
-- move after it.
local OPEN = "("

-- A figurine, and the start of a variation, as the text of their characters; other parts as they
-- are.
local function as_text(part)
    if part.kind == "figurine" then
        return { kind = "text", text = FIGURINE[part.piece], current = part.current,
            off_line = part.off_line }
    elseif part.kind == "open" then
        return { kind = "text", text = OPEN, off_line = true }
    end
    return part
end

-- The gray of a part: lighter off the current line; else color, that of the strip when nil.
local function ink_of(part, color)
    local style = Theme.NOTATION
    return part.off_line and style.off_line or color or style.color
end

-- The widget of a text part, in its gray (see ink_of), bold when it is of the current move. The
-- caller frees it.
local function text_widget(part, sizes, color)
    return Theme.text(part.text, sizes.text, ink_of(part, color), part.current)
end

-- The sizes of the parts on a strip of a height, in pixels: the mark of a move with alternatives
-- is a ring as big as a share of the text, after a gap.
local function sizes_of(height)
    local style = Theme.NOTATION
    local text = math.floor(height * style.text_share)
    local radius = math.max(2, math.floor(text * style.mark_radius + 0.5))
    local mark_gap = Theme.px(style.mark_gap)
    return {
        text = text,
        gap = Theme.px(style.gap),
        pad = Theme.px(style.pad),
        indent = Theme.px(style.indent),
        bar = { width = Theme.px(style.bar_width), gap = Theme.px(style.bar_gap) },
        radius = radius,
        mark_gap = mark_gap,
        mark = mark_gap + 2 * radius + 1,
    }
end

-- The measurers made, by the size of the text: each one keeps the widths it measured.
local measurers = {}

-- The width of each part, measuring each text once. A text is as wide as it is in bold, whether it
-- is of the current move or not (drawn regular, it starts at the left of that room), so that
-- stepping along the moves changes which are bold but never how the lines wrap.
local function measurer(sizes)
    if measurers[sizes.text] then
        return measurers[sizes.text]
    end
    local widths = {}
    measurers[sizes.text] = function(part)
        part = as_text(part)
        if part.kind ~= "text" then
            return sizes[part.kind]
        end
        if not widths[part.text] then
            local text = text_widget({ text = part.text, current = true }, sizes)
            widths[part.text] = text:getSize().w
            text:free()
        end
        return widths[part.text]
    end
    return measurers[sizes.text]
end

-- How each kind of part is painted at x on the strip; a gap is only room. The mark of a move with
-- alternatives is a small ring, lighter, raised to the top of the text like a superscript, drawn
-- by hand so that it is no character of the move.
local PAINT = {
    text = function(bb, part, x, rect, sizes, color)
        local text = text_widget(part, sizes, color)
        local _, y = Rect.centred(rect, 0, text:getSize().h)
        text:paintTo(bb, x, y)
        text:free()
    end,
    gap = function() end,
    mark = function(bb, _, x, rect, sizes)
        local r = sizes.radius
        local top = rect.y + math.floor((rect.h - sizes.text) / 2)
        bb:paintCircle(x + sizes.mark_gap + r, top + r, r, Theme.NOTATION.off_line,
            Theme.px(Theme.NOTATION.mark_stroke))
    end,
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

-- The sizes of the parts of the moves as the strip under the board writes them, the height of a
-- line of it.
local function line_sizes()
    return sizes_of(Theme.px(Theme.SIZES.notation))
end

-- The box the moves are written on, in the room of the moves (room as layout:movesRoom gives it):
-- all of it; or, when it has ends (split, over a grid of buttons as wide as it), from the card of
-- the button of its first end to the card of its last, so that it lines up with the buttons.
local function box_of(room)
    local rect = room.rect
    if not room.ends then
        return rect
    end
    local first, last = Kit.card(room.ends[1]), Kit.card(room.ends[2])
    return { x = first.x, y = rect.y, w = last.x + last.w - first.x, h = rect.h }
end

-- The sizes of the parts on the room of the moves, their measure, and the room as the session
-- takes it (see session:notationLines): as wide as its box, inside the pad at both ends.
local function measured(room)
    local sizes = sizes_of(room.line)
    return sizes, measurer(sizes), { width = box_of(room).w - 2 * sizes.pad, rows = room.rows,
        indent = sizes.indent, tree = room.tree, bar = sizes.bar }
end

-- Settles the lines of the room of the moves after a change, before the window is painted (see
-- session:settleLines). Nothing to do when the window has no room of the moves (room nil).
function Strip.settle(room, session)
    if room then
        local _, width_of, moves = measured(room)
        session:settleLines(width_of, moves)
    end
end

-- The lines of moves the session gives for the room of the moves, measured as they are painted
-- (see session:notationLines); and the sizes and the measure of their parts.
function Strip.lines(room, session)
    local sizes, width_of, moves = measured(room)
    return session:notationLines(width_of, moves), sizes, width_of
end

-- Paints the bars of a line of the tree on its row, from left, as high as the row so that those
-- of the rows under it join them; the one that starts there a little lower.
local function paint_bars(bb, row, bars, left)
    local style = Theme.NOTATION
    local inset = Theme.px(style.bar_inset)
    for _, bar in ipairs(bars) do
        local top = bar.starts and inset or 0
        Kit.fill(bb, { x = left + bar.x, y = row.y + top, w = bar.w, h = row.h - top },
            bar.on_line and style.color or style.bar)
    end
end

-- Paints the room of the moves on its ground, split on its box (see box_of; the strip floating has
-- none), with its lines (see Strip.lines), one under another from its top, each from the left of
-- the box and its indent after its bars, inside the pad at both ends.
function Strip.paint(bb, room, session)
    local box = box_of(room)
    Kit.fill(bb, room.rect, Theme.NOTATION.background)
    if room.ends then
        Kit.box(bb, box, Theme.NOTATION.box)
    end
    local lines, sizes, width_of = Strip.lines(room, session)
    local left = box.x + sizes.pad
    for i, line in ipairs(lines) do
        local row = { x = box.x, y = box.y + (i - 1) * room.line, w = box.w, h = room.line }
        paint_bars(bb, row, line.bars, left)
        paint_parts(bb, row, line.parts, sizes, width_of, left + line.indent,
            box.x + box.w - sizes.pad)
    end
end

-- Chips -------------------------------------------------------------------------------------------
--
-- The text of each chip of a fork is its move written as on the strip, in letters as big.

-- How wide the text of each chip of a fork is (chips as session:chips gives them, nil off a
-- fork), and the number of the one of the current line: what Layout:setChips takes.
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
