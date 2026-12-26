-- AI Commander Mode (github.com/axisrow/ai-commander): the engine reports here every order the player issues,
-- whichever way it was given (a right click, a command mode, a key). The units are told to the simulation, which
-- keeps its own AI off them until the player's order is done. Only while an AI plays for this player.
local Areas = import('/mods/ai-commander/lua/areas.lua')
local OldOnCommandIssued = OnCommandIssued
function OnCommandIssued(data)
    if Areas.Playing() then
        local ids = {}
        for _, u in data.Units or {} do table.insert(ids, u:GetEntityId()) end
        SimCallback({Func = 'AICommanderOrdered', Args = {units = ids}})
    end
    if OldOnCommandIssued then return OldOnCommandIssued(data) end
end
