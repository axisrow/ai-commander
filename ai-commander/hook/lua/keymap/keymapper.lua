-- AI Commander Mode (github.com/axisrow/ai-commander): Ctrl-G for the order mode in every key map where that key is free, as the
-- program does for its own keys. A key that is bound stays with its action, and the key binding screen binds this one.
do
    local key, action = 'Ctrl-G', 'ai_commander_order'
    local function AddOwn(map)
        if map and not IsActionInMap(action, map) and not IsKeyInMap(key, map) then
            map[key] = action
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
