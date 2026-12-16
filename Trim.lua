local _, app = ...
-- The frame round Camelot's character select bar: thin bronze edges,
-- chamfered lower corners and a riveted bracket at each top corner. The
-- game draws it as one bar 64 pixels tall from a left end, a middle and a
-- right end; here those are cut into corners and edges so it can wrap a
-- frame of any size. From the high-resolution sheet, drawn at half size.
--
-- WoW Forever has these sheets. Retail doesn't, so the pieces WoW FM uses
-- ship with it in Art\Camelot, cut from the same sheets at the same size,
-- and Retail reads those instead. Forever keeps reading the game's own.
local _, _, _, BUILD = GetBuildInfo()
local FOREVER = BUILD >= 16000 and BUILD < 17000
app.isForever = FOREVER
local CAMELOT = "Interface\\AddOns\\WoWFM\\Art\\Camelot\\"
local SHEET = 8064269                       -- uicharacterselectglues2xc60
local W, H = 2048, 1024
local LEFT   = { 1, 525 }                   -- each end is 280 x 128
local MIDDLE = { 283, 655 }                 -- the middle is 240 x 128
local RIGHT  = { 1, 785 }
if not FOREVER then                         -- Bar.tga: the three, side by side
    SHEET, W, H = CAMELOT .. "Bar.tga", 1024, 256
    LEFT, MIDDLE, RIGHT = { 1, 1 }, { 283, 1 }, { 525, 1 }
end
local CORNER, TOP, BOTTOM = 72, 48, 48      -- the cut, in sheet pixels
-- The bar hangs from the top of the screen, so a soft shadow is painted
-- above its top edge. The riveted corners are solid there; the top edge
-- starts below it.
local SHADOW = 14
-- Where the brackets end inside each corner: the left bracket fills its
-- corner's first 65 columns, the right one all but its first 6.
local HANGER_LEFT, HANGER_RIGHT = 65, 6
local SCALE = 0.5                           -- sheet pixels to UI units
-- The compact radio wears the bar half as large again: 96 tall rather
-- than the character select screen's 64, the same art evenly enlarged.
local COMPACT_SCALE = 0.75
-- How far the art reaches past the frame, so its bronze edge lands on
-- the frame's own edge rather than inside it.
local OUTSET = 6

-- Texture coordinates for a box of one piece: x1..x2 across, y1..y2 down.
local function Coords(piece, x1, y1, x2, y2)
    return (piece[1] + x1) / W, (piece[1] + x2) / W, (piece[2] + y1) / H, (piece[2] + y2) / H
end

