-- AI Commander Mode, the interface's part (github.com/axisrow/ai-commander, ai-commander/lua/panel.lua): the rings
-- of the areas on the ground and the panel with the buttons and the counts. Shown only while an AI plays for this
-- player. A thread moves the rings with the world every frame: the engine of FA Remastered has no circle to draw on
-- the ground itself, so a ring is twenty small squares.
local UIUtil = import('/lua/ui/uiutil.lua')
local Group = import('/lua/maui/group.lua').Group
local Text = import('/lua/maui/text.lua').Text
local Bitmap = import('/lua/maui/bitmap.lua').Bitmap
local gamemain = import('/lua/ui/game/gamemain.lua')
local view = import('/lua/ui/game/worldview.lua').viewLeft
local Areas = import('/mods/ai-commander/lua/areas.lua')

local colours = {attack = 'FF4030', defend = '30A0FF'}
local words = {attack = 'ATTACK', defend = 'DEFEND'}
local dots = 20

local panel, counts = false, false
local rings = {}          -- an area's id -> {area = the area as last shown, dots = {controls}, label}
local watching, alive = false, false

local function Shown()
    local sync = rawget(_G, 'Sync')
    return sync and sync.AICommander or nil
end

local function RingDestroy(ring)
    for _, dot in ring.dots do dot:Destroy() end
    ring.label:Destroy()
end

local function RingCreate(area)
    local frame = GetFrame(0)
    local ring = {area = area, dots = {}}
    for i = 1, dots do
        local dot = Bitmap(frame)
        dot:SetSolidColor(colours[area.kind])
        dot.Width:Set(3)
        dot.Height:Set(3)
        dot:DisableHitTest()
        ring.dots[i] = dot
    end
    ring.label = Text(frame)
    ring.label:SetText(words[area.kind])
    ring.label:SetFont(UIUtil.bodyFont, 12)
    ring.label:DisableHitTest()
    return ring
end

-- a ring where its area is on the screen now; never smaller than six pixels, so that it is seen from far up
local function RingPlace(ring)
    local area = ring.area
    local centre = view:Project({area.x, area.y, area.z})
    local edge = view:Project({area.x + area.r, area.y, area.z})
    local dx, dy = edge.x - centre.x, edge.y - centre.y
    local radius = math.sqrt(dx * dx + dy * dy)
    if radius < 6 then radius = 6 end
    for i, dot in ring.dots do
        local a = (i - 1) * 2 * math.pi / dots
        dot.Left:Set(centre.x + radius * math.cos(a) - 1)
        dot.Top:Set(centre.y + radius * math.sin(a) - 1)
    end
    ring.label.Left:Set(centre.x - ring.label.Width() / 2)
    ring.label.Top:Set(centre.y + 5)
end

local function Button(parent, label, x, onClick)
    local b = UIUtil.CreateButtonStd(parent, '/BUTTON/medium/', label, 11, 0, 0)
    b.Left:Set(x)
    b.Top:Set(0)
    b.OnClick = onClick
    return x + b.Width() + 4, b.Height()
end

local function Create()
    local frame = GetFrame(0)
    panel = Group(frame)
    local width, height = 0, 0
    width, height = Button(panel, 'Attack area', width, function() Areas.Toggle('attack') end)
    width, height = Button(panel, 'Defend area', width, function() Areas.Toggle('defend') end)
    width, height = Button(panel, 'Clear attack', width, function() SimCallback({Func = 'AICommanderClear', Args = {kind = 'attack'}}) end)
    width, height = Button(panel, 'Clear defend', width, function() SimCallback({Func = 'AICommanderClear', Args = {kind = 'defend'}}) end)
    panel.Left:Set(function() return frame.Left() + (frame.Width() - width) / 2 end)
    panel.Top:Set(function() return frame.Top() + 64 end)
    panel.Width:Set(width)
    panel.Height:Set(height + 18)
    counts = Text(panel)
    counts:SetFont(UIUtil.bodyFont, 12)
    counts.Left:Set(0)
    counts.Top:Set(height + 2)
end

local function Destroy()
    for _, ring in rings do RingDestroy(ring) end
    rings = {}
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
        text = 'Click on the ground: an area to ' .. words[on] .. '. The key again or Esc ends.   '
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

-- called with the game's interface; it all goes when the interface goes
function Watch()
    if watching then return end
    watching, alive = true, true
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
