-- AI Commander Mode, the interface's part (github.com/axisrow/ai-commander, ai-commander/lua/areas.lua): the two
-- order modes. Ctrl-G starts "attack an area", Ctrl+J "defend an area". In a mode a left click on the ground marks an
-- area for the simulation and the game's own ping flashes there; the mode ends with the click, or stays on for the
-- next area while Shift is held, as a build queue does. A right click, a changed selection, the key again or Esc end
-- it without a mark. The rings and the panel are in lua/panel.lua.
local CommandMode = import('/lua/ui/game/commandmode.lua')

local mode = false   -- 'attack' | 'defend' while an order mode is on
local pressed = false   -- a world view heard a left press in this frame
local viewsHooked = false

-- The engine ends the game's ping mode at a right click and at a changed selection as at a left press, never
-- cancelled, and the game's own ping mode pings then too. For the mod only the press is a mark, so the views are
-- asked what they heard (as the game's own worldview.lua wraps their HandleEvent).
local function HearPresses()
    if viewsHooked then return end
    viewsHooked = true
    for _, v in import('/lua/ui/game/worldview.lua').GetWorldViews() do
        local old = v.HandleEvent
        v.HandleEvent = function(self, event)
            if mode and event.Type == 'ButtonPress' and event.Modifiers.Left then
                pressed = true
                ForkThread(function()
                    WaitFrames(1)
                    pressed = false
                end)
            end
            if old then return old(self, event) end
            return false
        end
    end
end

local function Start(kind)
    mode = kind
    HearPresses()
    -- the game's ping mode ends by handing on what it was started with: area tells the end that the click is the mod's
    CommandMode.StartCommandMode('ping', {area = kind, pingLocation = true, pingtype = kind == 'attack' and 'attack' or 'alert'})
end

local function OnEnd(name, data)
    if not mode or name ~= 'ping' or not data or data.area ~= mode then return end
    local kind = mode
    mode = false
    if data.isCancel or not pressed then return end
    local p = GetMouseWorldPos()
    if p then
        SimCallback({Func = 'AICommanderArea', Args = {kind = kind, position = {p[1], p[2], p[3]}}})
        if IsKeyDown('Shift') then
            ForkThread(function()
                WaitFrames(1)
                Start(kind)
            end)
        end
    end
end
CommandMode.AddEndBehavior(OnEnd)

function IsOn()
    return mode
end

local playing = false   -- seen once that an AI plays for this player: kept, for Sync is a message of one beat

-- does an AI play for this player? Once seen, it is so until the interface goes
function Playing()
    local sync = rawget(_G, 'Sync')
    local ours = sync and sync.AICommander or nil
    if ours and ours.players[GetFocusArmy()] then playing = true end
    return playing
end

-- the key of a mode turns it on, or off when it is on; nothing comes of it while no AI plays for this player
function Toggle(kind)
    if not Playing() then return end
    if mode == kind then
        mode = false
        if CommandMode.InCommandMode() then CommandMode.EndCommandMode(true) end
    else
        Start(kind)
    end
end
