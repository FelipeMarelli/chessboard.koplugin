-- The self-test scenario dark (see selftest/runner.lua).
local Helpers = require("selftest/helpers")

local RUY_LOPEZ = Helpers.RUY_LOPEZ
local new_steps = Helpers.newSteps
local tap_buttons = Helpers.tapButtons
local tap_squares = Helpers.tapSquares

-- Whether the piece buttons of the editor show White's pieces, whatever the color chosen.
local function palette_white(session)
    local pieces = session:view().tool_pieces
    return pieces.king == "K" and pieces.pawn == "P"
end

-- The window drawn dark: playing, a selected piece, the editor with each color chosen, floating
-- and split, its pieces always White's on the ground of the rows; and light again, the editor with
-- the other color chosen. The color the editor starts with is the side to move, which the editor
-- floating left to Black.
local function dark(t, plugin)
    local session = plugin.session
    local steps, step = new_steps(plugin)
    local function editor_shot(name, color)
        t:shot(name)
        t:check(name .. ", " .. color .. " chosen, the palette shows White's pieces",
            session:view().edit.color == color and palette_white(session),
            session:view().edit.color)
    end
    step(function() plugin:toggle() end)
    step(function()
        tap_squares(t, plugin, unpack(RUY_LOPEZ, 1, 12))
        tap_buttons(t, plugin, "more", "dark", "back")
    end)
    step(function()
        t:check("the dark button draws the window dark", session:isDark())
        tap_squares(t, plugin, "f3")
    end)
    step(function()
        t:shot("dark")
        tap_squares(t, plugin, "f3")
        tap_buttons(t, plugin, "edit")
    end)
    step(function()
        editor_shot("editor", "w")
        tap_buttons(t, plugin, "color", "queen")
    end)
    step(function()
        editor_shot("editor_black", "b")
        tap_buttons(t, plugin, "back", "more", "split")
    end)
    step(function()
        t:shot("split")
        t:check("split, the window is still dark", session:isDark())
        tap_buttons(t, plugin, "edit")
    end)
    step(function()
        editor_shot("split_editor", "b")
        tap_buttons(t, plugin, "color", "queen")
    end)
    step(function()
        editor_shot("split_editor_white", "w")
        tap_buttons(t, plugin, "back", "dark")
    end)
    step(function()
        t:check("the dark button draws it light again", not session:isDark())
        t:shot("light")
        tap_buttons(t, plugin, "edit", "color", "queen")
    end)
    step(function()
        editor_shot("split_editor_light", "b")
        tap_buttons(t, plugin, "back", "float")
        plugin:toggle()
    end)
    return steps
end

return dark
