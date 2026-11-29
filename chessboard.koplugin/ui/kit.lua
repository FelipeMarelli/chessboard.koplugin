-- The pieces the window is drawn with: buttons, discs and rings, centred bitmaps and texts. Each
-- one paints in a rect it is given, with the style of ui/theme.lua, and decides nothing.
local Blitbuffer = require("ffi/blitbuffer")
local Rect = require("model/rect")
local Theme = require("ui/theme")

local Kit = {}

function Kit.fill(bb, rect, color)
    bb:paintRect(rect.x, rect.y, rect.w, rect.h, color)
end

-- A frame of the given width inside rect.
function Kit.frame(bb, rect, width, color)
    Kit.fill(bb, { x = rect.x, y = rect.y, w = rect.w, h = width }, color)
    Kit.fill(bb, { x = rect.x, y = rect.y + rect.h - width, w = rect.w, h = width }, color)
    Kit.fill(bb, { x = rect.x, y = rect.y, w = width, h = rect.h }, color)
    Kit.fill(bb, { x = rect.x + rect.w - width, y = rect.y, w = width, h = rect.h }, color)
end

-- A bitmap with straight alpha (pieces, icons), centred in rect.
function Kit.bitmap(bb, image, rect)
    local w, h = image:getWidth(), image:getHeight()
    local x, y = Rect.centred(rect, w, h)
    bb:alphablitFrom(image, x, y, 0, 0, w, h)
end

-- An icon mask (Theme.iconMask) centred in rect, painted in a gray.
function Kit.mask(bb, mask, rect, color)
    local w, h = mask:getWidth(), mask:getHeight()
    local x, y = Rect.centred(rect, w, h)
    bb:colorblitFrom(mask, x, y, 0, 0, w, h, color)
end

-- A disc centred in rect, or a ring when a line width is given.
function Kit.disc(bb, rect, radius, color, width)
    local x, y = Rect.centred(rect, 0, 0)
    bb:paintCircle(x, y, radius, color, width)
end

-- A side, "w" or "b", as a disc of its color with a ring in ink around it: a white disc ringed
-- in black on a light ground, a black one ringed in white on a dark one.
function Kit.side(bb, rect, radius, stroke, side, ink)
    Kit.disc(bb, rect, radius, Theme.SIDE[side])
    Kit.disc(bb, rect, radius, ink, stroke)
end

-- A text size_px high in the interface font, centred in rect.
function Kit.text(bb, rect, text, size_px, color, bold)
    local widget = Theme.text(text, size_px, color, bold)
    local size = widget:getSize()
    widget:paintTo(bb, Rect.centred(rect, size.w, size.h))
    widget:free()
end

-- Fades what is painted in a square towards a gray, by a share from 0 to 1. lightenRect fades
-- towards white only, which would light up a gray ground around an icon.
function Kit.fade(bb, x, y, side, gray, by)
    local value = gray:getColor8().a
    bb:paintRect(x, y, side, side, Blitbuffer.Color8A(value, math.floor(0xFF * by)),
        bb.setPixelBlend)
end

-- The radius of the corners of a card side pixels high: Theme.BUTTON.round of it.
local function radius_of(side)
    return math.floor(side * Theme.BUTTON.round + 0.5)
end

-- A rect filled with corners rounded by radius. paintRoundedRect leaves them jagged: a thin
-- anti-aliased border of the same gray goes over its edge.
local function rounded(bb, rect, radius, color)
    bb:paintRoundedRect(rect.x, rect.y, rect.w, rect.h, color, radius)
    bb:paintBorder(rect.x, rect.y, rect.w, rect.h, Theme.px(Theme.BUTTON.stroke), color, radius,
        true)
end

-- The card of a button: a square as big as fits in its cell leaving Theme.BUTTON.gap around it.
local function card_of(cell)
    local side = math.min(cell.w, cell.h) - 2 * Theme.px(Theme.BUTTON.gap)
    local x, y = Rect.centred(cell, side, side)
    return { x = x, y = y, w = side, h = side }
end

-- The side of the icon of a button: its share of the card, or, bare, as high as the button.
function Kit.iconSide(cell, bare)
    if bare then
        return math.min(cell.h, cell.w - 2 * Theme.px(Theme.BUTTON.gap))
    end
    return math.floor(card_of(cell).w * Theme.BUTTON.icon + 0.5)
end

-- A button in the cell its row gives it: a card on the ground of the row, with its content painted
-- by paint_face(bb, cell, ink), ink the gray of its icon. look.down: held down, the card darker.
-- look.dim: a share to lighten the icon by, when it does nothing now or is a tool not chosen.
-- look.bare: no card, the icon as big as the button.
function Kit.button(bb, cell, look, paint_face)
    local style = Theme.BUTTON
    -- What is under the icon: the tray for a bare button, else the card on the ground of the row.
    local ground = look.bare and style.tray or style.ground
    local under = look.bare and ground or (look.down and style.down or style.face)
    Kit.fill(bb, cell, ground)
    if not look.bare then
        local card = card_of(cell)
        rounded(bb, card, radius_of(card.w), under)
    end
    paint_face(bb, cell, look.down and style.down_ink or style.ink)
    if look.dim then
        local side = Kit.iconSide(cell, look.bare)
        local x, y = Rect.centred(cell, side, side)
        Kit.fade(bb, x, y, side, under, look.dim)
    end
end

-- A chip of a fork in the cell its row gives it: a card like that of a button, as long as the
-- cell, leaving the same gap around it, with its text painted by paint_face(bb, card, ink).
function Kit.chip(bb, cell, paint_face)
    local style = Theme.BUTTON
    Kit.fill(bb, cell, style.ground)
    local card = Rect.inset(cell, Theme.px(style.gap))
    rounded(bb, card, radius_of(math.min(card.w, card.h)), style.face)
    paint_face(bb, card, style.ink)
end

-- A box filling rect in a gray, with the corners of the card of a chip (as high as a button of the
-- floating window): the ground of the text of the moves.
function Kit.box(bb, rect, color)
    local card = Theme.px(Theme.SIZES.chip) - 2 * Theme.px(Theme.BUTTON.gap)
    rounded(bb, rect, radius_of(card), color)
end

return Kit
