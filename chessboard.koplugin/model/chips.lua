-- The chips of a fork: one per continuation of the position shown, to tap to enter it. Which of
-- them show and where each one goes, in rows of chips of the same width.
--
-- Rectangles are plain tables { x, y, w, h } in whole pixels.
local Chips = {}

-- The width of the widest chip, at least 1.
function Chips.widest(widths)
    local widest = 1
    for _, w in ipairs(widths) do
        widest = math.max(widest, w)
    end
    return widest
end

-- Which count chips show in at most most_rows rows of per_row chips side by side (at least one),
-- and how: { columns, rows, first, last }. They are all shown when they fit; else as many as fit,
-- in order, the one of current (its number) among them. The rows are as even as can be, the top
-- ones full: five chips that need two rows go three and two.
function Chips.fitPerRow(count, per_row, most_rows, current)
    local columns = math.max(1, math.min(count, per_row))
    local rows = math.max(1, math.min(most_rows, math.ceil(count / columns)))
    local shown = math.min(count, rows * columns)
    local first = math.max(1, math.min(current or 1, count) - shown + 1)
    return { columns = math.ceil(shown / rows), rows = rows, first = first,
        last = first + shown - 1 }
end

-- The same for chips that need widths (the least width of each one) in rows room wide, as many
-- side by side as fit all as wide as the widest of them needs.
function Chips.fit(widths, room, most_rows, current)
    return Chips.fitPerRow(#widths, math.floor(room / Chips.widest(widths)), most_rows, current)
end

-- The chips that show by fit, each as { index, rect }, in block: rows of the same height from its
-- top, each row from its left. edge(j) gives the x of the left edge of the column j + 1 of chips
-- (j from 0; edge(fit.columns) is the right edge of the last one); by default the columns share
-- the width of the block, and some may be a pixel wider.
function Chips.place(fit, block, edge)
    edge = edge or function(j) return block.x + math.floor(j * block.w / fit.columns) end
    local list = {}
    local h = math.floor(block.h / fit.rows)
    for index = fit.first, fit.last do
        local k = index - fit.first
        local column, row = k % fit.columns, math.floor(k / fit.columns)
        local x = edge(column)
        list[#list + 1] = { index = index,
            rect = { x = x, y = block.y + row * h, w = edge(column + 1) - x, h = h } }
    end
    return list
end

return Chips
