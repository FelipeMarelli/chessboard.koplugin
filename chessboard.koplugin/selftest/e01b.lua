-- E01b: the tree of moves. A game of one line floating, with no marks; with variations, the strip
-- with the marks of a move with alternatives and of the start of the variation shown, inside a
-- variation and inside one nested in it. Split, the tree indented, inside the nested variation, on
-- the main line and on a fork with its chips; a step repaints the window once and a tap on the
-- tree does nothing. With more variations, a tree that needs the window of lines, at each place of
-- the divider and with the drawer open, stepping on and back again with its lines in place; and
-- dark.
local Helpers = require("selftest/helpers")
local Strip = require("ui/notation")

local divider_places = Helpers.dividerPlaces
local divider_to = Helpers.dividerTo
local load_position = Helpers.loadPosition
local new_steps = Helpers.newSteps
local play_moves = Helpers.playMoves
local shots_at_places = Helpers.shotsAtPlaces
local shown_chips = Helpers.shownChips
local tap_buttons = Helpers.tapButtons
local tap_chip = Helpers.tapChip

-- The Chigorin Ruy Lopez up to 14...a5, and the variations of the example of E01b after 11...Qc7,
-- each as the steps back from where the moves before left the game and the moves played then.
local CHIGORIN = "e2e4 e7e5 g1f3 b8c6 f1b5 a7a6 b5a4 g8f6 e1g1 f8e7 f1e1 b7b5 a4b3 d7d6 c2c3 e8g8"
    .. " h2h3 c6a5 b3c2 c7c5 d2d4 d8c7 b1d2 c5d4 c3d4 a5c6 d2b3 a6a5"
local NOTES = { { 6, "d4d5 a5c4 a2a4" }, { 1, "b2b3 c4b6" }, { 4, "a2a4 c8d7" } }
-- More variations, for a tree that needs the window of lines: at 3...a6, and at the end of the
-- main line, from the start of the game.
local MORE = { { 0, "e2e4 e7e5 g1f3 b8c6 f1b5 g8f6 e1g1" }, { 2, "a7a6" } }
local AT_END = { { 0, "c1g5 c8b7" }, { 2, "c1e3 c8e6" }, { 1, "" } }
-- Two variations one after another, from the start: the King's Gambit, 1. e4 e5 2. f4 exf4 3. Nf3
-- d5 4. exd5, with 2...d5 3. fxe5 Qf6 4. exf6 Nxf6 and 3. g3 fxg3 4. hxg3 h5 5. Rxh5 Rxh5; the
-- position shown after 3. g3.
local TWO_FORKS = { { 0, "e2e4 e7e5 f2f4 e5f4 g1f3 d7d5 e4d5" }, { 4, "d7d5 f4e5 d8f6 e5f6 g8f6" },
    { 5, "e5f4 g2g3 f4g3 h2g3 h7h5 h1h5 h8h5" }, { 5, "" } }

-- Steps back count moves with the backward button.
local function step_back(t, plugin, count)
    for _ = 1, count do
        tap_buttons(t, plugin, "backward")
    end
end

-- Taps a button, and closes the drawer of the split screen if it had to open for it.
local function tap_closing_drawer(t, plugin, id)
    tap_buttons(t, plugin, id)
    if plugin.layout:isDrawerOpen() then
        tap_buttons(t, plugin, "close_drawer")
    end
end

-- Plays variations as NOTES has them.
local function play_variations(t, plugin, variations)
    for _, each in ipairs(variations) do
        step_back(t, plugin, each[1])
        play_moves(t, plugin, each[2])
    end
end

-- How the parts of a line of moves are written for the checks: a figurine as its letter, the
-- mark of a move with alternatives as a ring, the start of a variation as a parenthesis.
local WRITTEN = {
    text = function(part) return part.text end,
    figurine = function(part) return part.piece end,
    gap = function() return " " end,
    mark = function() return "°" end,
    open = function() return "(" end,
}

