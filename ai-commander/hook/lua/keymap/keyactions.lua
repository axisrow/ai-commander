-- AI Commander Mode (github.com/axisrow/ai-commander): the two keys of the order modes. Each comes with the mod
-- where that key is free (hook/lua/keymap/keymapper.lua beside); the key binding screen binds any other.
keyActions['ai_commander_attack'] = {
    action = 'UI_Lua import("/mods/ai-commander/lua/areas.lua").Toggle("attack")',
    category = 'ui',
}

keyActions['ai_commander_defend'] = {
    action = 'UI_Lua import("/mods/ai-commander/lua/areas.lua").Toggle("defend")',
    category = 'ui',
}
