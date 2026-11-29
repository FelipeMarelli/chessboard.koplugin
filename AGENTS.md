# chessboard.koplugin

KOReader plugin: a chess board floating over the page of the book, for reading chess books on an e-reader (developed on a Kindle Paperwhite). Lua 5.1 / LuaJIT.

This file is the only versioned project document: it sets how the plugin is built and how to work on it. If there is a local `docs/` folder (not versioned), it holds the user stories, their status and working notes: read in `docs/stories.md` the initial context and **only** the story you were asked for, and check in its status table that the stories yours depends on are done. If they are not, don't start: say so.

## Guiding principle: pure logic apart from rendering

This is the most important rule. Everything else is subordinate to it.

- **Every decision is made in pure code.** Which moves are legal, which square is selected after a tap, where the window lands when released, which zone of the window got a tap, what each editor tool does: all of that lives in Lua modules without any KOReader `require` (folders `chess/` and `model/`).
- **The interface only translates and draws.** The modules in `ui/` turn a KOReader gesture into a call to the model and paint what the model says. They hold no conditions about rules, states or geometry.
- **Pure logic is tested; rendering is looked at.** Every public function in `chess/` and `model/` has automated tests in `spec/`, which run without the emulator. Screenshots serve only to check that the drawing looks right.
- **Test of the rule.** If checking a behavior requires opening the emulator, and that behavior is not purely visual, the logic is in the wrong place and must be moved to `model/`.
- **Sign of a violation.** An `if` in `ui/` that is not about how to draw something.

## How to work

- **One story per session.** Don't get ahead on other stories or add features nobody asked for.
- **Pure logic and its tests first, drawing after.**
- **Clean code, no repetition.** If a piece of code shows up twice, pull it out into a small function whose name says what it does. This also applies to the tests and to `selftest/`. Before each commit, reread what you wrote looking for repetition.
- **Respect the contracts** below. Functions can be added; if you need to change a signature that another module already uses, stop and ask.
- **Don't invent KOReader API.** Before using a function, look it up in `vendor/koreader-src/` and read how it is used.
- **Really run the tests** and paste the real output in your report. Don't say something passes if you didn't run it.
- **Look at the screenshots** the interface test leaves before calling a story done.
- Small commits on `main` (no branches per story), in English, in the imperative, with the story identifier at the start: `H07: select piece and show legal targets`. Before each commit the tests in `spec/` pass.
- A story does not touch files outside its scope except to fix a bug that blocks it; in that case the commit says so. A fixed bug comes with a test that reproduces it.

## Commands