-- The lines the room of the moves shows, each as "indent:text" and a "|" for each bar, in one
-- string; and whether the current move is among them.
local function shown_lines(plugin)
    local room = plugin.layout:movesRoom()
    local list, current = {}, false
    for i, line in ipairs(room and Strip.lines(room, plugin.session) or {}) do
        local text = {}
        for _, part in ipairs(line.parts) do
            text[#text + 1] = WRITTEN[part.kind](part)
            current = current or part.current
        end
        list[i] = line.indent .. ":" .. table.concat(text) .. string.rep("|", #line.bars)
    end
    return table.concat(list, " / "), current
end

-- Whether each line of the room of the moves has a bar for each step it is indented, and only
-- then: one, all of them, in the tree of two variations one after another.
local function one_bar_each(plugin)
    local lines = shown_lines(plugin)
    for line in (lines .. " / "):gmatch("(.-) / ") do
        local indent, bars = line:match("^(%d+):.-(|*)$")
        if (tonumber(indent) > 0) ~= (#bars == 1) then
            return false, lines
        end
    end
    return true, lines
end

-- Whether the room of the moves shows the line of the current move, indented lines among them.
local function tree_shown(plugin)
    local lines, current = shown_lines(plugin)
    return current and lines:find(" / [1-9]%d*:") ~= nil, lines
end

-- Whether the room of the moves shows the line of the current move.
local function current_shown(plugin)
    local lines, current = shown_lines(plugin)
    return current, lines
end

local function e01b(t, plugin)
    local layout, session = plugin.layout, plugin.session
    local steps, step = new_steps(plugin)
    local function strip_has(mark)
        return (shown_lines(plugin)):find(mark, 1, true) ~= nil
    end
    step(function()
        t:watchRepaints()
        plugin:toggle()
        load_position(plugin)
        play_moves(t, plugin, CHIGORIN)
        step_back(t, plugin, 3)
    end)
    step(function()
        t:shot("one_line")
        t:check("a game of one line has no marks in the strip", not strip_has("°")
            and not strip_has("("), shown_lines(plugin))
        tap_buttons(t, plugin, "forward", "forward", "forward")
        play_variations(t, plugin, NOTES)
    end)
    step(function()
        t:shot("marks")
        t:check("in a variation, the strip marks its start, and no ring after its first move",
            strip_has("(12.a4 ") and not strip_has("°"), shown_lines(plugin))
        tap_buttons(t, plugin, "backward", "backward", "fork")
        tap_chip(t, plugin, 2)
        tap_buttons(t, plugin, "forward")
        tap_chip(t, plugin, 2)
        tap_buttons(t, plugin, "forward")
    end)
    step(function()
        t:shot("marks_nested")
        t:check("in a variation inside another, the start of the closest one, a ring after the"
            .. " first move of the outer one",
            strip_has("12.d5°") and strip_has("(13.b3 "), shown_lines(plugin))
        tap_buttons(t, plugin, "more", "split")
    end)
    step(function()
        t:shot("split_nested")
        t:check("split, the tree indented, with the current move", tree_shown(plugin))
        tap_buttons(t, plugin, "backward")
        t:repaintedOnce("a step repaints the window once", layout:rects().window, "ui")
        t.repaints = {}
        t:tapRect(layout:rects().notation)
        t:check("a tap on the tree does nothing", #t.repaints == 0, #t.repaints)
        tap_buttons(t, plugin, "fork", "fork")
    end)
    step(function()
        t:shot("split_fork")
        t:check("on a fork with its chips, its chips", #layout:chips() == 3, shown_chips(layout))
        t:check("and the line of the fork over them", current_shown(plugin))
        tap_chip(t, plugin, 1)
        tap_buttons(t, plugin, "forward")
    end)
    step(function()
        t:shot("split_main")
        t:check("on the main line, the tree with the current move", tree_shown(plugin))
        t:holdRect(layout:buttonRect("backward"))
        play_variations(t, plugin, MORE)
        t:holdRect(layout:buttonRect("forward"))
        play_variations(t, plugin, AT_END)
    end)
    shots_at_places(t, plugin, step, "tree")
    step(function()
        divider_to(t, layout, divider_places(layout)[1][2])
        t.lines = shown_lines(plugin)
        tap_buttons(t, plugin, "forward")
    end)
    step(function()
        t:check("stepping on inside the lines shown keeps their texts where they were",
            shown_lines(plugin) == t.lines, shown_lines(plugin))
        tap_buttons(t, plugin, "backward")
    end)
    step(function()
        t:check("and stepping back again too", shown_lines(plugin) == t.lines, shown_lines(plugin))
        t:check("a tree that needs the window of lines shows the current move", tree_shown(plugin))
        tap_closing_drawer(t, plugin, "dark")
    end)
    step(function()
        t:shot("tree_dark")
        tap_closing_drawer(t, plugin, "dark")
        load_position(plugin)
        play_variations(t, plugin, TWO_FORKS)
    end)
    step(function()
        t:shot("two_forks")
        local lines = shown_lines(plugin)
        t:check("two variations one after another: the main line on the left, between them and"
            .. " after them", lines:find("/ 0:3.Nf3 / ", 1, true)
            and lines:find("/ 0:3…d5 4.exd5$") ~= nil, lines)
        t:check("and each variation with its bar", one_bar_each(plugin))
        tap_buttons(t, plugin, "float")
    end)
    step(function()
        t:shot("floating_end")
        plugin:toggle()
    end)
    return steps
end

return e01b
