-- AI Commander Mode (github.com/axisrow/ai-commander): Ctrl-G for "attack an area" and Ctrl-J for "defend an area" in
-- every key map where the key is free, as the program does for its own keys. A key that is bound stays with its
-- action (the game's Ctrl-A and Ctrl-D, select air and select land, are left alone).
do
    local own = {{key = 'Ctrl-G', action = 'ai_commander_attack'}, {key = 'Ctrl-J', action = 'ai_commander_defend'}}
    local function AddOwn(map)
        for _, k in own do
            if map and not IsActionInMap(k.action, map) and not IsKeyInMap(k.key, map) then
                map[k.key] = k.action
            end
        end
        return map
    end
    local GameGetDefaultKeyMap = GetDefaultKeyMap
    function GetDefaultKeyMap()
        return AddOwn(GameGetDefaultKeyMap())
    end
    local GameGetUserKeyMap = GetUserKeyMap
    function GetUserKeyMap()
        return AddOwn(GameGetUserKeyMap())
    end
end
