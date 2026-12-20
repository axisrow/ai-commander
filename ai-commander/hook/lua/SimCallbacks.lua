-- AI Commander Mode (github.com/axisrow/ai-commander): what the interface sends reaches the simulation here. A
-- callback that is not called is not read: with the mod switched off in the mods manager none of this runs.
local State = import('/mods/ai-commander/lua/state.lua')

-- the units the player has just ordered
Callbacks.AICommanderOrdered = function(data)
    State.PlayerOrdered(data.units)
end

-- an area to attack or to defend, pointed at on the ground
Callbacks.AICommanderArea = function(data)
    local army = GetCurrentCommandSourceArmy()
    if army and data and data.kind and data.position then
        State.AddArea(army, data.kind, data.position)
    end
end

-- all areas of a kind taken back
Callbacks.AICommanderClear = function(data)
    local army = GetCurrentCommandSourceArmy()
    if army and data and data.kind then
        State.ClearAreas(army, data.kind)
    end
end
