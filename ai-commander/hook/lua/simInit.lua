-- AI Commander Mode (github.com/axisrow/ai-commander): when the lobby chose an AI to play for the players, the brain
-- of a human army is given that AI's class and started as the game starts an AI army's. The rest is in
-- ai-commander/lua/state.lua of the mod. With the option off nothing happens here.
local OldOnCreateArmyBrain = OnCreateArmyBrain
OnCreateArmyBrain = function(index, brain, name, nickname)
    local given = nil
    local plain = brain.OnCreateHuman
    brain.OnCreateHuman = function(self, planName)
        given = planName
        if plain then return plain(self, planName) end
    end
    OldOnCreateArmyBrain(index, brain, name, nickname)
    brain.OnCreateHuman = nil
    import('/mods/ai-commander/lua/state.lua').OnBrainCreated(brain, name, given)
end
