-- AI Commander Mode (github.com/axisrow/ai-commander, tests/): the first order, from the key to the Commander standing
-- at the point. The mod is switched on in the mods manager and a skirmish is launched from the lobby, as FA Remastered's
-- own ui/tests/uimod.lua launches one; in the game the key and the click are the engine's own input events.
--   on  (the default, -- /mode on): the mod on. The order works end to end; the game is saved (CommanderTest); the mod is
--            switched off in the manager and that save is loaded from the main menu: the Commander where it was saved.
--   off (-- /mode off): the mod off with its folder on disk: the key and the click do nothing.
--   with -- /picture 1 on a run with the mod on and --screenshot <file>: the program ends with the order mode on, and
--            the picture shows the line of the mode.
-- The program must see the mod's folder: --mods-folder <this repository> (the mod lies in ai-commander/ of it; the
-- program mounts a folder of its own only by a name of its own). From the source tree of a build of FA Remastered:
--   moho64ui --init <init.lua> --own ui/data --mods-folder <this repository> --prefs <a copy> --stage frontend
--            --size 1920x1080 --quiet --no-world --lua <this repository>/tests/ai_commander.lua
--            --game-lua <this repository>/tests/ai_commander.lua --lua-again --frames 60000 --log out.log -- /mode on
-- Every check logs "TEST ok ..." or "TEST FAIL ..."; the last line is "TEST done: <n> failed".
local kUid = "1717b0ea-875c-4526-a7b9-675ec6dae717"
local kAction = "ai_commander_order"
local kCommand = 'UI_Lua import("/mods/ai-commander/lua/order.lua").Toggle()'
local kMod = "/mods/ai-commander/lua/order.lua"
local kData = "ai_commander_test"
local failed = 0

local function check(what, got, want)
    if got == want then
        LOG("TEST ok   " .. what)
    else
        failed = failed + 1
        LOG("TEST FAIL " .. what .. ": got " .. tostring(got) .. ", want " .. tostring(want))
    end
end

local function Arg(name) return (GetCommandLineArg(name, 1) or {})[1] end
local mode = Arg("/mode") or "on"

local function Finish()
    LOG("TEST done: " .. failed .. " failed")
    ExitApplication()
end

local function WaitFor(cond, frames)
    for i = 1, frames do
        if cond() then return true end
        WaitFrames(1)
    end
    return cond() and true or false
end

local function has(list, uid)
    for _, m in list or {} do
        if type(m) == 'table' and m.uid == uid then return true end
    end
    return false
end

local function File(name)
    return GetSpecialFilePath(import('/lua/user/prefs.lua').GetCurrentProfile().Name, name, "SaveGame")
end

local function Key()
    moho64ui_Key("g", "Ctrl")
end

local function Text(what)
    return tostring(what)
end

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

