-- The parts of model/notation.lua written short, for the specs of the moves as they are drawn.
local Parts = {}

-- How each kind of part is written: a figurine as its letter in brackets, a gap as a space, the
-- mark of a move with alternatives as a ring and the start of a variation as a parenthesis.
local SHOWN = {
    text = function(part) return part.text end,
    figurine = function(part) return "[" .. part.piece .. "]" end,
    gap = function() return " " end,
    mark = function() return "°" end,
    open = function() return "(" end,
}

-- Parts as one text.
function Parts.show(parts)
    local out = {}
    for _, part in ipairs(parts) do
        out[#out + 1] = SHOWN[part.kind](part)
    end
    return table.concat(out)
end

-- The parts that carry a field (current, off_line), as one text: a space where others were
-- between them.
function Parts.showWith(parts, field)
    local out, skipped = {}, false
    for _, part in ipairs(parts) do
        if part[field] then
            out[#out + 1] = (skipped and #out > 0 and " " or "") .. SHOWN[part.kind](part)
        end
        skipped = not part[field]
    end
    return table.concat(out)
end

-- Each character of a text 1 wide, a figurine 2, and a gap, a mark and a parenthesis 1.
function Parts.widthOf(part)
    if part.kind == "text" then
        return #part.text:gsub("[\128-\191]", "") -- UTF-8 continuation bytes are no character
    end
    return part.kind == "figurine" and 2 or 1
end

-- Widths in pixels close to those of the interface font for lines of moves line pixels high (see
-- ui/notation.lua): a character a little over half as wide as the text is high, a figurine as
-- wide as it is high, and a gap, a mark and a parenthesis as the gap of the theme.
function Parts.pixelWidthOf(line, gap)
    local text = math.floor(line * 0.6)
    local char = math.ceil(text * 0.55)
    return function(part)
        if part.kind == "text" then
            return Parts.widthOf(part) * char
        end
        return part.kind == "figurine" and text or gap
    end
end

return Parts
