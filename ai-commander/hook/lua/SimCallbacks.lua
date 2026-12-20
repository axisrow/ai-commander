-- AI Commander Mode (github.com/axisrow/ai-commander), the simulation's part: one order of the interface moves the
-- Commander of the army that asked to the point. The interface's order mode is lua/order.lua of the mod.
Callbacks.AICommanderOrder = function(data, units)
    local army = GetCurrentCommandSourceArmy()
    local brain = army and ArmyBrains[army]
    if not brain or not data or not data.Position then return end
    local commanders = brain:GetListOfUnits(categories.COMMAND, false, true)
    if table.getn(commanders) == 0 then return end
    IssueMove(commanders, Vector(data.Position[1], data.Position[2], data.Position[3]))
end