-- compact: also fill the middle with the bar's own dark wood, so the
-- inside of the edges and the fill are one surface. The full radio keeps
-- its own face art there instead.
-- plain: no hangers. The top corners and edge are the bottom ones
-- mirrored, for a frame that does not hang from the top of the screen.
-- The rows of the bar's wood that are evenly dark, matching its bottom
-- edge: a frame without hangers fills and tiles from these.
local EVEN_TOP, EVEN_BOTTOM = 64, 80
function app.copper(frame, compact, plain)
    local SCALE = compact and COMPACT_SCALE or SCALE
    local cw, th, bh = CORNER * SCALE, TOP * SCALE, BOTTOM * SCALE
    -- A compact frame is the bar itself, drawn edge to edge: at its own
    -- height (128 sheet pixels at COMPACT_SCALE) nothing is stretched.
    local o = compact and 0 or OUTSET
    local parts = {}
    local function Part(piece, x1, y1, x2, y2, flip, mirror)
        local part = frame:CreateTexture(nil, "BORDER")
        parts[#parts + 1] = part
        if not part:SetTexture(SHEET) then return nil end
        local l, r, t, b = Coords(piece, x1, y1, x2, y2)
        if flip then t, b = b, t end
        if mirror then l, r = r, l end
        part:SetTexCoord(l, r, t, b)
        return part
    end
    local function Corner(piece, x1, y1, x2, y2, point, dx, dy, flip)
        local part = Part(piece, x1, y1, x2, y2, flip)
        if not part then return false end
        part:SetSize((x2 - x1) * SCALE, (y2 - y1) * SCALE)
        part:SetPoint(point, frame, point, dx, dy)
        return true
    end
    -- Each top corner is a riveted bracket beside a short run of top edge.
    -- That run carries the same shadow as the edge, so it starts below it
    -- too, or the shadow would stop dead where the corner meets the edge.
    local sh = SHADOW * SCALE
    local ok, ends
    local E = (280 - CORNER) * SCALE        -- one end's wood beside its corner
    if plain then
        ok = Corner(LEFT, 0, 128 - BOTTOM, CORNER, 128, "TOPLEFT", -o, o, true)
            and Corner(RIGHT, 280 - CORNER, 128 - BOTTOM, 280, 128, "TOPRIGHT", o, o, true)
    else
        ok = Corner(LEFT, 0, 0, HANGER_LEFT, TOP, "TOPLEFT", -o, o)
            and Corner(LEFT, HANGER_LEFT, SHADOW, CORNER, TOP, "TOPLEFT", HANGER_LEFT * SCALE - o, o - sh)
            and Corner(RIGHT, 280 - CORNER + HANGER_RIGHT, 0, 280, TOP, "TOPRIGHT", o, o)
            and Corner(RIGHT, 280 - CORNER, SHADOW, 280 - CORNER + HANGER_RIGHT, TOP, "TOPRIGHT", o - (CORNER - HANGER_RIGHT) * SCALE, o - sh)
    end
    ok = ok and Corner(LEFT, 0, 128 - BOTTOM, CORNER, 128, "BOTTOMLEFT", -o, -o)
        and Corner(RIGHT, 280 - CORNER, 128 - BOTTOM, 280, 128, "BOTTOMRIGHT", o, -o)
    if ok then
        -- Edges stretch between the corners: each hangs its top-left on
        -- one point of the frame and its bottom-right on another.
        local edges = {
            { MIDDLE, 0, SHADOW, 240, TOP,            "TOPLEFT", cw - o, o - SHADOW * SCALE, "TOPRIGHT", o - cw, o - th },
            { MIDDLE, 0, 128 - BOTTOM, 240, 128,      "BOTTOMLEFT", cw - o, bh - o,  "BOTTOMRIGHT", o - cw, -o },
            { LEFT, 0, TOP, CORNER, 128 - BOTTOM,     "TOPLEFT", -o, o - th,         "BOTTOMLEFT", cw - o, bh - o },
            { RIGHT, 280 - CORNER, TOP, 280, 128 - BOTTOM, "TOPRIGHT", o - cw, o - th, "BOTTOMRIGHT", o, bh - o },
        }
        if plain then
            edges[1] = { MIDDLE, 0, 128 - BOTTOM, 240, 128, "TOPLEFT", cw - o, o, "TOPRIGHT", o - cw, o - bh, true }
            -- The wood darkens down the strip, and both edges here are the
            -- dark bottom one, so the sides take only the evenly dark rows.
            edges[3][3], edges[3][5] = EVEN_TOP, EVEN_BOTTOM
            edges[4][3], edges[4][5] = EVEN_TOP, EVEN_BOTTOM
            edges[3][8], edges[4][8] = o - bh, o - bh
        end
        local height, width = frame:GetHeight(), frame:GetWidth()
        -- The bar's wood fades darker toward each end over the whole end
        -- piece, not just its corner. A compact frame wide enough draws each
        -- end in full, so the fade runs as it does on the character select
        -- screen, and stretches only the middle strip between them.
        ends = compact and height and width and width >= 2 * (cw + E) + 8
        local midTop = plain and bh or th
        local function Ends(y1, y2, flip, top, h)
            local left = Part(LEFT, CORNER, y1, 280, y2, flip)
            local right = Part(RIGHT, 0, y1, 280 - CORNER, y2, flip)
            if not (left and right) then return false end
            left:SetSize(E, h)
            left:SetPoint("TOPLEFT", frame, "TOPLEFT", cw, -top)
            right:SetSize(E, h)
            right:SetPoint("TOPLEFT", frame, "TOPLEFT", width - cw - E, -top)
            return true
        end
        if ends then
            if plain then
                ok = Ends(128 - BOTTOM, 128, true, 0, bh)
            else
                ok = Ends(SHADOW, TOP, false, sh, th - sh)
            end
            ok = ok and Ends(128 - BOTTOM, 128, false, height - bh, bh)
            for i = 1, 2 do
                edges[i][7], edges[i][10] = cw + E, -(cw + E)
            end
        end
        -- A tall frame tiles its sides and wood at the art's own size
        -- instead of stretching one strip: each tile is mirrored from the
        -- one before, so the grain runs on without a seam.
        local span = EVEN_BOTTOM - EVEN_TOP
        local tall = plain and height and width and height - (plain and bh or th) - bh > span * SCALE * 1.5
        if tall then
            edges[3], edges[4] = nil, nil
            local top = bh
            local total = height - top - bh
            local step = span * SCALE
            local function Tile(piece, x1, x2, left, w, layer)
                local tileW = (x2 - x1) * SCALE
                local across = 0
                local column = 0
                while across < w - .01 do
                    local cwid = math.min(tileW, w - across)
                    local mirror = column % 2 == 1
                    local cx1, cx2 = x1, x1 + cwid / SCALE
                    if mirror then cx1, cx2 = x2 - cwid / SCALE, x2 end
                    local down, row = 0, 0
                    while down < total - .01 do
                        local h = math.min(step, total - down)
                        local rows = h / SCALE
                        local flip = row % 2 == 1
                        local y1, y2 = EVEN_TOP, EVEN_TOP + rows
                        if flip then y1, y2 = EVEN_BOTTOM - rows, EVEN_BOTTOM end
                        local part = Part(piece, cx1, y1, cx2, y2, flip, mirror)
                        if not part then return false end
                        if layer then part:SetDrawLayer(layer, 1) end
                        part:SetSize(cwid, h)
                        part:SetPoint("TOPLEFT", frame, "TOPLEFT", left + across, -(top + down))
                        down, row = down + h, row + 1
                    end
                    across, column = across + cwid, column + 1
                end
                return true
            end
            if ends then
                ok = ok and Tile(LEFT, 0, 280, 0, cw + E)
                    and Tile(RIGHT, 0, 280, width - cw - E, cw + E)
                    and Tile(MIDDLE, 2, 240, cw + E, width - 2 * (cw + E), "BACKGROUND")
            else
                ok = ok and Tile(LEFT, 0, CORNER, -o, cw)
                    and Tile(RIGHT, 280 - CORNER, 280, width - cw + o, cw)
                    and Tile(MIDDLE, 0, 240, cw - o, width - 2 * cw + 2 * o, "BACKGROUND")
            end
            -- The tiles are the fill, so skip the stretched one below.
            if ok then compact = false end
        end
        if ok and ends and compact then
            -- The ends' share of the wood between the top and bottom edges.
            if plain then
                ok = Ends(EVEN_TOP, EVEN_BOTTOM, false, midTop, height - midTop - bh)
            else
                ok = Ends(TOP, 128 - BOTTOM, false, midTop, height - midTop - bh)
            end
        end
        for _, e in ipairs(edges) do
            local part = Part(e[1], e[2], e[3], e[4], e[5], e[12])
            if not part then ok = false; break end
            part:SetPoint("TOPLEFT", frame, e[6], e[7], e[8])
            part:SetPoint("BOTTOMRIGHT", frame, e[9], e[10], e[11])
        end
    end
    if ok and compact then
        -- The strip's first two columns are darker, which shows as a seam
        -- beside the full ends.
        local from = ends and 2 or 0
        local fill = plain and Part(MIDDLE, from, EVEN_TOP, 240, EVEN_BOTTOM) or Part(MIDDLE, from, TOP, 240, 128 - BOTTOM)
        if fill then
            fill:SetDrawLayer("BACKGROUND", 1)
            local inset = ends and cw + E or cw - o
            fill:SetPoint("TOPLEFT", frame, "TOPLEFT", inset, o - (plain and bh or th))
            fill:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -inset, bh - o)
        end
    end
    if not ok then
        for _, part in ipairs(parts) do part:Hide() end
        return false
    end
    return parts
