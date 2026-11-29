-- The rows of buttons of the window, by name: which buttons each has, floating and split, and
-- which buttons show another row instead of acting. model/layout.lua places them.
local Split = require("model/split")

local Rows = {}

-- The row shown first, and the buttons the layout itself answers to: "peek" hides the window while
-- the finger is on it, "move" is the one to drag the window by, and "back" shows the main row.
Rows.MAIN = "main"
Rows.MOVE = "move"
Rows.PEEK = "peek"
Rows.BACK = "back"
-- The three dots that open the drawer of the split screen, and the back button they turn into,
-- which closes it.
Rows.OPEN_DRAWER, Rows.CLOSE_DRAWER = "open_drawer", "close_drawer"

-- The rows of buttons under the board, by name. Each has its buttons from the left edge and from
-- the right edge, in order. The main row shows first; a button of OPENS shows another row instead
-- of acting, and the back button of any row shows the main one again. "fork" goes back to the last
-- fork of the line of moves, and "backward" and "forward" step along it; "more" opens a row with
-- the buttons used less often, among them "cut", which deletes the variation shown, "qr", which
-- shows the game as a QR code that opens it on lichess, and "close". A row with upper buttons puts
-- them after the others when they all fit there at their usual width, and the window has no strip
-- of moves while it shows; else, from the left, in the place of the strip.
local FLOATING = {
    main = { left = { Rows.PEEK, Rows.MOVE, "flip", "edit", "more" },
        right = { "forward", "backward", "fork" } },
    more = { left = { Rows.BACK, "size", "reset", "cut", "split", "qr", "dark" },
        right = { "close" } },
    size = { left = { Rows.BACK, "smaller", "bigger" }, right = {} },
    edit = { left = { Rows.BACK, "clear", "erase" }, right = {},
        upper = { "color", "king", "queen", "rook", "bishop", "knight", "pawn" } },
}
local OPENS = { size = "size", edit = "edit", more = "more" }

-- The buttons of each row while split, beside the board, by priority (Split.priorityGrid), with
-- navigation, those of them that step along the line, from the left: they go at the right end of
-- the bottom row of the grid. "swap" puts the book and the board the other way round, and "float"
-- takes the window back over the page. The eye has no page under the board to show, and the
-- window is moved and sized by the divider. In the main row those that fit at a comfortable size
-- show, the rest go in a drawer behind the three dots; the editor's shows all its buttons (all).
-- order: how they go in the grid (see Split.arrange), by priority from the bottom, or, for the
-- editor's palette, read from the top left.
local SPLIT = {
    main = { ids = { "forward", "backward", "fork", "flip", "edit", "reset", "cut", "close",
        "float", "swap", "dark", "qr" }, navigation = { "fork", "backward", "forward" },
        order = Split.BY_PRIORITY },
    edit = { ids = { "color", "king", "queen", "rook", "bishop", "knight", "pawn", Rows.BACK,
        "clear", "erase" }, navigation = {}, all = true, order = Split.READING },
}

-- Buttons that resize the board, with how many steps each takes. Each is disabled at the limit it
-- goes towards.
local RESIZES = { smaller = -1, bigger = 1 }

local function contains_id(ids, id)
    for _, each in ipairs(ids or {}) do
        if each == id then
            return true
        end
    end
    return false
end

-- A row under the board, by name: { left, right, upper }; nil when there is none.
function Rows.floating(name)
    return FLOATING[name]
end

-- A row beside the board while split, by name: { ids, navigation, all, order }; nil when the row
-- does not show split.
function Rows.split(name)
    return SPLIT[name]
end

-- How many buttons a row under the board has, the upper ones included.
function Rows.count(name)
    local row = FLOATING[name]
    return #row.left + #row.right + #(row.upper or {})
end

-- Whether a button is one of the upper ones of a row (see FLOATING), wherever it goes.
function Rows.isUpper(name, id)
    return contains_id(FLOATING[name].upper, id)
end

-- The name of the row a button shows when tapped, or nil when the button acts instead.
function Rows.openedBy(id)
    return OPENS[id] or (id == Rows.BACK and Rows.MAIN or nil)
end

-- How many steps of resize a button takes, or nil for one that does not resize.
function Rows.resizeSteps(id)
    return RESIZES[id]
end

return Rows
