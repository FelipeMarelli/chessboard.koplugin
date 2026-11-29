-- The geometry of the floating window (model/floating.lua), in whole pixels. layout_spec.lua
-- checks the same through the layout, on screens of every size.
local Floating = require("model/floating")
local Helper = require("helper")
local eq, test = Helper.eq, Helper.test

-- Pixels of a small screen, 300 by 400, round numbers to follow the sums.
local PX = { row = 40, button = 40, border = 2, margin = 10, min_square = 20, gutter = 10,
    notation = 20, spacing = 5 }
local W, H = 300, 400

test("the biggest square leaves room for the margins, the border, the strips and the rows",
    function()
        -- 300 - 2 * (10 + 2 + 10) = 256 wide; 400 - 44 - 20 - 40 = 296 high.
        eq(Floating.maxSquare(W, H, PX), 32)
        eq(Floating.maxSquare(100, 100, PX), PX.min_square)
    end)

test("a square is kept between the minimum and the biggest, and opens near 60 % of the short side",
    function()
        eq(Floating.fittedSquare(25, W, H, PX), 25)
        eq(Floating.fittedSquare(5, W, H, PX), 20)
        eq(Floating.fittedSquare(90, W, H, PX), 32)
        eq(Floating.defaultSquare(W, H, PX), 22) -- 0.6 * 300 / 8 = 22.5
    end)

test("the window is the framed board, its strip and its row, inside the border", function()
    eq(Floating.framedSide(25, PX), 220)
    eq({ Floating.size(25, PX, 20) }, { 224, 284 })
    eq(Floating.stripHeight(false, PX), 20)
    eq(Floating.stripHeight(true, PX), 5)
end)

test("buttons fit in one row while they are no wider than the framed board", function()
    eq(Floating.fitsOneRow(5, 25, PX), true) -- 200 of 220
    eq(Floating.fitsOneRow(6, 25, PX), false) -- 240 of 220
end)

test("the window starts centred at the bottom, and stays on the screen off its edges", function()
    eq({ Floating.defaultPlace(224, 284, W, H, PX) }, { 38, 106 })
    eq(Floating.fitted(-50, 500, 224, 284, W, H, 10), { x = 10, y = 106, w = 224, h = 284 })
    eq(Floating.fitted(30.4, 40.6, 224, 284, W, H, 10), { x = 30, y = 41, w = 224, h = 284 })
    -- No room for the margins across: as far as the edges allow.
    eq(Floating.fitted(50, 50, 290, 284, W, H, 10), { x = 10, y = 50, w = 290, h = 284 })
    eq(Floating.fitted(-5, 50, 290, 284, W, H, 10).x, 0)
end)

test("the board, the strip and the row go one under the other inside the border", function()
    local window = { x = 38, y = 106, w = 224, h = 284 }
    local rects, frame = Floating.rects(window, 25, PX, 20, "notation")
    eq(rects.window, window)
    eq(rects.inner, { x = 40, y = 108, w = 220, h = 280 })
    eq(frame, { x = 40, y = 108, w = 220, h = 220 })
    eq(rects.board, { x = 50, y = 118, w = 200, h = 200 })
    eq(rects.notation, { x = 40, y = 328, w = 220, h = 20 })
    eq(rects.buttons, { x = 40, y = 348, w = 220, h = 40 })
    eq(rects.chips, nil)
    local chips = Floating.rects(window, 25, PX, 20, "chips")
    eq({ chips.chips, chips.notation }, { rects.notation, nil })
    eq(Floating.rects(window, 25, PX, 5).notation, nil)
end)

test("buttons go from the left in order and from the right, narrower when they do not fit",
    function()
        local rect = { x = 0, y = 10, w = 200, h = 30 }
        local function places(left, right)
            local list = {}
            for i, button in ipairs(Floating.placeButtons(rect, left, right, 40)) do
                list[i] = button.id .. "@" .. button.rect.x .. "+" .. button.rect.w
            end
            return list
        end
        eq(places({ "a", "b" }, { "y", "z" }), { "a@0+40", "b@40+40", "z@120+40", "y@160+40" })
        eq(places({ "a", "b", "c" }, { "y", "z" }),
            { "a@0+40", "b@40+40", "c@80+40", "z@120+40", "y@160+40" })
        eq(places({ "a", "b", "c", "d" }, { "y", "z" }),
            { "a@0+33", "b@33+33", "c@66+33", "d@99+33", "z@134+33", "y@167+33" })
        eq(Floating.placeButtons(rect, { "a" }, {}, 40)[1].rect, { x = 0, y = 10, w = 40, h = 30 })
    end)