end

-- The upright bronze divider between the bar's buttons on the character
-- select screen, at x from the frame's left edge. Centered on the bar's
-- height, the way the game draws it, at the compact radio's size.
local DIVIDER = { 2031, 1, 14, 96 }         -- x, y, width, height on the sheet
if not FOREVER then DIVIDER = { 807, 1, 14, 96 } end
-- Measured on the sheet: the bronze of the left end gives way to the dark
-- inside 30 pixels in, the right end's 32 pixels in, and the divider's
-- bronze bar is its middle 6 pixels. In UI units at the compact size:
app.COPPER_INNER_LEFT = 30 * COMPACT_SCALE
app.COPPER_INNER_RIGHT = 32 * COMPACT_SCALE
app.COPPER_DIVIDER_HALF = 3 * COMPACT_SCALE
function app.copperDivider(frame, x)
    -- Above the painted scene (BORDER 6), which sits over the frame's wood.
    local part = frame:CreateTexture(nil, "BORDER", nil, 7)
    if not part:SetTexture(SHEET) then part:Hide() return nil end
    local dx, dy, dw, dh = unpack(DIVIDER)
    part:SetTexCoord(dx / W, (dx + dw) / W, dy / H, (dy + dh) / H)
    part:SetSize(dw * COMPACT_SCALE, dh * COMPACT_SCALE)
    part:SetPoint("CENTER", frame, "LEFT", x, 0)
    return part
