-- Scripted run of the window with synthetic taps, for the emulator. Only runs when the variable
-- CHESSBOARD_SELFTEST is set.
--
--   CHESSBOARD_SELFTEST=1 [CHESSBOARD_SCENARIO=h03] [CHESSBOARD_PAGE=30] ./run-emu.sh book
--
-- Each scenario, in a file of its own in selftest/, taps, checks the state and saves screenshots
-- in emu-data/chessboard/. The result goes to emu-data/chessboard/selftest.txt, one PASS or FAIL
-- line per check.
local DataStorage = require("datastorage")
local Device = require("device")
local Event = require("ui/event")
local Geom = require("ui/geometry")
local Helpers = require("selftest/helpers")
local Layout = require("model/layout")
local Theme = require("ui/theme")
local UIManager = require("ui/uimanager")
local lfs = require("libs/libkoreader-lfs")
local logger = require("logger")

local center = Helpers.center
local same_rect = Helpers.sameRect

local Screen = Device.screen

local STEP_SECONDS = 0.6

local SelfTest = {}
SelfTest.__index = SelfTest

-- "h" or "v", for the names of the images.
local function orientation()
    return Screen:getWidth() > Screen:getHeight() and "h" or "v"
end

-- Saves the screen as it is now.
function SelfTest:save(name)
    self.shots = self.shots + 1
    Screen.bb:writePNG(string.format("%s/%s_%s_%02d_%s.png", self.dir, self.scenario,
        orientation(), self.shots, name))
end

function SelfTest:shot(name)
    -- Paint what is pending first: setDirty only paints on a later turn of the event loop.
    UIManager:forceRePaint()
    self:save(name)
end

local function point(p)
    return Geom:new{ x = math.floor(p.x), y = math.floor(p.y), w = 0, h = 0 }
end

local function direction(from, to)
    local dx, dy = to.x - from.x, to.y - from.y
    if math.abs(dx) > math.abs(dy) then
        return dx > 0 and "east" or "west"
    end
    return dy > 0 and "south" or "north"
end

local function distance(from, to)
    return math.abs(to.x - from.x) + math.abs(to.y - from.y)
end

function SelfTest:gesture(ges)
    ges.time = 0
    UIManager:sendEvent(Event:new("Gesture", ges))
end

-- The finger goes down at p. KOReader reports it before any other gesture of the finger.
function SelfTest:touch(p)
    self:gesture({ ges = "touch", pos = point(p) })
end

function SelfTest:tap(x, y)
    local p = { x = x, y = y }
    self:touch(p)
    self:gesture({ ges = "tap", pos = point(p) })
end

function SelfTest:tapRect(rect)
    local p = center(rect)
    self:tap(p.x, p.y)
end

-- The gesture that ends a slow drag: its position is where the finger was lifted.
local function slow_lift(kind)
    return function(_, to)
        return { ges = kind, pos = point(to) }
    end
end

-- The gesture that ends a quick drag: its position is where the finger went down. turns: the
-- directions of a multiswipe.
local function quick_lift(kind, turns)
    return function(from, to)
        return { ges = kind, pos = point(from), end_pos = point(to),
            direction = direction(from, to), distance = distance(from, to),
            multiswipe_directions = turns }
    end
end

-- The gestures that end a drag, by how the finger is lifted.
local LIFTS = {
    hold = slow_lift("hold_release"),
    pan_release = slow_lift("pan_release"),
    swipe = quick_lift("swipe"),
    multiswipe = quick_lift("multiswipe", "north east"),
}

