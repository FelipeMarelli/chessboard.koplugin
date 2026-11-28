-- The chips of a fork: one per continuation of the position shown, to tap to enter it. Which of
-- them show and where each one goes, in rows of chips of the same width.
--
-- Rectangles are plain tables { x, y, w, h } in whole pixels.
local Chips = {}

-- How many chips go side by side in a row room wide, all as wide as the widest of them needs: as
-- many as there are, if they fit, and never fewer than one.
local function per_row(widths, room)
    local widest = 1
    for _, w in ipairs(widths) do
        widest = math.max(widest, w)
    end
    return math.max(1, math.min(#widths, math.floor(room / widest)))
end

-- Which chips show in at most most_rows rows room wide, given the least width each one needs, and
-- how: { columns, rows, first, last }. They are all shown when they fit; else as many as fit, in
-- order, the one of current (its number in widths) among them. The rows are as even as can be,
-- the top ones full: five chips that need two rows go three and two.
function Chips.fit(widths, room, most_rows, current)
    local count = #widths
    local columns = per_row(widths, room)
    local rows = math.max(1, math.min(most_rows, math.ceil(count / columns)))
    local shown = math.min(count, rows * columns)
    local first = math.max(1, math.min(current or 1, count) - shown + 1)
    return { columns = math.ceil(shown / rows), rows = rows, first = first,
        last = first + shown - 1 }
end

-- The chips that show by fit, each as { index, rect }, in block: rows of the same height from its
-- top, each row from its left, every chip as wide as one column of the block. The columns share
-- the width of the block: some may be a pixel wider.
function Chips.place(fit, block)
    local list = {}
    local h = math.floor(block.h / fit.rows)
    for index = fit.first, fit.last do
        local k = index - fit.first
        local column, row = k % fit.columns, math.floor(k / fit.columns)
        local x = block.x + math.floor(column * block.w / fit.columns)
        local right = block.x + math.floor((column + 1) * block.w / fit.columns)
        list[#list + 1] = { index = index,
            rect = { x = x, y = block.y + row * h, w = right - x, h = h } }
    end
    return list
end

return Chips