end

-- Other Camelot parts, cut from their high-resolution sheets: the thin
-- divider with riveted diamond ends from the bank, the bronze ring from
-- the talent trees, and the chamfered bar track from the stat bars.
local PARTS = {
    divider = { sheet = 8188339, w = 1024, h = 128, box = { 1, 1, 865, 33 }, cap = 24 },
    ring    = { sheet = 8281590, w = 2048, h = 1024, box = { 1847, 311, 1987, 451 } },
    track   = { sheet = 8490352, w = 512, h = 128, box = { 1, 1, 263, 53 }, cap = 20 },
}
if not FOREVER then                         -- each part on its own, one pixel in
    PARTS.divider = { sheet = CAMELOT .. "Divider.tga", w = 1024, h = 64, box = { 1, 1, 865, 33 }, cap = 24 }
    PARTS.ring    = { sheet = CAMELOT .. "Ring.tga", w = 256, h = 256, box = { 1, 1, 141, 141 } }
    PARTS.track   = { sheet = CAMELOT .. "Track.tga", w = 512, h = 64, box = { 1, 1, 263, 53 }, cap = 20 }
end

-- One texture showing a whole part. Returns nil if the part can't load.
function app.copperArt(parent, name, layer)
    local p = PARTS[name]
    local t = parent:CreateTexture(nil, layer or "ARTWORK")
    if not t:SetTexture(p.sheet) then t:Hide() return nil end
    local x1, y1, x2, y2 = unpack(p.box)
    t:SetTexCoord(x1 / p.w, x2 / p.w, y1 / p.h, y2 / p.h)
    return t
end

-- A part stretched sideways without stretching its ends: a holder frame
-- with a fixed left end, a stretching middle and a fixed right end. Size
-- and place the holder; height sets how tall the part is drawn.
function app.copperStrip(parent, name, height, layer)
    local p = PARTS[name]
    local holder = CreateFrame("Frame", nil, parent)
    holder:SetHeight(height)
    local x1, y1, x2, y2 = unpack(p.box)
    local scale = height / (y2 - y1)
    local capW = p.cap * scale
    local cuts = { { x1, x1 + p.cap }, { x1 + p.cap, x2 - p.cap }, { x2 - p.cap, x2 } }
    for i, c in ipairs(cuts) do
        local t = holder:CreateTexture(nil, layer or "ARTWORK")
        if not t:SetTexture(p.sheet) then holder:Hide() return holder end
        t:SetTexCoord(c[1] / p.w, c[2] / p.w, y1 / p.h, y2 / p.h)
        t:SetPoint("TOP")
        t:SetPoint("BOTTOM")
        if i == 1 then
            t:SetPoint("LEFT")
            t:SetWidth(capW)
        elseif i == 3 then
            t:SetPoint("RIGHT")
            t:SetWidth(capW)
        else
            t:SetPoint("LEFT", capW, 0)
            t:SetPoint("RIGHT", -capW, 0)
        end
    end
    return holder
