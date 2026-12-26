-- AI Commander Mode, the interface's part (github.com/axisrow/ai-commander, ai-commander/lua/panel.lua): the rings
-- of the areas on the ground and the panel with the buttons and the counts. Shown only while an AI plays for this
-- player. A thread moves the rings with the world every frame. The marker in the middle of an area (the game's own
-- crosshair) is made by the simulation and stays as long as the area does (lua/state.lua).
--
-- Read in a window on 2026-12-20, after the checks without one had passed:
--  - the buttons took no clicks: the view of the world is deeper than a control made without a depth, and it won
--    every click; the panel is given a depth above the game's own clusters (theirs is 10);
--  - the first panel's buttons lay under the panel of resources (they were set from the panel's edge, and a control's
--    place is its place on the screen), and the next one lay off the screen below its bottom edge (it was hung under
--    the game's "control cluster", which is the row of controls at the bottom of the screen). The panel is counted
--    from the game's screen group now: centred from left to right, 72 under the top edge.
local UIUtil = import('/lua/ui/uiutil.lua')
local Group = import('/lua/maui/group.lua').Group
local Text = import('/lua/maui/text.lua').Text
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local gamemain = import('/lua/ui/game/gamemain.lua')
local Areas = import('/mods/ai-commander/lua/areas.lua')

local textures = {attack = '/game/marker/ring_red02-blur.dds', defend = '/game/marker/ring_blue02-blur.dds'}
local words = {attack = 'ATTACK', defend = 'DEFEND'}

local panel, counts = false, false
local rings = {}          -- an area's id -> {area = the area as last shown, ring, label}
local watching, alive = false, false
local view = false        -- the view of the world, taken when the interface is made

local function Shown()
    local sync = rawget(_G, 'Sync')
    return sync and sync.AICommander or nil
end

local function RingDestroy(ring)
    ring.ring:Destroy()
    ring.label:Destroy()
end

-- a ring is the game's own ring of a ping, drawn with the texture of its kind, and the word of the kind in the middle
local function RingCreate(area)
    local frame = GetFrame(0)
    local ring = {area = area}
    ring.ring = Bitmap(frame)
    ring.ring:SetTexture(UIUtil.UIFile(textures[area.kind]))
    ring.ring:SetAlpha(0.7)
    ring.ring:DisableHitTest()
    ring.label = Text(frame)
    ring.label:SetText(words[area.kind])
    ring.label:SetFont(UIUtil.bodyFont, 12)
    ring.label:DisableHitTest()
    return ring
end

-- the ring where its area is on the screen now. A circle on the ground is an ellipse on the screen: as wide as the
-- area is from west to east and as tall as from north to south, both read from the world, so that it lies on the
-- ground at any tilt of the camera; never smaller than 12 by 8 pixels, so that it is seen from far up
local function RingPlace(ring)
    local area = ring.area
    local centre = view:Project({area.x, area.y, area.z})
    local east = view:Project({area.x + area.r, area.y, area.z})
    local south = view:Project({area.x, area.y, area.z + area.r})
    local rx = math.abs(east.x - centre.x)
    local rz = math.abs(south.y - centre.y)
    if rx < 6 then rx = 6 end
    if rz < 4 then rz = 4 end
    ring.ring.Left:Set(centre.x - rx)
    ring.ring.Top:Set(centre.y - rz)
    ring.ring.Width:Set(2 * rx)
    ring.ring.Height:Set(2 * rz)
    ring.label.Left:Set(centre.x - ring.label.Width() / 2)
    ring.label.Top:Set(centre.y + 5)
end

local buttons = {}         -- the panel's buttons, by their labels

-- a button of the panel, x from the panel's left edge. A control's place in this interface is its place on the
-- screen: a parent's edge is not added, so the button's place is worked out from the panel's (as the game's own
-- LayoutHelpers do). The first play in a window had the buttons at the screen's corner, under the panel of resources.
local function Button(parent, label, x, onClick)
    local b = UIUtil.CreateButtonStd(parent, '/BUTTON/medium/', label, 11, 0, 0)
    b.Left:Set(function() return parent.Left() + x end)
    b.Top:Set(function() return parent.Top() end)
    b.OnClick = onClick
    buttons[label] = b
    return x + b.Width() + 4, b.Height()
