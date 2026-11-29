-- The self-test scenario kit (see selftest/runner.lua).
local Device = require("device")
local Helpers = require("selftest/helpers")
local Kit = require("ui/kit")
local Theme = require("ui/theme")
local UIManager = require("ui/uimanager")

local Screen = Device.screen
local new_steps = Helpers.newSteps

-- The kit: the main row of buttons inside the window frame, at the narrowest width a button of the
-- main row gets, at the width it has with room and as big buttons, with move held down and forward
-- disabled. It paints straight on the screen, for a screenshot to judge the style by; it checks
-- nothing.
local KIT_ROW = { "peek", "move", "flip", "edit", "more", "fork", "backward", "forward" }
local KIT_LOOKS = { move = { down = true }, forward = { dim = true } }
local KIT_SIZES = { { w = 27, h = 39 }, { w = 39, h = 39 }, { w = 54, h = 54 } }
-- The main row with buttons of a size in design pixels, its top left corner at x, y, framed as in
-- the window.
local function paint_kit_row(Kit, Theme, x, y, size)
    local w, h, border = Theme.px(size.w), Theme.px(size.h), Theme.px(Theme.SIZES.border)
    Kit.fill(Screen.bb, { x = x - border, y = y - border, w = #KIT_ROW * w + 2 * border,
        h = h + 2 * border }, Theme.GRAY.frame)
    local side = Kit.iconSide({ x = 0, y = 0, w = w, h = h })
    for i, id in ipairs(KIT_ROW) do
        local look = KIT_LOOKS[id] or {}
        local shown = { down = look.down, dim = look.dim and Theme.BUTTON.disabled or nil }
        Kit.button(Screen.bb, { x = x + (i - 1) * w, y = y, w = w, h = h }, shown,
            function(bb, face, ink) Kit.mask(bb, Theme.iconMask(id, side), face, ink) end)
    end
    return y + h + 2 * border
end

local function kit(t, plugin)
    local steps, step = new_steps(plugin)
    step(function() UIManager:forceRePaint() end)
    step(function()
        local gap = Theme.px(Theme.SIZES.margin)
        Kit.fill(Screen.bb, { x = 0, y = 0, w = Screen:getWidth(), h = Screen:getHeight() },
            Theme.GRAY.light_square)
        local y = gap
        for _, size in ipairs(KIT_SIZES) do
            y = paint_kit_row(Kit, Theme, gap, y, size) + gap
        end
        t:save("gallery")
    end)
    return steps
end

return kit