if rawget(_G, "SessionIsActive") and SessionIsActive() then
    -- a game: launched from the lobby, or loaded from the main menu (the engine's flag)
    local loaded = rawget(_G, "moho64ui_loadedGame") and true or false
    ForkThread(function()
        WaitSeconds(3)
        failed = (GetFrontEndData(kData) or {}).failed or 0
        local CommandMode = import("/lua/ui/game/commandmode.lua")
        local function NoEdgeScroll()
            ConExecute("ui_ScreenEdgeScrollView 0")
            ConExecute("ui_ArrowKeysScrollView 0")
        end
        -- the player's Commander, selected by category (the engine has no GetFocusArmyUnits); nil when there is none
        local function Commander()
            for i = 1, 600 do
                UISelectionByCategory("COMMAND", false, false, false, false)
                local u = (GetSelectedUnits() or {})[1]
                if u and not u:IsDead() then return u end
                WaitFrames(1)
            end
        end
        local function head(u) return (u and u:GetCommandQueue() or {})[1] end
        local function near(p, q, within)
            return p ~= nil and q ~= nil and math.abs(p[1] - q[1]) <= within and math.abs(p[3] - q[3]) <= within
        end

        if loaded then
            -- (on) the save made with the mod on, loaded with the mod switched off
            local want = (GetFrontEndData(kData) or {}).position
            local acu = Commander()
            check("the loaded game has the player's Commander", acu ~= nil, true)
            check("the Commander is where the game was saved", acu and near(acu:GetPosition(), want, 1), true)
            check("and nothing is queued for it, as it was saved", head(acu), nil)
            LOG("TEST note: ai_commander: the loaded game's active mods hold the mod: " .. Text(has(__active_mods, kUid)))
            NoEdgeScroll()
            Key()
            WaitFrames(5)
            LOG("TEST note: ai_commander: Ctrl-G in the loaded game turns a command mode on: " .. Text(CommandMode.InCommandMode()))
            return Finish()
        end

        local gamemain = import("/lua/ui/game/gamemain.lua")
        WaitFor(function() return not gamemain.gameUIHidden end, 6000)
        NoEdgeScroll()
        local acu = Commander()
        if not acu then
            LOG("TEST FAIL the game has no Commander of the player's")
            return Finish()
        end
        -- the game's opening selects the Commander by itself: let the opening end first, then nothing is selected, as
        -- when a player has clicked the ground empty
        WaitFor(function() return GameTick() >= 150 end, 6000)
        SelectUnits(nil)
        WaitFrames(2)
        local view = import("/lua/ui/game/worldview.lua").viewLeft
        local p0 = acu:GetPosition()
        -- eight points 40 units round the Commander, and the camera over them all, near enough that each lies inside the
        -- picture
        local ways = {}
        for i = 0, 7 do
            local a = i * math.pi / 4
            ways[i + 1] = { p0[1] + 40 * math.cos(a), p0[2], p0[3] + 40 * math.sin(a) }
        end
        local inside = false
        for _, zoom in {90, 130, 200, 260} do
            GetCamera("WorldCamera"):SnapTo({p0[1], p0[2], p0[3]}, nil, zoom)
            WaitSeconds(0.4)
            inside = true
            for _, p in ways do
                local q = view:Project(p)
                if not (q.x > view.Left() + 40 and q.x < view.Right() - 40 and q.y > view.Top() + 60 and q.y < view.Bottom() - 220) then
                    inside = false
                end
            end
            if inside then break end
        end
        -- the point of the order: the way whose ground is nearest the Commander's own height (its plateau), read back from
        -- under the mouse, as the click will name it
        local function Hover(p)
            local q = view:Project(p)
            moho64ui_MouseMove(q.x, q.y)
            WaitFrames(4)
            return q, GetMouseWorldPos()
        end
        local target, best = nil, nil
        for _, p in ways do
            local _, m = Hover(p)
            if m[1] == m[1] and (not best or math.abs(m[2] - p0[2]) < best) then
                best = math.abs(m[2] - p0[2])
                target = { m[1], m[2], m[3] }
            end
        end
        local s = view:Project(target)
        LOG(string.format("TEST note: ai_commander: the Commander at %.1f %.1f %.1f, the point of the order %.1f %.1f %.1f (%.1f higher or lower), zoom inside %s",
            p0[1], p0[2], p0[3], target[1], target[2], target[3], best, Text(inside)))

        if mode == "off" then
            -- A. the mod off with its folder on disk: ordinary play
            check("the mod is no active mod of the interface", has(__active_mods, kUid), false)
            check("its key action is not among the key map's actions", import("/lua/keymap/keymapper.lua").GetKeyActions()[kAction], nil)
            check("Ctrl-G is bound to nothing of the mod", moho64ui_KeyMapAction("Ctrl-G") == kCommand, false)
            Key()
            WaitFrames(5)
            check("the key turns no command mode on", CommandMode.InCommandMode(), false)
            moho64ui_MouseButton("Left", true, s.x, s.y)
            moho64ui_MouseButton("Left", false, s.x, s.y)
            WaitSeconds(3)
            check("the click orders the Commander nothing", head(acu), nil)
            check("the Commander stands where it stood", near(acu:GetPosition(), p0, 0.1), true)
            return Finish()
        end

        -- B. the mod on
        local order = import(kMod)
        check("B1 the mod is among the interface's active mods", has(__active_mods, kUid), true)
        check("B1 its key action is among the key map's actions", import("/lua/keymap/keymapper.lua").GetKeyActions()[kAction] ~= nil, true)
        check("B1 Ctrl-G is bound to it", moho64ui_KeyMapAction("Ctrl-G"), kCommand)
        check("B2 no order mode before the key", order.IsOn() or CommandMode.InCommandMode(), false)
        check("B2 nothing is selected", table.getn(GetSelectedUnits() or {}), 0)
        Key()
        WaitFrames(5)
        check("B2 the key turns the order mode on", order.IsOn(), true)
        check("B2 the game's command mode is on in it", CommandMode.InCommandMode(), true)
        local banner = order.Banner()
        check("B2 the line of the mode is on the screen", banner ~= false and not banner:IsHidden(), true)
        -- (a control alone proves nothing: the first line of the mod was a text without a text and a font, four pixels of
        -- nothing that was not hidden; its width says that the words are there)
        check("B2 the line has the width of its words", banner and banner.Width() > 300, true)
        if Arg("/picture") then return Finish() end
        -- the click: a real one on the ground at the point of the order
        moho64ui_MouseMove(s.x, s.y)
        WaitFrames(4)
        moho64ui_MouseButton("Left", true, s.x, s.y)
        moho64ui_MouseButton("Left", false, s.x, s.y)
        local queued = WaitFor(function() return head(acu) end, 60)
        local h = head(acu) or {}
        check("B3 the click queues one order for the Commander within a second", queued and true or false, true)
        check("B3 it is a move to the point that was clicked", string.lower(h.type or 'none'), "move")
        check("B3 its place is the point that was clicked", near(h.position, target, 2), true)
        check("B3 the Commander was not selected for it", table.getn(GetSelectedUnits() or {}), 0)
        local tick = GameTick()
        local arrived = WaitFor(function()
            return acu:IsIdle() and near(acu:GetPosition(), target, 3)
        end, 3600)
        check("B4 the Commander comes to within 3 units of the point and is idle", arrived, true)
        LOG("TEST note: ai_commander: the Commander needed " .. (GameTick() - tick) .. " ticks for its " .. Text(inside) .. " zoom walk")
        local p1 = acu:GetPosition()
        -- the mode stays on after the click; the key ends it; a click after that orders nothing
        check("B5 the mode is still on after the click", order.IsOn(), true)
        Key()
        WaitFrames(5)
        check("B5 the key again turns it off", order.IsOn() or CommandMode.InCommandMode(), false)
        local gone = order.Banner()
        check("B5 the line of the mode is gone", gone == false or gone:IsHidden(), true)
        moho64ui_MouseButton("Left", true, s.x, s.y)
        moho64ui_MouseButton("Left", false, s.x, s.y)
        WaitSeconds(3)
        check("B5 a click after that orders the Commander nothing", head(acu), nil)
        check("B5 the Commander stands where it stopped", near(acu:GetPosition(), p1, 0.1), true)

        -- D. a save made with the mod on; the mod is switched off in the front end, and the save is loaded there
        local said = false
        InternalSaveGame(File("CommanderTest"), "CommanderTest", function(worked, text) said = tostring(worked) .. " " .. tostring(text) end)
        if not WaitFor(function() return said ~= false end, 2000) then said = "no answer" end
        LOG("TEST note: ai_commander: InternalSaveGame answered: " .. said)
        check("D1 the game is saved with the mod on", string.find(said, "^true") ~= nil, true)
        if string.find(said, "^true") ~= nil then
            local p = acu:GetPosition()
            SetFrontEndData(kData, {failed = failed, position = {p[1], p[2], p[3]}})
            ExitGame()
            WaitSeconds(60)
        end
        LOG("TEST FAIL the front end was not reached after the game")
        Finish()
    end)
    return
end

-- the front end: the main menu, or back from the game that was saved
ForkThread(function()
    WaitSeconds(3)
    local saved = GetFrontEndData(kData)
    if saved and saved.position then
        -- (on) back from the saved game: the mod off in the manager, the save loaded from the main menu
        failed = saved.failed or 0
        local Mods = import("/lua/mods.lua")
        Mods.SetSelectedMods({})
        check("D1 the mod is switched off in the manager", has(Mods.GetGameMods(), kUid), false)
        local ok, code, text = LoadSavedGame(File("CommanderTest"))
        check("D1 the save made with the mod on loads with the mod off", ok and true or tostring(code) .. " " .. tostring(text), true)
        if not ok then return Finish() end
        WaitSeconds(90)
        LOG("TEST FAIL the main menu was not left for the loaded game")
        return Finish()
    end

    local Mods = import("/lua/mods.lua")
    local all = Mods.AllMods()
    check("the mod is found (its folder is on disk)", all[kUid] ~= nil, true)
    check("it is a mod of the simulation and the interface", all[kUid] and all[kUid].ui_only, false)
    if mode == "off" then
        Mods.SetSelectedMods({})
        check("left off: not among the game mods", has(Mods.GetGameMods(), kUid), false)
        check("left off: its key action is not among the key map's actions", import("/lua/keymap/keymapper.lua").GetKeyActions()[kAction], nil)
    else
        local selected = Mods.GetSelectedMods() or {}
        selected[kUid] = true
        Mods.SetSelectedMods(selected)
        check("switched on: among the game mods", has(Mods.GetGameMods(), kUid), true)
    end

    -- the main menu's Skirmish (its first-time question answered before), the lobby, Launch Game
    import("/lua/user/prefs.lua").SetToCurrentProfile("MenuTutorialPrompt", true)
    import("/lua/ui/menus/main.lua").ButtonSkirmish()
    WaitSeconds(4)
    local lobby = import("/lua/ui/lobby/lobby.lua")
    local GUI = upvalue(lobby.SetRuleTitleText, 'GUI')
    check("the lobby is up", type(GUI) == 'table' and GUI.launchGameButton ~= nil, true)
    local changelog = import("/lua/ui/lobby/changelog/changelogdialog.lua")
    if changelog.IsOpen() then changelog.CloseChangelogDialog() WaitFrames(3) end
    if mode == "off" then
        check("still off in the lobby", has(Mods.GetGameMods(), kUid), false)
    else
        check("still on in the lobby", has(Mods.GetGameMods(), kUid), true)
    end
    SetFrontEndData(kData, {failed = failed, launched = true})
    if GUI and GUI.launchGameButton then clickOn(GUI.launchGameButton) end
    WaitSeconds(60)
    LOG("TEST FAIL Launch Game did not start the game")
    Finish()
end)
