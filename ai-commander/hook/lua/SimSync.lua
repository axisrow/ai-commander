-- AI Commander Mode (github.com/axisrow/ai-commander): what the mod shows the interface is put back into Sync as soon
-- as the game empties it, so that every beat carries it. Sync is a message of one beat: ResetSyncTable is the game's
-- own, called by the engine after each one.
local OldResetSyncTable = ResetSyncTable
ResetSyncTable = function()
    OldResetSyncTable()
    local shown = import('/mods/ai-commander/lua/state.lua').shown
    if shown then Sync.AICommander = shown end
end
