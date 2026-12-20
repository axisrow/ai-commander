-- AI Commander Mode, the interface's part (github.com/axisrow/ai-commander, ai-commander/lua/areas.lua): the two
-- order modes. Ctrl-G starts "attack an area", Ctrl+J "defend an area". In a mode a left click on the ground marks
-- an area for the simulation, the game's own ping flashes there, and the mode stays on for the next area; the key
-- again or Esc ends it. The rings and the panel are in lua/panel.lua.
local CommandMode = import('/lua/ui/game/commandmode.lua')

local mode = false   -- 'attack' | 'defend' while an order mode is on

local function Start(kind)
    mode = kind
    -- the game's ping mode ends by handing on what it was started with: area tells the end that the click is the mod's
    CommandMode.StartCommandMode('ping', {area = kind, pingLocation = true, pingtype = kind == 'attack' and 'attack' or 'alert'})
end

local function OnEnd(name, data)
    if not mode or name ~= 'ping' or not data or data.area ~= mode then return end
    local kind = mode
    if data.isCancel then
        mode = false
        return
    end
    local p = GetMouseWorldPos()
    if p then
        SimCallback({Func = 'AICommanderArea', Args = {kind = kind, position = {p[1], p[2], p[3]}}})
    end
    ForkThread(function()
        WaitFrames(1)
        Start(kind)
    end)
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
