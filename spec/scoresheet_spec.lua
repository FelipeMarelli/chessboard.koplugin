-- The moves of a game as the window shows them (model/scoresheet.lua): the chips of a fork, the
-- moves of the strip and the lines of the room of the moves. model/session.lua asks it; the
-- session's specs cover the same through it.
local Games = require("games")
local Helper = require("helper")
local Parts = require("parts")
local Scoresheet = require("model/scoresheet")
local eq, test = Helper.eq, Helper.test
local show, width_of = Parts.show, Parts.widthOf

-- A scoresheet of 1. e4 e5 2. Nf3, with 2. Bc4 played after it from 1... e5, on the fork after
-- 1... e5.
local function on_fork()
    local game = Games.of(nil, "e2e4", "e7e5", "g1f3")
    Games.play(Games.back(game, 1), "f1c4")
    game:back()
    return Scoresheet.new(game), game
end

-- The texts of the moves of some chips.
local function chip_texts(chips)
    local list = {}
    for i, move in ipairs(chips.moves) do
        list[i] = move.san.text
    end
    return list
end

test("a game given on a fork shows no chips, until going on or the fork button shows them",
    function()
        local sheet = on_fork()
        eq(sheet:chips(), nil)
        eq(sheet:hidesChips(), true)
        eq(sheet:canFork(), true)
        sheet:showChips()
        eq(chip_texts(sheet:chips()), { "f3", "c4" })
        eq(sheet:chips().current, 2)
        eq(sheet:chips().numbered, true)
        eq(sheet:hidesChips(), false)
    end)

test("going on shows the chips of a fork, going back hides them, a new game too", function()
    local sheet, game = on_fork()
    sheet:moved(true)
    assert(sheet:chips(), "no chips going on")
    sheet:moved(false)
    eq(sheet:chips(), nil)
    sheet:moved(true)
    game:forward()
    sheet:moved(true)
    eq(sheet:chips(), nil)
    eq(sheet:canFork(), true)
    game:toStart()
    sheet:started()
    eq(sheet:chips(), nil)
    eq(sheet:canFork(), false)
end)

test("the moves are numbered only from the usual start position", function()
    eq(on_fork():isNumbered(), true)
    local after_e4 = "rnbqkbnr/pppppppp/8/8/4P3/8/PPPP1PPP/RNBQKBNR b KQkq - 0 1"
    eq(Scoresheet.new(Games.of(after_e4)):isNumbered(), false)
end)

test("the strip has the current line around the position shown, kept until it changes",
    function()
        local sheet, game = on_fork()
        local notation = sheet:notation()
        eq(#notation.moves, 3)
        eq(notation.current, 2)
        eq(notation.numbered, true)
        eq(sheet:notation(), notation)
        game:forward()
        sheet:moved(true)
        eq(sheet:notation().current, 3)
    end)

test("the lines settled are those read after, until the position or the room changes", function()
    local sheet, game = on_fork()
    local room = { width = 200, rows = 3, indent = 2, tree = true }
    local settled = sheet:settleLines(width_of, room)
    eq(sheet:notationLines(width_of, room), settled)
    eq(#settled, 2)
    eq(show(settled[1].parts), "1.e4 e5 2.[N]f3")
    eq({ settled[2].indent, show(settled[2].parts) }, { 2, "2.[B]c4" })
    local floating = { width = 200, rows = 1 }
    eq(#sheet:notationLines(width_of, floating), 1)
    game:forward()
    sheet:moved(true)
    assert(sheet:notationLines(width_of, room) ~= settled, "the lines of another position")
end)
