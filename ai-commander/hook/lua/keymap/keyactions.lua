-- AI Commander Mode (github.com/axisrow/ai-commander): the order mode's key. Ctrl-G comes with the mod where that key
-- is free (keymapper.lua beside); the key binding screen binds any other key. G alone is the game's Spread Attack in
-- its three key maps and is left to it. On a Mac Cmd-G is the same key: FA Remastered takes Cmd as the game's Ctrl.
keyActions['ai_commander_order'] = {
    action = 'UI_Lua import("/mods/ai-commander/lua/order.lua").Toggle()',
    category = 'ui',
}
