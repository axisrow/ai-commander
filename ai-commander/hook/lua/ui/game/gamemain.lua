-- AI Commander Mode (github.com/axisrow/ai-commander): the mod's panel and rings are made with the game's interface
-- and go with it. Not in a replay. An error of the mod's own files is kept from the game's interface: it is logged
-- by the import, and the game goes on without the panel.
local OldCreateUI = CreateUI
CreateUI = function(isReplay)
    OldCreateUI(isReplay)
    if not isReplay then
        local ok, err = pcall(function() import('/mods/ai-commander/lua/panel.lua').Watch() end)
        if not ok then WARN('AI Commander: the panel could not be made: ' .. tostring(err)) end
    end
end
