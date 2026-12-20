-- AI Commander: an AI plays the player's army. Without a window, on a program of FA Remastered that sees the mod's
-- folder. The skirmish is launched from the lobby with the mod's option set, as a player launches one; nothing is
-- ordered by hand in it.
--   moho64ui --init <init.lua> --own ui/data --mods-folder <this repository> --prefs <a copy> --stage frontend
--            --size 1920x1080 --quiet --no-world --lua <this repository>/tests/ai_plays.lua
--            --game-lua <this repository>/tests/ai_plays.lua --lua-again --frames 60000 --log out.log -- /ai rush
--   /ai <key> (rush by default): the AI the lobby chose. /ai off: the control, no AI plays.
-- Every check logs "TEST ok ..." or "TEST FAIL ..."; the last line is "TEST done: <n> failed".
local failed = 0

local function check(what, got, want)
    if got == want then
        LOG("TEST ok   " .. what)
    else
        failed = failed + 1
        LOG("TEST FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

local function Finish()
    LOG("TEST done: " .. failed .. " failed")
    ExitApplication()
end

local function Arg(name) return (GetCommandLineArg(name, 1) or {})[1] end

-- the lobby keeps its controls in locals of its module: read through a function using them
local function upvalue(fn, name)
    for i = 1, 200 do
        local n, v = debug.getupvalue(fn, i)
        if not n then break end
        if n == name then return v end
    end
end

local function clickOn(control)
    local x, y = control.Left() + control.Width() / 2, control.Top() + control.Height() / 2
    moho64ui_MouseMove(x, y)
    WaitFrames(3)
    moho64ui_MouseButton("Left", true, x, y)
    WaitFrames(2)
    moho64ui_MouseButton("Left", false, x, y)
    WaitFrames(3)
end

local function Selected(category)
    SelectUnits(nil)
    UISelectionByCategory(category, false, false, false, false)
    WaitFrames(3)
    return GetSelectedUnits() or {}
end

if rawget(_G, "SessionIsActive") and SessionIsActive() then
    ForkThread(function()
        WaitSeconds(3)
        local key = Arg("/ai") or "rush"
        -- /ai default: the lobby's option is left as it is, and the AI is the one the mod starts with
        local want = key == "default" and "adaptive" or key
        local sync = rawget(_G, "Sync")
        local ours = sync and sync.AICommander or nil
        local played = ours and ours.players[GetFocusArmy()] or nil
        if key == "off" then
            check("with the option off no AI plays for the player", played, nil)
            check("with the option off the mod tells the interface nothing", ours, nil)
        else
            check("the player's army is played by the AI the lobby chose", played, want)
        end
        local sawOrder, orderTick, headTypes, structures = false, nil, {}, 0
        local limit = key == "off" and 650 or 1350
        while GameTick() < limit do
            local acu = Selected("COMMAND")[1]
            if acu then
                local queue = acu:GetCommandQueue() or {}
                if table.getn(queue) > 0 then
                    sawOrder = true
                    orderTick = orderTick or GameTick()
                    headTypes[string.lower(tostring(queue[1].type))] = true
                end
            end
            structures = table.getn(Selected("STRUCTURE"))
            WaitSeconds(5)
        end
        local kinds = ""
        for k, _ in headTypes do kinds = kinds .. k .. " " end
        LOG("TEST note: the Commander was first seen with an order at tick " .. tostring(orderTick)
            .. ", its first orders: " .. kinds .. "; buildings at the end: " .. structures)
        if key == "off" then
            check("with the option off nobody ordered the Commander in 65 s", sawOrder, false)
            check("with the option off there is no building after 65 s", structures, 0)
        else
            check("in 130 s an order came to the Commander that nobody gave by hand", sawOrder, true)
            check("in 130 s a building was made that nobody ordered by hand", structures > 0, true)
        end
        Finish()
    end)
    return
end

ForkThread(function()
    WaitSeconds(3)
    local key = Arg("/ai") or "rush"
    local Mods = import("/lua/mods.lua")
    local selected = Mods.GetSelectedMods() or {}
    selected["1717b0ea-875c-4526-a7b9-675ec6dae717"] = true
    Mods.SetSelectedMods(selected)
    import("/lua/user/prefs.lua").SetToCurrentProfile("MenuTutorialPrompt", true)
    import("/lua/ui/menus/main.lua").ButtonSkirmish()
    WaitSeconds(4)
    local lobby = import("/lua/ui/lobby/lobby.lua")
    -- the mod's option, as the host sets it in the lobby (the lobby must be up for it); /ai default leaves it
    if key ~= "default" then
        lobby.SetGameOptions({AICommanderAI = key}, true)
    end
    local GUI = upvalue(lobby.SetRuleTitleText, 'GUI')
    local changelog = import("/lua/ui/lobby/changelog/changelogdialog.lua")
    if changelog.IsOpen() then changelog.CloseChangelogDialog() WaitFrames(3) end
    if GUI and GUI.launchGameButton then clickOn(GUI.launchGameButton) end
    WaitSeconds(120)
    LOG("TEST FAIL Launch Game did not start the game")
    Finish()
end)
