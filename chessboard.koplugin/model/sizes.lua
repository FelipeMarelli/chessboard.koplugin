-- The sizes of the window, in design pixels: those of a screen of 600 by 800, scaled to the real
-- one (Layout.scaleFor); on a 6-inch screen one is about 0.18 mm. model/layout.lua takes them;
-- ui/theme.lua gives them to the interface as Theme.SIZES, and the specs use them as they are.
local Sizes = {
    row = 39,       -- height of the button row under the board
    button = 39,    -- button width
    border = 2,     -- window frame
    margin = 11,    -- gap to the screen edge
    min_square = 29, -- leaves room in the buttons for the square of a held one (ui/kit.lua)
    size_step = 6,  -- how much the side of a square changes with each tap on smaller or bigger
    gutter = 14,    -- strips for the coordinates outside the board; 0 puts them on the squares
    notation = 26,  -- strip with the last moves, between the board and the buttons (H16)
    spacing = 8,    -- gap between the board and a row of buttons right under it, so that their
                    -- white cards do not run into the white border of the board; split, also
                    -- between the room beside the board and the edge of the screen
    divider = 24,   -- the strip dragged to move the edge of the split screen (H18)
    split_button = 80, -- the biggest a button gets, split; the room left is between the board
                       -- and the buttons
    split_cell = 60, -- the comfortable side of a button of the main row, split: the least before a
                     -- column of them is dropped and the rest go behind the three dots (H19), but
                     -- for those of the default split while the board is bigger; the least room
                     -- beside the board in landscape is made of it (Split.leastRoom)
    split_room = 150, -- the least room beside the board in portrait, split, that the board gives
                      -- way to: two columns of buttons of 75 (Split.leastRoom)
    split_least = 39, -- the least side of a button, split, when the room is too small for the
                      -- comfortable one (7 mm)
    chip = 39,      -- height of a row of the chips of a fork, split, as high as a button (E01)
    chip_pad = 8,   -- the least room on each side of the text of a chip, its card's gap included
    lift = 6,       -- frame of the window while it is held by its move button
}

return Sizes