end

local function Create()
    local parent = gamemain.GetGameParent()
    panel = Group(parent)
    panel.Depth:Set(20)
    local width, height = 0, 0
    width, height = Button(panel, 'Attack area', width, function() Areas.Toggle('attack') end)
    width, height = Button(panel, 'Defend area', width, function() Areas.Toggle('defend') end)
    width, height = Button(panel, 'Clear attack', width, function() SimCallback({Func = 'AICommanderClear', Args = {kind = 'attack'}}) end)
    width, height = Button(panel, 'Clear defend', width, function() SimCallback({Func = 'AICommanderClear', Args = {kind = 'defend'}}) end)
    panel.Width:Set(width)
    panel.Height:Set(height + 18)
    -- under the bar at the top of the screen (the game's avatars and its buttons stand in the middle of it), centred
    -- from left to right. The place is counted from the game's screen group, which fills the screen. (A try hung the
    -- panel under the game's "control cluster": in the layouts of this game that cluster is the row of controls at
    -- the bottom of the screen, and the panel went off the screen below it.)
    panel.Left:Set(function() return parent.Left() + (parent.Width() - panel:Width()) / 2 end)
    panel.Top:Set(function() return parent.Top() + 72 end)
    counts = Text(panel)
    counts:SetFont(UIUtil.bodyFont, 12)
    counts.Left:Set(function() return panel.Left() end)
    counts.Top:Set(function() return panel.Top() + height + 2 end)
end

local function Destroy()
    for _, ring in rings do RingDestroy(ring) end
    rings = {}
    buttons = {}
    if panel then
        panel:Destroy()
        panel, counts = false, false
    end
end

-- the rings as the simulation has the areas now, and the line of counts
local function Refresh()
    local list = Shown().areas[GetFocusArmy()] or {}
    local seen, text = {}, ''
    local n = {}
    for _, kind in {'attack', 'defend'} do n[kind] = {0, 0} end
    for _, area in list do
        seen[area.id] = true
        if not rings[area.id] then rings[area.id] = RingCreate(area) end
        rings[area.id].area = area
        n[area.kind][1] = n[area.kind][1] + 1
        n[area.kind][2] = n[area.kind][2] + (area.units or 0)
    end
    for id, ring in rings do
        if not seen[id] then
            RingDestroy(ring)
            rings[id] = nil
        end
    end
    local on = Areas.IsOn()
    if on then
        text = 'Click on the ground: an area to ' .. words[on] .. '; Shift: several. The key again or Esc ends.   '
    end
    text = text .. 'Attack: ' .. n.attack[1] .. ' areas, ' .. n.attack[2] .. ' units    Defend: ' .. n.defend[1]
        .. ' areas, ' .. n.defend[2] .. ' units'
    counts:SetText(text)
end

-- how many rings are on the ground now
function Rings()
    local n = 0
    for _, ring in rings do n = n + 1 end
    return n
end

-- where the panel is on the screen now: its left, top, width and height
function PanelBox()
    if not panel then return false end
    return panel.Left(), panel.Top(), panel.Width(), panel.Height()
end

-- the button itself, by its label: for a check
function ButtonOf(label)
    return buttons[label] or false
end

-- the middle of one of the panel's buttons on the screen (by its label): for a check that clicks it as a player does
function ButtonAt(label)
    local b = buttons[label]
    if not b then return false end
    return b.Left() + b.Width() / 2, b.Top() + b.Height() / 2
end

-- called with the game's interface; it all goes when the interface goes
function Watch()
    if watching then return end
    watching, alive = true, true
    view = import('/lua/ui/game/worldview.lua').viewLeft
    gamemain.AddOnUIDestroyedFunction(function()
        alive = false
        watching = false
        Destroy()
    end)
    ForkThread(function()
        -- the rings follow the world every frame; the areas and the counts are read again every twelfth frame (this
        -- Lua has no remainder operator)
        local frame = 12
        while alive do
            local ours = Shown()
            if ours and ours.players[GetFocusArmy()] then
                if not panel then Create() end
                if frame >= 12 then
                    frame = 0
                    Refresh()
                end
                for _, ring in rings do RingPlace(ring) end
            end
            frame = frame + 1
            WaitFrames(1)
        end
    end)
end