-- The middle of a drag, the way KOReader reports it: the finger, already down at from (see
-- SelfTest:touch), moves through the points of via to to, without being lifted. held: it rested
-- before moving.
function SelfTest:press(from, to, held, via)
    if held then
        self:gesture({ ges = "hold", pos = point(from) })
    end
    local path = { unpack(via or {}) }
    path[#path + 1] = to
    for _, p in ipairs(path) do
        self:gesture({ ges = held and "hold_pan" or "pan", start_pos = point(from), pos = point(p),
            relative = { x = p.x - from.x, y = p.y - from.y }, direction = direction(from, p),
            distance = distance(from, p) })
    end
end

-- A finger resting in the middle of rect and lifted there, without moving.
function SelfTest:holdRect(rect)
    local p = center(rect)
    self:touch(p)
    self:gesture({ ges = "hold", pos = point(p) })
    self:lift(p, p, "hold")
end

-- The end of a drag from one point to another: the finger is lifted at to. lift: "pan_release"
-- (a slow drag), "swipe" or "multiswipe" (quick ones) or "hold" (the finger rested before moving).
function SelfTest:lift(from, to, lift)
    self:gesture(LIFTS[lift](from, to))
end

-- A whole drag from one point to another, through the points of via. lift: as for SelfTest:lift.
function SelfTest:drag(from, to, lift, via)
    self:touch(from)
    self:press(from, to, lift == "hold", via)
    self:lift(from, to, lift)
end

function SelfTest:check(name, ok, detail)
    local line = string.format("%s %s %s%s", ok and "PASS" or "FAIL", self.scenario, name,
        detail and (" (" .. tostring(detail) .. ")") or "")
    self.results[#self.results + 1] = line
    if not ok then
        self.failed = true
    end
    logger.info("chessboard selftest:", line)
end

-- Records the regions asked to be repainted, to check that only the window is.
function SelfTest:watchRepaints()
    self.repaints = {}
    local original = UIManager.setDirty
    self.restore_set_dirty = function() UIManager.setDirty = original end
    UIManager.setDirty = function(manager, widget, refresh, region, ...)
        if region then
            self.repaints[#self.repaints + 1] = { x = region.x, y = region.y, w = region.w,
                h = region.h, refresh = refresh }
        else
            self.repaints[#self.repaints + 1] = { full = true, refresh = refresh }
        end
        return original(manager, widget, refresh, region, ...)
    end
end

-- Counts the calls to the handler of a reader touch zone from now on; returns a function that
-- tells how many there were.
function SelfTest:countCalls(ui, zone_id)
    return self:countAllCalls(ui, { zone_id })
end

-- The same, for the calls to the handlers of several zones together.
function SelfTest:countAllCalls(ui, zone_ids)
    local calls = 0
    local wanted = {}
    for _, id in ipairs(zone_ids) do wanted[id] = true end
    for _, zone in ipairs(ui._ordered_touch_zones) do
        if wanted[zone.def.id] then
            local handler = zone.handler
            zone.handler = function(...)
                calls = calls + 1
                return handler(...)
            end
        end
    end
    return function() return calls end
end

-- A layout whose board has squares of the minimum size: one for a screen just big enough.
function SelfTest:minimumLayout()
    local min_px = Theme.px(Theme.SIZES.min_square)
    local side = math.ceil(8 * min_px / 0.6) + 1
    local layout = Layout.new{ screen_w = side, screen_h = side + 2 * Theme.px(Theme.SIZES.row),
        scale = Theme.scale(), sizes = Theme.SIZES }
    layout:setOpen(true)
    return layout
end

-- Shows another layout in the window and paints it at once.
function SelfTest:use(plugin, layout)
    local before = plugin.layout:rects()
    plugin.layout, plugin.window.layout = layout, layout
    plugin.window:refresh(layout:dirtyRect(before))
    UIManager:forceRePaint()
end

-- How many of the repaints asked for since they were last forgotten were of rect, and with that
-- kind of refresh when one is given.
function SelfTest:repaintsOf(rect, refresh)
    local count = 0
    for _, r in ipairs(self.repaints) do
        local kind = refresh == nil or r.refresh == refresh
        count = count + ((not r.full and kind and same_rect(r, rect)) and 1 or 0)
    end
    return count
end

-- Checks that what was done since the repaints were last forgotten repainted rect once, with
-- that kind of refresh, and nothing else.
function SelfTest:repaintedOnce(name, rect, refresh)
    local r = self.repaints[1]
    self:check(name, #self.repaints == 1 and same_rect(r, rect) and r.refresh == refresh,
        r and string.format("%d repaints, the first %s", #self.repaints, r.refresh) or "none")
end

-- The scenarios by name, each in a file of its own in selftest/.
local SCENARIOS = {
    h03 = require("selftest/h03"),
    h04 = require("selftest/h04"),
    h05 = require("selftest/h05"),
    h07 = require("selftest/h07"),
    h08 = require("selftest/h08"),
    reset = require("selftest/reset"),
    edit = require("selftest/edit"),
    line = require("selftest/line"),
    h16 = require("selftest/h16"),
    h17 = require("selftest/h17"),
    h18 = require("selftest/h18"),
    h19 = require("selftest/h19"),
    e01 = require("selftest/e01"),
    e01b = require("selftest/e01b"),
    e03 = require("selftest/e03"),
    readme = require("selftest/readme"),
    kit = require("selftest/kit"),
    dark = require("selftest/dark"),
    idle = require("selftest/idle"),
    prefs = require("selftest/prefs"),
    pages = require("selftest/pages"),
    reflow = require("selftest/reflow"),
}

function SelfTest.start(plugin)
    local t = setmetatable({ shots = 0, results = {}, failed = false }, SelfTest)
    t.scenario = os.getenv("CHESSBOARD_SCENARIO") or "h03"
    t.dir = DataStorage:getDataDir() .. "/chessboard"
    if lfs.attributes(t.dir, "mode") ~= "directory" then
        lfs.mkdir(t.dir)
    end
    local steps = assert(SCENARIOS[t.scenario], "no scenario " .. t.scenario)(t, plugin)
    steps[#steps + 1] = function() t:finish(plugin) end
    local i = 0
    t.run = function()
        i = i + 1
        if not steps[i] then
            return
        end
        local ok, err = pcall(steps[i])
        if not ok then
            t:check("step " .. i, false, err)
        end
        if t.run then -- nil once stopped
            UIManager:scheduleIn(STEP_SECONDS, t.run)
        end
    end
    UIManager:scheduleIn(1, t.run)
    return t
end

function SelfTest:finish(plugin)
    if self.restore_set_dirty then
        self.restore_set_dirty()
    end
    local file = io.open(self.dir .. "/selftest.txt", "a")
    if file then
        file:write(table.concat(self.results, "\n"), "\n")
        file:close()
    end
    for _, line in ipairs(self.results) do
        print("chessboard selftest: " .. line)
    end
    self:stop()
    plugin.ui:onClose()
    UIManager:quit(self.failed and 1 or 0)
end

-- Steps scheduled for later must not run once the book is closed.
function SelfTest:stop()
    if self.run then
        UIManager:unschedule(self.run)
        self.run = nil
    end
    if self.restore_set_dirty then
        self.restore_set_dirty()
        self.restore_set_dirty = nil
    end
end

return SelfTest
