-- Split layouts for the specs of the split screen's buttons and chips: the test screens, the
-- places of the divider, and a sweep over every place on several screens.
local Layout = require("model/layout")
local SIZES = require("model/sizes")
local Split = require("model/split")

local Splits = {}

Splits.PORTRAIT, Splits.LANDSCAPE = { 632, 840 }, { 840, 632 }
-- Screens of the sweep: the test screens, a bigger and a smaller one, each way round.
Splits.SWEEP = { Splits.PORTRAIT, Splits.LANDSCAPE, { 1072, 1448 }, { 1448, 1072 }, { 480, 640 },
    { 640, 480 } }

-- A layout split on a screen, with the scale of the screen and the sizes of ui/theme.lua.
function Splits.new(size)
    local layout = Layout.new{ screen_w = size[1], screen_h = size[2],
        scale = Layout.scaleFor(size[1], size[2]), sizes = SIZES }
    layout:setOpen(true)
    layout:setSplit(true)
    return layout
end

-- Puts the divider where the board is at its biggest ("biggest") or its smallest ("smallest");
-- else it stays where it is first.
function Splits.placeDivider(layout, where)
    local least, most = Split.textLimits(layout.screen_w, layout.screen_h, layout.px)
    local texts = { biggest = least, smallest = most }
    if texts[where] then
        layout:setTextLength(texts[where])
    end
    return layout
end

-- Calls check(layout, where) with the divider at every place on every screen of the sweep, with
-- the book first and second; where says which, for the messages. prepare(layout), if given, is
-- called on each new layout first.
function Splits.sweep(check, prepare)
    for _, size in ipairs(Splits.SWEEP) do
        for _, text_first in ipairs({ true, false }) do
            local layout = Splits.new(size)
            if prepare then
                prepare(layout)
            end
            if not text_first then
                layout:swapSplit()
            end
            local least, most = Split.textLimits(size[1], size[2], layout.px)
            for text = least, most do
                layout:setTextLength(text)
                check(layout, string.format("%dx%d, book %s, text %d: ", size[1], size[2],
                    text_first and "first" or "second", text))
            end
        end
    end
end

return Splits
