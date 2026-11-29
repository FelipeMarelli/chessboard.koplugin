-- The self-test scenario h04 (see selftest/runner.lua).
local Device = require("device")
local Helpers = require("selftest/helpers")
local I18n = require("i18n")
local Rect = require("model/rect")
local UIManager = require("ui/uimanager")

local Screen = Device.screen
local READER_DRAG_ZONES = Helpers.READER_DRAG_ZONES
local between_buttons = Helpers.betweenButtons
local center = Helpers.center
local differences = Helpers.differences
local grab = Helpers.grab
local new_steps = Helpers.newSteps
local offset = Helpers.offset
local place_text = Helpers.placeText
local reading_position = Helpers.readingPosition
local same_rect = Helpers.sameRect
local top_widget = Helpers.topWidget

-- How many pixels of a rect, leaving out those inside hole, differ between a copy of the screen
-- and the screen now.
local function changed_outside(copy, rect, hole)
    local count = 0
    for y = rect.y, rect.y + rect.h - 1 do
        for x = rect.x, rect.x + rect.w - 1 do
            if not Rect.hasPoint(hole, x, y) and copy:getPixel(x, y):getColor8().a
                    ~= Screen.bb:getPixel(x, y):getColor8().a then
                count = count + 1
            end
        end
    end
    return count
end

local function window_at(layout, place)
    local w = layout:rects().window
    return w.x == place.x and w.y == place.y
end