end

-- Whether the game has an atlas by this name. SetAtlas says nothing when
-- a name is unknown, so ask first.
function app.hasAtlas(name)
    return C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name) ~= nil or false
end

-- A painted backdrop inside the copper frame: Camelot's group finder scene.
-- It sits over the frame's own wood, fitted to the border's inner edge,
-- with the text and art above it. Measured on the sheet, the inside starts
-- 30 pixels in on the left, 32 on the right and about 28 from the top and
-- bottom (hanging or plain), and each inner corner is cut at an angle about
-- 8 pixels across and 7 down. The scene follows that: a middle band edge to
-- edge, and three steps at the top and bottom that pull in toward the
-- corners. top: 0 to 1, where the crop starts down the picture; bottom:
-- where it ends. Returns the scene, or nil where the art is missing.
local SCENE = { sheet = 8373327, w = 1024, h = 512, box = { 1, 1, 450, 449 } }
if not FOREVER then SCENE = { sheet = CAMELOT .. "Scene.tga", w = 512, h = 512, box = { 1, 1, 450, 449 } } end
app.SCENE_TOP = 28 * COMPACT_SCALE
app.SCENE_TOP_HANGING = app.SCENE_TOP
local CUT_W, CUT_H, STEPS = 8 * COMPACT_SCALE, 7 * COMPACT_SCALE, 3
function app.copperScene(frame, top, bottom)
    local probe = frame:CreateTexture(nil, "BORDER", nil, 6)
    if not probe:SetTexture(SCENE.sheet) then probe:Hide() return nil end
    local x1, y1, x2, y2 = unpack(SCENE.box)
    local u1, u2 = x1 / SCENE.w, x2 / SCENE.w
    local v1 = (y1 + (y2 - y1) * (top or 0)) / SCENE.h
    local v2 = (y1 + (y2 - y1) * (bottom or 1)) / SCENE.h
    -- The middle band, then each step: how far it pulls in, and where.
    local pieces = { probe }
    for _ = 1, STEPS * 2 do
        local t = frame:CreateTexture(nil, "BORDER", nil, 6)
        t:SetTexture(SCENE.sheet)
        pieces[#pieces + 1] = t
    end
    local scene = { pieces = pieces, inset = app.SCENE_TOP }
    local function Place()
        local width, height = frame:GetSize()
        if not (width and height) or width <= 0 or height <= 0 then return end
        local left, right = app.COPPER_INNER_LEFT, app.COPPER_INNER_RIGHT
        local topEdge, bottomEdge = scene.inset, app.SCENE_TOP
        local w = width - left - right
        local h = height - topEdge - bottomEdge
        if w <= 0 or h <= 2 * CUT_H then return end
        -- One rectangle inside the scene's area, in UI units from its top
        -- left, cut from the matching part of the picture.
        local function Put(t, x, y, pw, ph)
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", frame, "TOPLEFT", left + x, -(topEdge + y))
            t:SetSize(pw, ph)
            t:SetTexCoord(u1 + (u2 - u1) * x / w, u1 + (u2 - u1) * (x + pw) / w,
                v1 + (v2 - v1) * y / h, v1 + (v2 - v1) * (y + ph) / h)
        end
        Put(pieces[1], 0, CUT_H, w, h - 2 * CUT_H)
        local step = CUT_H / STEPS
        for n = 1, STEPS do
            -- The step nearest the edge pulls in the most.
            local pull = CUT_W * (STEPS - n + 0.5) / STEPS
            Put(pieces[1 + n], pull, (n - 1) * step, w - 2 * pull, step)
            Put(pieces[1 + STEPS + n], pull, h - n * step, w - 2 * pull, step)
        end
    end
    function scene.Fit(topInset)
        scene.inset = topInset or app.SCENE_TOP
        Place()
    end
    function scene:SetShown(shown) for _, t in ipairs(pieces) do t:SetShown(shown) end end
    function scene:Show() self:SetShown(true) end
    function scene:Hide() self:SetShown(false) end
    frame:HookScript("OnSizeChanged", Place)
    Place()
    return scene
end