With [Task](https://taskfile.dev) (`Taskfile.yml`; `task` lists them):

```sh
task test                  # logic tests; task test -- rules_spec.lua runs only that file
task test:perft            # full move counts (slow)
task emu BOOK=petroff      # emulator by hand, portrait; emu:h in landscape
task ui SCENARIO=h05       # interface test, portrait and landscape; ui:v and ui:h, just one
task ui:all                # every scenario in both orientations (slow)
task check                 # logic tests and every interface scenario
task shots                 # opens emu-data/chessboard/ with the report and the screenshots
```

`BOOK` is a path or part of the name of a book in `example-books/` (default `nunn`); `PAGE` is the page where the interface test starts (default 30). The `task` interface tests run without a window (`SDL_VIDEO_DRIVER=offscreen`); to see it, `SDL_VIDEO_DRIVER=wayland task ui SCENARIO=h05`. Without Task:

```sh
(cd vendor/koreader-emu/lib/koreader && ./luajit "$OLDPWD/spec/run.lua")
./run-emu.sh "$PWD/example-books/<book>"
CHESSBOARD_SELFTEST=1 CHESSBOARD_SCENARIO=h05 CHESSBOARD_PAGE=30 ./run-emu.sh "$PWD/example-books/<book>"
```

There is no `lua`, `luajit` or `busted` installed on the system: always use the emulator's `luajit`. The emulator window size is set with `EMULATE_READER_W`, `EMULATE_READER_H` and `EMULATE_READER_DPI` (default 632, 840 and 150). The board opens from the reader menu: Tools › "Chess board". Interface runs share `emu-data/`: run them one at a time.

The plugin is linked into the emulator with a symlink at `vendor/koreader-emu/lib/koreader/plugins/chessboard.koplugin`, so changes show up when the emulator restarts. `vendor/` holds KOReader v2026.07.1 for Linux x86_64 (`koreader-emu/`) and the KOReader sources (`koreader-src/`, `koreader-base-src/`), for reference only. None of it is versioned.

## Technical decisions

| No. | Decision | Reason |
|---|---|---|
| D1 | Pure Lua for KOReader's LuaJIT (Lua 5.1). No C modules or external dependencies. | It installs by copying a folder, on any device that runs KOReader. |
| D2 | Reference version: KOReader v2026.07.1, the one in the emulator. | It is what we test against. |
| D3 | The floating window is a view module (`ReaderView:registerViewModule`) with its own touch zone (`registerTouchZones`), not a widget shown with `UIManager:show`. `UIManager:show` is only for short modal dialogs. | A `UIManager` window blocks taps to the reader. Taps outside the window must reach the reader as always (pages, menus, links); gestures that start inside it never reach the reader. |
| D4 | All logic (chess, interaction, window geometry, editor, state) is pure Lua with tests. | It is tested without the emulator, and the rendering can change without touching behavior. |
| D4b | `chess/rules.lua` starts from `ink_knight/chess.lua` by Ink Knight (GPL-3.0, version 3 only), adapted to the contract below, with its rules and move-count tests adapted into `spec/`. | Rules already tested against reference counts. |
| D5 | The game model is a move tree, even though the interface shows a single line. | Variations later do not force a migration of saved data. |
| D6 | Positions are saved as FEN and moves in coordinate notation (`e2e4`, `e7e8q`). | Standard formats that engines and lichess understand. |
| D7 | Merida pieces from their SVGs, turned into bitmaps with `RenderImage:renderSVGImageFile` at square size. | Sharp at any window size. |
| D8 | Plain squares in two grays, no texture. | Clean, and it does not dither in 16 grays. |
| D9 | Pieces and board background are generated once per square size and kept in memory. | Scaling on every repaint is too slow for the Kindle. |
| D10 | Each book's state is saved in the document settings (`self.ui.doc_settings`), under a single key `chessboard`, with a schema version number. | It respects the user's metadata folder and travels with the book. |
| D11 | Code, comments and commit messages in English. Interface texts in English in the code, translatable, with a Spanish translation. | Convention of KOReader and its plugin catalog. |
| D12 | Automated tests for the logic; the interface is checked with synthetic taps and screenshots in the emulator. | |

## Licenses

The plugin is AGPL-3.0, the same as KOReader (`LICENSE`). Everything brought in (graphics, code) must be compatible with AGPL-3.0, and its origin and license are noted in the `README.md`. The published package includes a copy of `LICENSE`.

`chess/rules.lua` and the tests that come from Ink Knight (`spec/inkknight_rules_spec.lua`, `spec/perft_spec.lua`) stay under GPL-3.0, version 3 only; section 13 of both licenses allows combining them. Each one carries in its header its origin, the Beater Studios copyright notice and the date of our changes, and the GPL text goes in `chess/LICENSE-GPL-3.0`. Ink Knight's `NOTICE` (section 7(e)): do not use the names "Ink Knight" or "Beater Studios" in a way that looks like an official version. The positions in `spec/perft/` come from scalachess (MIT). Icons come only from Lucide (ISC).

Code can be brought from other plugins if its license is compatible and the maintainer approves it. Brought code carries in its header its origin, the commit, the original copyright and what was changed.

## Architecture

### Layers

Some modules are still planned: `ui/editor.lua` (today the editor is painted by `ui/window.lua`), `store.lua`, `model/library.lua` and `model/state.lua`.

```
DEPENDS ON KOREADER (no automated tests; checked with screenshots)

  main.lua            plugin: menu, life cycle, KOReader events
  ui/window.lua       paints the window; translates gestures into model calls
  ui/board.lua        paints board, pieces and marks
  ui/notation.lua     paints the strip of moves
  ui/editor.lua       paints the editor palette and tools
  ui/theme.lua        drawing sizes, grays, piece and icon cache
  store.lua           reads and writes the document settings
  prefsfile.lua       reads and writes the plugin's own preferences file
  i18n.lua            translatable texts
  selftest/           interface test with synthetic taps: runner.lua, helpers.lua
                      and one file per scenario

------------------------------------------------------------------------
PURE LUA (no KOReader; all with tests in spec/)

  model/session.lua   interaction with the board: selection, targets,
                      pending promotion, marks to show, active buttons
  model/scoresheet.lua  the moves as the window shows them: chips of a fork,
                      the strip, the lines of the room of the moves
  model/notation.lua  the moves written as in a book
  model/tree.lua      the tree of moves as indented lines, and the current
                      line with its marks
  model/chips.lua     the chips of a fork: which show, in rows, and where
  model/preferences.lua  the choices kept across books, to a plain table and back
  model/editor.lua    editing session: tool, place, erase, turn,
                      castling inference, validation
  model/layout.lua    window state and geometry: place, size, limits, states,
                      portrait and landscape, touch zones, drags
  model/rows.lua      the rows of buttons, floating and split
  model/floating.lua  geometry of the window floating over the page
  model/split.lua     geometry of the split screen and its grid of buttons
  model/rect.lua      rectangles as plain tables
  model/sizes.lua     the design sizes of the window
  model/export.lua    the game as PGN and as a lichess link
  model/library.lua   saved positions
  model/state.lua     full state of the book, to a plain table and back
  chess/game.lua      game: move tree and cursor
  chess/rules.lua     position, legal moves, FEN, notation
```

Dependency rules:

- Arrows only point down: `ui/` and `main.lua` use `model/`; `model/` uses `chess/`; `chess/` uses nothing.
- `chess/` and `model/` do not `require` any KOReader module, nor `ui/`, and do not touch files, the clock or the screen. They take numbers and tables and return numbers and tables; the date, the page and the screen size are passed as arguments. `spec/run.lua` checks this by loading them where KOReader `require`s fail.
- `model/layout.lua` works with rectangles as plain tables and gets the screen size and scale as data. It does not know `Geom` or `Screen`.
- `model/session.lua` exposes what must be drawn as data; `ui/board.lua` walks that and paints.
- `store.lua` only carries the table that `model/state.lua` produces to the document settings and back. Validation and version migration are in `model/state.lua`.
- `main.lua` wires the pieces together and holds no chess, interaction or drawing logic.

### Contracts between modules

Common conventions:

- A square is a number from 1 to 64: a1 = 1, b1 = 2, …, h1 = 8, a2 = 9, …, h8 = 64 (e4 = 29). The name `"e4"` is a display matter (`rules.squareName`). A piece is a FEN letter: `"P"`, `"n"`. A color is `"w"` or `"b"`.
- A move is `{ from = 13, to = 29, promotion = nil | "q" | "r" | "b" | "n" }`. Moves returned by `chess/rules.lua` add `castle` (the rook's square) when castling.
- A rectangle is `{ x, y, w, h }` in whole pixels.
- Functions that can fail because of input data return `nil, "message"`. Those that change something return whether it changed.

**`chess/rules.lua`**

```lua
rules.START_FEN
rules.square(file, rank)      -- -> square | nil   (1 to 8)
rules.fileOf(sq)  rules.rankOf(sq)                -- -> 1..8
rules.squareName(sq)          -- -> "e4"
rules.squareFromName(name)    -- -> square | nil
rules.fromFen(fen, chess960)  -- -> position | nil, err
rules.toFen(position)         -- -> string
rules.pieceAt(position, sq)   -- -> letter | nil
rules.turn(position)          -- -> "w" | "b"
rules.colorOf(letter)         -- -> "w" | "b"
rules.isCapture(position, move) -- -> boolean   (en passant too)
rules.kingSquare(position, color) -- -> square | nil
rules.legalMoves(position)    -- -> { move, ... }
rules.legalMovesFrom(position, sq) -- -> { move, ... }
rules.apply(position, move)   -- -> new position, legal move | nil, err   (does not modify the original)
rules.isCheck(position)       -- -> boolean
rules.status(position)        -- -> "ongoing" | "checkmate" | "stalemate"
rules.ending(position)        -- -> nil | "checkmate" | "stalemate" | "insufficient" | "fifty"
rules.san(position, move)     -- -> { piece = letter | nil, text = "bd7", promotion = letter | nil,
                              --      suffix = "+" | "#" | "" } | nil, err
rules.sanText(position, move) -- -> "Nbd7+" | nil, err
rules.sanString(san)          -- -> "Nbd7+"   (the parts rules.san gives, in one string)
rules.moveToUci(move, position) -- -> "e2e4"
rules.parseUci(position, uci) -- -> move | nil   (does not check that it is legal)
rules.validate(position)      -- -> true | nil, reason   (reason in English, the i18n key)
rules.perft(position, depth)  -- -> number
```

A position is `{ board, turn, castling, chess960, passant, halfmove, fullmove }`, with `board` mapping square to letter, and is immutable. In `san`, the interface draws a figurine instead of each letter; the full notation is `piece .. text .. "=" .. promotion .. suffix`. The en passant square is recorded after a move only if some pawn can take, as in lichess.

**`chess/game.lua`**

```lua
game.new(start_fen)           -- -> game | nil, err   (no argument: starting position)
game:reset(start_fen)         -- -> true | nil, err   (if it fails, nothing changes)
game:position()
game:play(move)               -- -> true | nil, err   (another move than the next one starts a variation)
game:back()  game:forward()  game:toStart()  game:toEnd()   -- -> boolean
game:canBack()  game:canForward()
game:lastMove()               -- -> nil | { move, number = 12, color = "b", san = <rules.san> }
game:recentMoves(count)       -- the last ones up to the cursor, oldest first
game:nextMoves(count)         -- those of the current line after the cursor
game:continuations()          -- -> { <as lastMove>, ... }, number of the current line's (0: none)
game:enter(index)             -- -> boolean   (plays that continuation; it becomes the current line)
game:canBackToFork()  game:backToFork()             -- the closest fork before the cursor
game:canDeleteVariation()  game:deleteVariation()   -- the variation the cursor is in, to its fork
game:size()                   -- -> how many moves, those of every variation included
game:variation(count)         -- -> nil (main line) | { moves = { <as lastMove>, ... }, size }
                              --    its first count moves along its main line; size: all its moves
game:line()                   -- -> the current line as serialize gives a game of one line
game:tree()                   -- -> { <as lastMove> + on_line, current, continuations = { ... } }, ...
game:startFen()
game:serialize()              -- -> { start = fen, moves = { "e2e4", ... }, cursor = 2,
                              --      variations?, walked?, ply? }
game.deserialize(table)       -- -> game | nil, err
```

The starting position must pass `rules.validate`. The game is a tree of moves (E01): the first continuation of a position is the main one, the others in the order they were played, with no limit of depth. The current line runs from the start through the cursor and on along the continuation last walked from each position, the main one where none was; `forward` and `toEnd` follow it and never stop at a fork. `moves` is always the main line, and a game with no variations is saved exactly as before them; `cursor` is the number of moves along the main line to the position shown, or to where its line leaves the main one. Only when there are variations: `variations`, a list of `{ at, moves, variations, walked }` (`at`: the number, from 1, of the move of the line it leaves that it is played instead of; its own `variations` and `walked` count along its `moves`), `walked`, a list of `{ at, continuation }` (for move `at` of the line, the number of the continuation last walked, when not the main one), and `ply`, the depth of the position shown along the current line. `tree` gives the continuations of the start, each with its own `continuations` in the same order, `on_line` on those of the current line and `current` on the move that led to the position shown.

**`model/layout.lua`**

```lua
layout.new{ screen_w, screen_h, scale, sizes }
layout.scaleFor(screen_w, screen_h)   layout.px(size, scale)
layout:setScreen(screen_w, screen_h)          -- rotation; keeps the window inside
layout:rects()      -- -> { window, board, buttons, strip, notation?, chips?, status? }
                    --    kept: the same table until the layout changes; never changed by callers
layout:squareRect(sq, flipped)
layout:hit(x, y, flipped)  -- -> nil (outside) | { zone = "board" | "button" | "notation" | "strip"
                           --                    | "chip", square, button = id, opens = row name,
                           --                    chip = number of the continuation }
layout:setChips(widths, current)   -- the text widths of the chips shown, in pixels; -> changed
layout:chips()             -- -> { { index, rect }, ... }   (those that fit; never without the current)
layout:moveTo(x, y)        layout:resize(steps)   layout:canResize(steps)
layout:minimize()  layout:maximize()  layout:restore()  layout:mode()
layout:setOpen(boolean)    layout:isOpen()
layout:buttons()           layout:button(id)  layout:buttonRect(id)
layout:showRow(name)       layout:shownRow()
layout:startDrag(x, y, flipped, locked)       layout:pressedButton()   layout:isHidden()
layout:squareSize()        layout.labelSquares(flipped)
layout:dirtyRect(previous_rects)
layout:serialize()         layout.deserialize(table, screen)
layout:preferences()       layout:usePreferences(table)   -- the choices kept across books
layout:setDrawer(open)     layout:isDrawerOpen()          -- split, the buttons behind the dots
layout:movesRoom()         -- -> nil | { rect = <rects().notation>, line = height of a line,
                           --          rows = whole lines in it, tree = whether split,
                           --          ends = split, the cells at the ends of the grid's bottom row }
```

- `sizes` carries design pixels defined in `model/sizes.lua` (`Theme.SIZES` in `ui/`), and `scale` is `layout.scaleFor` the screen: `row`, `button`, `border`, `margin`, `min_square`, `size_step`, `notation` (height of the move strip; 0 or nothing, no strip), `spacing` (gap between the board and a row that takes the place of the strip; split, on both sides of the room beside the board, next to the board and next to the edge of the screen), `divider`, `split_button`, `split_cell` (comfortable side of a split button), `split_room` (least room beside the split board in portrait), `split_least`, `chip` (height of a row of chips, split) and `chip_pad` (least room on each side of a chip's text).
- The window shows one button row at a time, by name (`"main"`, `"size"`, the editor's). A button can open another row instead of acting (`opens`); `"back"` opens the main one; opening or closing the window goes back to the main one. To add a row, declare it in `model/rows.lua` with the button that opens it. A row can have top buttons, in the place of the move strip.
- Buttons are laid out like a CSS flex row: if they don't fit at their size, they all shrink equally.
- Main row, from the left: eye (while the finger is on it the window is hidden: `isHidden`), move (the only place from which a drag moves the window), flip, edit and more; on the right, fork (back to the last fork), backward and forward. Held down, the arrows go to the start and the end of the current line. The more row: back, size, reset (trash can), cut (deletes a variation), split, QR and dark; close on the right.
- At a fork (more than one continuation of the position shown), its continuations show as chips (`setChips`, `chips`; `ui/window.lua` gives them before every repaint it asks for, with the lines): floating, in one row in the place of the move strip, unless the row shown has top buttons; split, in rows as high as a button between the moves and the grid, on the grid's columns, as many as fit while a line of moves stays (one row, as low as a line of moves, when no line stays). The chips of a row are as wide; those that do not fit are left out, never the current one.
- Split, the main row is by priority (`model/split.lua`): as many buttons as fit at a comfortable size, in whole rows at the foot of the room beside the board, fork and the arrows at the right end of the bottom row; when not all fit, the last cell has three dots (`open_drawer`) that open a drawer with the rest right above the grid, and turn into back (`close_drawer`); while it is open the moves and the chips do not show (`rects().notation`, `rects().chips` and `movesRoom()` are nil), and closing it shows them as before. The moves and the chips above the grid are as wide as it. The editor's row split uses the same grid but hides none of its buttons: rows for all of them, cells from their most (`split_button`) down, at the foot of the room, read as a palette from the top left (color, the pieces, back, clear, erase), row by row downwards, the row not full at the bottom from the left. While the board is bigger than at the default split (the book at `Split.TEXT_SHARE`), a grid keeps at least the columns it has there, its cells smaller, down to `split_least`; more columns than fit at that leave the rest to the drawer. Each split row says in `model/rows.lua` which order it takes (`order`). Split, the board is as big as fits beside the least room for the buttons and the moves (`Split.leastRoom`), with `spacing` on both its sides: `split_room` across in portrait (two columns of 75); a row of comfortable cells, the gap and one line of moves in landscape. On a screen too small for both, the board keeps its least size and the room gets what is left. The divider stops where the board stops growing: the board's part is never longer, along the split, than the biggest board with its coordinates, the borders and the divider, so at that limit the board fills its part; the limit is the screen's, the same whatever row shows.
- A button that would do nothing comes with `enabled = false`, and `hit` treats it like the row between buttons (`{ zone = "button" }` without `button`). `hit` counts the thin window border as part of the neighboring zone; with the window closed it returns `nil`.

**`model/rows.lua`**

```lua
rows.MAIN  rows.MOVE  rows.PEEK  rows.BACK  rows.OPEN_DRAWER  rows.CLOSE_DRAWER   -- ids
rows.floating(name)   -- -> nil | { left = { id, ... }, right = { id, ... }, upper = { id, ... } | nil }
rows.split(name)      -- -> nil (not shown split) | { ids = { id, ... }, navigation = { id, ... }, all,
                      --      order = split.BY_PRIORITY | split.READING }
rows.count(name)      -- -> buttons of the row under the board, the upper ones included
rows.isUpper(name, id)   rows.openedBy(id)   -- -> row name | nil   rows.resizeSteps(id)   -- -> -1 | 1 | nil
```

The rows only say which buttons there are, in order; `model/layout.lua` places them. Split, `ids` are by priority and `navigation` the ones that step along the line, at the right end of the bottom row; `all` (the editor's) hides none.

**`model/floating.lua`**

```lua
floating.maxSquare(screen_w, screen_h, px)    floating.fittedSquare(size, screen_w, screen_h, px)
floating.defaultSquare(screen_w, screen_h, px)   floating.framedSide(square, px)
floating.fitsOneRow(count, square, px)        floating.stripHeight(one_row, px)
floating.size(square, px, strip)              -- -> w, h
floating.defaultPlace(w, h, screen_w, screen_h, px)   -- -> x, y   (centred, at the bottom)
floating.fitted(x, y, w, h, screen_w, screen_h, margin)   -- -> window rect, kept on the screen
floating.rects(window, square, px, strip, strip_kind)    -- -> { window, inner, board, buttons,
                                              --      notation | chips }, frame
floating.placeButtons(rect, left, right, width)   -- -> { { id, rect }, ... }
```

Pure numbers: `px` are the sizes in pixels as `layout` scales them, and `model/layout.lua` keeps the place and the square. `placeButtons` lays out a row like a CSS flex row: left ones from the left, right ones from the right, all narrowed equally when they do not fit at `width`.

**`model/split.lua`**

```lua
split.TEXT_SHARE  split.MIN_TEXT_SHARE  split.LEAST_LINES  split.GRID_SHARE
split.BY_PRIORITY  split.READING             -- the orders of arrange
split.axis(screen_w, screen_h)               -- -> "y" (portrait: book above or below) | "x"
split.leastRoom(sizes, axis)                 -- design pixels kept beside the board
split.textLimits(screen_w, screen_h, px)     -- -> least, most room of the book along the split:
                                             --    least = max(quarter, what the biggest board leaves)
split.fitText(screen_w, screen_h, px, text)  split.textLength(screen_w, screen_h, px, share)
split.shareOf(screen_w, screen_h, text)
split.rects{ screen_w, screen_h, px, text_first, text, count, navigation, all, drawer, chips, current }
   -- -> { rects = { window, inner, reader, divider, board, controls, buttons, notation?, chips? },
   --      square, frame, grid = <priorityGrid>, chips = { { index, rect }, ... } }
split.priorityGrid(room, px, count, navigation, all, columns)   -- columns: the least kept
   -- -> { columns, rows, w, h, left, right, bottom, shown, hidden, drawer_rows }
split.cell(grid, column, row)                -- row 1 at the bottom; rows above it are the drawer's
split.arrange(grid, ids, navigation, order)  -- -> { shown = { { id, column, row }, ... }, more?, drawer }
split.travel(screen_w, screen_h, from_x, from_y, to_x, to_y)   -- how far the divider moved
```

`model/layout.lua` keeps what `rects` gives until its state changes. `arrange` by priority puts navigation at the right end of the bottom row and the rest from the bottom up; `READING`, only for a grid that hides none and has no navigation, from the top left, row by row down, in as few rows as it takes at the foot of the grid. `text` is the book's room along the split, kept within `textLimits`; the board is as big as fits beside `leastRoom`.

**`model/sizes.lua`**

A plain table of design pixels (see `sizes` above): `layout.new` takes it, `ui/theme.lua` gives it to the interface as `Theme.SIZES`, and the specs use it as it is.

**`model/session.lua`**

```lua
session.new(game)
session:tapSquare(sq)      -- -> { changed, played = move | nil, needs_promotion }
session:choosePromotion(letter)   session:cancelPromotion()   session:isPromoting()
session:navigate("back" | "forward" | "start" | "end" | "fork")   -- -> whether the position changed
session:chips()            -- -> nil (off a fork, hidden, editing) | { moves = <game:continuations()>, current, numbered }
session:chooseContinuation(index)   session:deleteVariation()   -- -> whether anything changed
session:deletion()         -- -> nil (main line) | { text = "Delete the variation %1 (%2 moves)?",
                           --      moves = "3. g3 fxg3 4. hxg3…", count = 6 }   (the question to ask)
session:reset()
session:resetting()        -- -> nil (no moves) | { text = "Start over? The game's %1 moves are deleted.",
                           --      count = 23 }   (the question to ask before reset)
session:startEdit()  session:finishEdit()  session:isEditing()
session:clearBoard()  session:toggleColor()  session:choosePiece(letter)  session:chooseEraser()
session:flip()             session:flipped()
session:settleLines(width_of, room)     -- after a change, before the repaint: settles what shows
session:notationLines(width_of, room)   -- room = { width, rows, indent, tree, bar = { width, gap } }
   -- -> { { indent = pixels, parts = <notation.parts>, bars = <tree.lines> }, ... }   (none while editing)
session:view()
   -- { squares = { [29] = { piece = "P", light = false, marks = { selected, target, capture, check } } },
   --   flipped, turn = "w", status = "ongoing", last_move = <game:lastMove()>,
   --   notation = { moves = { ... }, current = 3, numbered = true },
   --   promotion = nil | { square, color, choices = { { square = 61, piece = "Q" }, ... } },
   --   chips = <session:chips()>,
   --   buttons = { backward = true, forward = false, fork = false, cut = false, ... } }
```

`deletion` words the question the cut button asks before `deleteVariation`: `text` is the i18n key, singular or plural by `count` (every move deleting it deletes), and `moves` its first three moves along its main line as the lichess PGN writes them, with an ellipsis when there are more; `ui/` fills `%1` and `%2` with `I18n.template`. `resetting` words the question the trash can of the main row asks before `reset`, the same way, with `count` every move of the game; with no moves there is none, and the trash can starts over at once. Both questions are a KOReader `ConfirmBox` with Cancel and Delete; Cancel changes and repaints nothing. The editor's trash can (`clearBoard`) does not ask. `navigate` clears the selection and any pending promotion. The chips of a fork show when it is reached going on (forward, a move, a chip, the fork button, a cut), not going back (backward, held or not), so that stepping back does not look like a call to choose; they stay as they are until the position changes. On a fork with its chips hidden, `navigate("fork")` shows them without moving; otherwise it goes to the fork behind. Whether they show is not saved: a session given a game on a fork shows none. While a promotion is pending, the choices are queen, knight, rook and bishop, in the file of the promotion square toward the center; a tap elsewhere (or outside the board) cancels it, and meanwhile the window does not move. The editor edits the starting position: it starts from the visible position; its color button sets both the piece color and the side to move, and alone shows the color chosen: the piece buttons always show White's pieces (`view().tool_pieces`), whatever the color, and a tap on a square puts one of the color chosen; `clearBoard` sets the starting position and, if already there, empties the board; `finishEdit` starts a new game only if the position changed and is valid, otherwise the game and its line stay. While editing, the notation carries no moves.

`view().notation` is the current line around the position shown, up to 40 moves each side, with the marks of `tree.currentLine`. `notationLines` gives the lines the room of the moves shows, `room.rows` of them at most, `room.width` wide: with `room.tree` and variations, the tree of moves (`tree.lines`) in the window of lines that holds the current one (`tree.window`), which stays while the current line is in it (the first line shown is interaction state, not saved, forgotten when a new game starts); else the current line as `notation.lines` fits it, exactly as before variations. `settleLines` moves the window of lines and keeps the lines for the position shown and the room, like the chips; `ui/window.lua` calls it before every repaint it asks for. `notationLines`, called while painting, changes nothing: it gives what was settled, or works the lines out from the window settled last.

**`model/scoresheet.lua`**

```lua
scoresheet.new(game)
scoresheet:started()         -- a new game: chips hidden, the window of lines from the top
scoresheet:moved(shows_chips)   -- the position changed, going on (true) or back
scoresheet:chips()           scoresheet:hidesChips()   scoresheet:showChips()   scoresheet:canFork()
scoresheet:isNumbered()      scoresheet:notation()     -- <view().notation>
scoresheet:settleLines(width_of, room)   scoresheet:notationLines(width_of, room)
```

The session owns one and asks it for what `session:chips`, `view().notation`, `settleLines` and `notationLines` give, which it answers as described there outside the editor. What it works out is kept for the position shown until it changes.

**`model/editor.lua`**

```lua
editor.new(position)
editor:setTool(letter | "erase")   editor:tool()   editor:tapSquare(sq)
editor:clear()  editor:setStart()  editor:isStart()  editor:isChanged()
editor:setTurn(color)      editor:turn()
editor:position()          -- the position being built, to draw it
editor:result()            -- -> position | nil, reason
```

`result` carries no en passant square, starts at move 1 and has every castling right whose king and rook are on their starting squares.

**`model/notation.lua`**

```lua
notation.parts(moves, numbered, current)   -- -> { { kind = "text", text = "30." } | { kind = "figurine", piece = "B" }
                                  --      | { kind = "gap" } | { kind = "mark" } | { kind = "open" }, ... }
notation.wrap(parts, width_of, room)   -- -> lines of parts, cut between moves
notation.lines(moves, numbered, width_of, room, rows, current)   -- the lines that fit, around current
notation.fit(moves, numbered, width_of, room, current)   -- parts that fit; those of move current carry current = true
notation.chips(moves, numbered, current)   -- -> the parts of each chip of a fork, those of current with current = true
notation.width(parts, width_of)            -- -> how wide some parts are, side by side
```

A chip writes its move as the first one the strip shows. White's moves carry a number and a period; Black's only if first shown, with an ellipsis; without `numbered` (game from an edited position), no numbers. `width_of(part)` is supplied by `ui/`, and never depends on `current`: every text is measured at its bold width, so stepping along the line changes which parts are bold, not how the lines wrap. The strip shows the whole line with the current move in bold; it ends with the end of the line while the current move fits. A move can carry `off_line` (its parts too, drawn lighter), `marked` (a `mark` part after it: it has alternatives) and `opens` (an `open` part before it, the parenthesis of the variation shown, and its number even when Black's); a number, parenthesis or mark never ends a line apart from its move.

**`model/tree.lua`**

```lua
tree.hasVariations(moves)                    -- moves as game:tree() gives them
tree.lines(moves, numbered, width_of, room, step, bar)   -- -> { { indent, parts, bars }, ... }, line of the current move
tree.indent(step, deepest, room, widest, least)   -- -> { step, depth }   (the step and the deepest depth indented)
tree.window(count, current, rows, first)     -- -> the first line shown
tree.currentLine(moves)                      -- -> the current line for model/notation.lua, index of the current move
```

`lines` writes the tree as a book does: a line goes on along the main continuation; at a fork, the main move ends the line and each other continuation follows on lines of its own one step in, before the main line goes on. Each line is wrapped to the room left after its indent; only the first move of a line takes Black's number. The step shrinks to half (or to `least`, the room of a bar and its gap) for a narrow room, and then the depth indented is capped, so that no line is wider than the room. With `bar = { width, gap }`, each variation has a bar on its left on all its lines, those of the variations inside it included, `gap` before the text of its depth: `bars = { { x, w, on_line, starts }, ... }`, the outer first, `x` from the left of the room, `on_line` when the variation is on the current line, `starts` on its first line; the bars of lines one under another join, so a window of lines that cuts a variation cuts its bar at the edge. `window` keeps the first line given while the current one is among the rows with at least one line before it, else moves it the least; no rows are left empty at the end. `currentLine` opens the last move before or at the current one that is not its position's main continuation (none on the main line), and marks every other move whose position has more than one continuation.

**`model/chips.lua`**

```lua
chips.fit(widths, room, most_rows, current)   -- -> { columns, rows, first, last }
chips.fitPerRow(count, per_row, most_rows, current)   -- the same, per_row of them side by side
chips.widest(widths)                          -- -> the widest, at least 1
chips.place(fit, block, edge)                 -- -> { { index, rect }, ... }
```

`fit` shows every chip if they fit in `most_rows` rows `room` wide, all as wide as the widest needs; else as many as fit, in order, with `current` among them. Rows are as even as can be, the top ones full. `place` lays them in `block` in rows of the same height, each row from the left; `edge(j)` gives the x of the left edge of column `j + 1` of chips, and without it the columns share the width of the block. Split, a chip spans the fewest columns of the grid of buttons that hold the widest chip, so its edges are those of the cells under it; floating, the chips share the strip.

**`model/library.lua`** and **`model/state.lua`** (planned)

```lua
library.new()   library:add(name, fen, page, timestamp)   library:rename(id, name)
library:remove(id)   library:list()   -- most recent first
state.new()   state.serialize(state)   state.deserialize(table)   -- -> state, warning | nil
```

### Folder layout

```
chessboard.koplugin/
  _meta.lua  main.lua  i18n.lua  prefsfile.lua
  selftest/  runner.lua  helpers.lua  <scenario>.lua
  chess/     rules.lua  game.lua  LICENSE-GPL-3.0
  model/     session.lua  scoresheet.lua  editor.lua  notation.lua  tree.lua  chips.lua
             layout.lua  rows.lua  floating.lua  split.lua  rect.lua  sizes.lua
             preferences.lua  export.lua
  ui/        window.lua  board.lua  notation.lua  theme.lua
  assets/    pieces/merida/*.svg   icons/*.svg
  l10n/      es.lua
spec/        run.lua  helper.lua  *_spec.lua  perft/
```

`spec/` stays outside the plugin folder so it does not go into the installed package. Storefront (and AppStore) install only the folder holding the shallowest `_meta.lua` of the repository zip, so this layout is published without building a zip by hand. Do not create any other `_meta.lua` outside `chessboard.koplugin/`. To appear in Storefront the repository needs the `.koplugin` name or the `koreader-plugin` topic, a non-draft Release with a tag like `v1.0`, a `version` in `_meta.lua` and a `README.md`.

### State

One state object per open book; everything drawn comes from it.

| Part | Content | Saved |
|---|---|---|
| Game | Starting position (FEN), move tree, cursor | Yes |
| Board | Orientation | Yes |
| Window | Open or closed; normal, minimized or maximized; place and size for portrait and for landscape, as fractions of the screen | Yes |
| Saved positions | Name, FEN, page and date | Yes |
| Interaction | Selection, promotion picker, drag in progress, editing session | No |

Persistence: read on `onReaderReady`, written on `onSaveSettings` and on close, never on every move. If the data is not understood, the default state is used, a warning is logged, and what was saved is not erased until the next write. Preferences that do not belong to a book go in a file of their own in KOReader's settings folder, never in its global settings.

### Flow of a tap

1. The plugin's touch zone gets the gesture before the reader's.
2. If the window is closed or the gesture starts outside it, the handler returns `false` and the reader processes it.
3. If it starts inside, `ui/window.lua` asks `model/layout.lua` which zone it belongs to, and returns `true`.
4. `ui/` calls the model operation (for example `session:tapSquare(29)`). The model changes the state and returns what changed. `ui/` decides nothing.
5. A repaint of the affected region is requested with `UIManager:setDirty`; `model/layout.lua` computes the region.
6. KOReader calls `paintTo`, which draws the window from what the model exposes.

The only drag, moving the window, starts with `touch` and follows with `pan` and `pan_release`; while it lasts the whole gesture is captured. Size changes with buttons, not dragging.

### Drawing and refresh

- `paintTo` is a function of the state: it changes nothing and gives the same result if called twice.
- One repaint per user action. No timers to animate.
- Only the region that changed is marked dirty: the window, or the union of the old and new regions when the window moves, resizes or changes state. Switching button rows repaints only the row.
- Refresh `ui` (no flash) for normal use, and `flashui` on the window when it covers new text (opening and enlarging): on the Kindle's MTK screen, `ui` let the text show through the gray squares. Split, closing the drawer flashes the room beside the board too, so that the buttons that were there do not show under the moves.
- During a drag the window jumps to the new place on release, like KOReader's `MovableContainer`; it is not drawn along the way (on the Kindle, an outline following the finger lagged about 30 s). Only the move button is marked, once, as soon as the finger lands: painted directly on screen with a `fast` refresh and `forceRePaint`, like `Button:_doFeedbackHighlight`. KOReader only sends the first `pan` after about 35 dp of movement.
- Sizes in design pixels: those of the window geometry in `model/sizes.lua`, which `ui/theme.lua` gives the interface as `Theme.SIZES` and the specs use as they are; those only for drawing in `ui/theme.lua`. Pixels of a 600×800 reference screen, scaled by `min(short side / 600, long side / 800)` so turning the screen does not change them. On a 6-inch screen one is about 0.18 mm. No sizes outside those two files.
- Cache bitmaps are freed when the square size changes and when the book is closed.

### Board on electronic ink

- The Kindle shows 16 grays. Tones of squares, marks and buttons are named constants in `ui/theme.lua`, provisional until tested on the device.
- The text of the moves in the room beside the board split (not the strip floating) goes on a box in the gray of the coordinate strips, with the corners of a chip's card: white in the light look, like the buttons, and darker than the ground around it in the dark one. Split, the box runs from the card of the first button of the grid's bottom row to that of the last (`movesRoom().ends`), so that it lines up with the buttons.
- The marks differ by shape as well as tone: thick dark border on the selected piece, dot on an empty target, corners on a capture, a disc behind the king in check. The last move is not marked on the board; the move strip shows it in bold.
- Whose turn it is, mate ("#") and stalemate ("½") go in the corner where the coordinate strips meet.

### Translation and errors

- No visible text is written loose: all go through `i18n.lua`, which looks it up in `l10n/<language>.lua`, then KOReader's `gettext`, then leaves the English. Move notation uses figurines and is not translated.
- `chess/` does not throw on invalid input (a broken FEN, an illegal move): it returns `nil` and a message. Exceptions are for programming errors.
- A plugin failure must not prevent reading: event handlers log the error with `logger`, close the window and let the reader go on.
- Messages to the user are one line long and say what to do.

## Code style

- Lua 5.1 / LuaJIT. 4-space indentation, no tabs. Lines up to 100 columns.
- Everything `local`; no new globals. One module per file, which returns a table. `require`s at the top, in alphabetical order.
- `PascalCase` for classes and modules, `camelCase` for methods, `snake_case` for locals and fields, `UPPERCASE` for constants.
- Interface classes with KOReader's `:extend{}` / `:new{}`; `chess/` and `model/` use plain tables and functions.
- No magic numbers: sizes in `model/sizes.lua` and `ui/theme.lua`, grays in `ui/theme.lua`; chess values as named constants.
- Comments in English, only for the why or a non-obvious KOReader behavior. Each file starts with a line that says what it does.
- Short functions. A drawing function longer than a screen is split.
- `luacheck` with KOReader's configuration (`vendor/koreader-src/.luacheckrc`), if installed.

## Interface style

- Icons instead of text on buttons, from Lucide only: simple stroke, single tone.
- Surfaces of 39 design pixels (7 mm on a 6-inch screen) or more for everything tapped, squares of 29 (5 mm) or more; when a row does not fit, its buttons shrink, never below the room for the gray square of a held button around its icon.
- Thin borders, no shadows, gradients or textures.
- A disabled button looks lighter (60 %) and does not respond.
- Dialogs only to ask for a name or to confirm something that deletes data.
- Texts in KOReader's interface font.

## Tests

- **Logic.** `spec/*_spec.lua`, run by our own minimal runner `spec/run.lua`. Every public function in `chess/` and `model/` has tests, and every acceptance criterion that describes a behavior has at least one.
- **Interface.** `selftest/` (`CHESSBOARD_SELFTEST=1`) has named scenarios (`CHESSBOARD_SCENARIO`), one or more per story, each in a file of its own; `selftest/runner.lua` lists them and holds the synthetic gestures, and `selftest/helpers.lua` the steps and checks they share. Each injects gestures, checks the resulting state and leaves `selftest.txt` and screenshots `<scenario>_<v|h>_NN_<step>.png` in `emu-data/chessboard/`. The test does not judge how things look: look at the screenshots.
- **Sizes.** 632×840 and 840×632 at 150 dpi, with the Nunn EPUB only. A PDF run is added only if the change touches document pagination.
- **Real Kindle.** What can only be checked on the device (grays, ghosting, speed) is reported as not verified, never as done.

## Don't touch

- The sample books in `example-books/` (`*.pdf`, `*.epub`, `*.djvu`). They are not versioned or modified.
- `vendor/`: reference only.
- `LICENSE`.
- The acceptance criteria of the stories. If one looks wrong or impossible, stop and ask.

## When to stop and ask the maintainer

- Something that affects what the user sees or the format of saved data and is not decided here or in the story.
- An acceptance criterion you can't meet or verify.
- Third-party graphics or code whose license is not clearly compatible with AGPL-3.0.
- A failing test you don't understand. Don't delete it, skip it or change the expected value to make it pass.

## When a story is done

1. Every test in `spec/` passes, not just the new ones.
2. The interface test passes in portrait (632×840) and landscape (`EMULATE_READER_W=840 EMULATE_READER_H=632`).
3. If there are local docs, mark the story in the status table of `docs/stories.md` and update `docs/development.md`.
4. If what the user sees changed, update the `README.md` and the `version` in `_meta.lua`.
5. Report: what you did, the test output, and what was left unverified.
