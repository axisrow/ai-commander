-- AI Commander Mode (github.com/axisrow/ai-commander): what the interface sends reaches the simulation here. A
-- callback that is not called is not read: with the mod switched off in the mods manager none of this runs.
local State = import('/mods/ai-commander/lua/state.lua')

-- the units the player has just ordered
Callbacks.AICommanderOrdered = function(data)
    if type(data) == 'table' then State.PlayerOrdered(data.units) end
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

-- The game carries some orders of the player's out by its own callbacks, which order the units through the simulation's
-- order functions: inside them the orders are the player's, and the locks stand aside. (Read in the game's SimCallbacks
-- after the sixth play in a window, 2026-12-21: a locked unit would have kept a dummy order where the callback's own
-- was refused.) A callback of this list that a later game does not have is left out.
for _, name in {'PersistFerry', 'ClearCommands', 'Rebuild', 'ValidateAssist', 'AttackMove',
    'SelectHighestEngineerAndAssist', 'CopyOrders', 'DistributeOrders', 'LoadIntoTransports'} do
    local old = rawget(Callbacks, name)
    if type(old) == 'function' then
        Callbacks[name] = function(a, b, c)
            State.Mine(function() old(a, b, c) end)
        end
    end
end