-- H04: drag the window around, in the ways KOReader reports a drag.
local function h04(t, plugin)
    local layout = plugin.layout
    local steps, step = new_steps(plugin)
    local function move_button()
        return center(layout:buttonRect("move"))
    end
    -- Before a gesture: remember where the window and its move button are and how the button
    -- looks, and forget the repaints so far.
    local function mark()
        t.from = layout:rects().window
        t.button = layout:buttonRect("move")
        t.unpressed = grab(t.button)
        t.repaints = {}
    end
    local function repainted(i, rect, refresh)
        local r = t.repaints[i]
        return r ~= nil and same_rect(r, rect) and r.refresh == refresh
    end
    -- The i-th repaint was the quick one of the window, to mark it and its move button.
    local function lift_repainted(i)
        return repainted(i, t.from, "fast")
    end
    local function button_changed()
        return differences(grab(t.button), t.unpressed)
    end
    local function drag_by(dx, dy, lift, via)
        mark()
        local p = move_button()
        t:drag(p, offset(p, dx, dy), lift, via)
    end
    local function reader_untouched(name)
        t:check(name .. " does not reach the reader", t.reader_calls() == 0, t.reader_calls())
    end
    -- Checks that the drag since mark() moved the window by dx, dy: the move button marked when
    -- it started, and the window repainted once when it ended.
    local function moved(name, dx, dy)
        UIManager:forceRePaint()
        t:check(name .. " moves the window", window_at(layout, offset(t.from, dx, dy)),
            place_text(t.from) .. " -> " .. place_text(layout:rects().window))
        t:check(name .. " marks the move button, then repaints the old and new place with a flash",
            #t.repaints == 2 and lift_repainted(1)
            and repainted(2, layout:dirtyRect({ window = t.from }), "flashui"), #t.repaints)
        reader_untouched(name)
        t:check(name .. " does not move the reading", reading_position(plugin.ui) == t.position,
            reading_position(plugin.ui))
    end
    -- Checks that the finger, down on the move button since mark() and lifted where it went
    -- down, marked the button and cleared it again without moving the window.
    local function pressed_in_place(name)
        t:check(name .. " does not move the window", window_at(layout, t.from),
            place_text(layout:rects().window))
        t:check(name .. " marks the window and clears it, without a flash",
            #t.repaints >= 2 and lift_repainted(1) and repainted(2, t.from, "ui"), #t.repaints)
        local hint = top_widget()
        t:check(name .. " tells how to move the window",
            hint.text == I18n.t("Drag the cross of arrows to move the window."), hint.text)
        t:shot("hint")
        UIManager:close(hint)
        t:check(name .. " leaves the move button as before", button_changed() == 0,
            button_changed() .. " pixels differ")
        reader_untouched(name)
    end
    -- Checks that what was done since mark() left the window alone.
    local function stayed(name)
        t:check(name .. " does not move the window", window_at(layout, t.from),
            place_text(layout:rects().window))
        t:check(name .. " repaints nothing", #t.repaints == 0, #t.repaints)
        reader_untouched(name)
    end
    step(function()
        UIManager:forceRePaint()
        t.page = Screen.bb:copy()
        t.position = reading_position(plugin.ui)
        t.reader_calls = t:countAllCalls(plugin.ui, READER_DRAG_ZONES)
        t:watchRepaints()
        plugin:toggle()
    end)
    step(function()
        t:shot("open")
        -- The finger goes down on the move button, before KOReader knows whether it is a drag.
        mark()
        t.held_at = move_button()
        t:touch(t.held_at)
        -- No forceRePaint from here on: the mark must be on the screen without a whole repaint.
        t:check("touching the move button marks it and the window at once, without a flash",
            #t.repaints == 1 and lift_repainted(1), #t.repaints)
        t:check("the mark is drawn on the move button", button_changed() > 0,
            button_changed() .. " pixels differ")
        -- Then it rests and moves a little, without being lifted.
        t:press(t.held_at, offset(t.held_at, 0, -20), true)
    end)
    step(function()
        t:shot("pressed")
        t:check("the mark is not repainted while the finger rests and moves",
            #t.repaints == 1, #t.repaints)
        t:check("the window does not move before the finger is lifted", window_at(layout, t.from))
        t:lift(t.held_at, t.held_at, "hold")
    end)
    step(function()
        pressed_in_place("holding the move button and lifting it there")
        -- Slow drag up, with the finger leaving the window on the way.
        drag_by(-40, -120, "pan_release", { { x = 2, y = 400 }, { x = 5, y = 5 } })
    end)
    step(function()
        moved("a slow drag", -40, -120)
        t:shot("moved")
        local diff = changed_outside(t.page, t.from, layout:rects().window)
        t:check("the page where the window was is clean", diff == 0, diff .. " pixels differ")
        drag_by(30, 60, "swipe")
    end)
    step(function()
        moved("a quick drag", 30, 60)
        drag_by(-20, 40, "multiswipe", { { x = 300, y = 10 } })
    end)
    step(function()
        moved("a quick drag that turns", -20, 40)
        drag_by(25, -60, "hold")
    end)
    step(function()
        moved("a drag after resting the finger", 25, -60)
        mark()
        local starts = {
            { center(layout:squareRect(29, false)), "pan_release" },
            { center(layout:buttonRect("flip")), "swipe" },
            { between_buttons(layout), "hold" },
        }
        for _, start in ipairs(starts) do
            t:drag(start[1], offset(start[1], -150, -150), start[2])
        end
    end)
    step(function()
        stayed("drags from the board, another button or between them")
        t:check("the window is still open", layout:isOpen())
        -- To the corner of the screen: the window would go past the right and bottom edges.
        local p = move_button()
        drag_by(Screen:getWidth() - 1 - p.x, Screen:getHeight() - 1 - p.y, "pan_release")
    end)
    step(function()
        UIManager:forceRePaint()
        t:shot("edge")
        local w = layout:rects().window
        local margin = layout.px.margin
        t:check("dropped off the screen, the window rests against the edge",
            w.x + w.w == Screen:getWidth() - margin and w.y + w.h == Screen:getHeight() - margin,
            place_text(w))
        mark()
        t:tapRect(layout:buttonRect("move"))
    end)
    step(function()
        pressed_in_place("a short tap on the move button")
        -- A quick drag off the window is the reader's: it turns the page.
        local y = layout:rects().window.y / 2
        t:drag({ x = Screen:getWidth() * 0.8, y = y }, { x = Screen:getWidth() * 0.2, y = y },
            "swipe")
    end)
    step(function()
        local now = reading_position(plugin.ui)
        t:check("a drag off the window still turns the page", now ~= t.position,
            t.position .. " -> " .. now)
        t.page:free()
        plugin.window:setOpen(false)
    end)
    return steps
end

return h04
