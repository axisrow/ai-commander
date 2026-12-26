-- AI Commander: the areas (rules 2 and 3) and a direct order in spite of them (rule 4). Without a window, on a
-- program of FA Remastered that sees the mod's folder. The skirmish is launched from the lobby with the mod's options
-- set and with cheats on (ten tanks are made for the player as the engine's own checks make units); the areas are
-- marked by the engine's own key and click events, Shift held for the second one; the panel's own button is clicked as
-- a player clicks it. At the end the game is saved and loaded from the main menu: the AI, the defend area with its
-- units, its marker and its ring are to be back. With -- /picture 1 the check ends where the areas stand, for the
-- program's --screenshot.
--   moho64ui --init <init.lua> --own ui/data --mods-folder <this repository> --prefs <a copy> --stage frontend
--            --size 1920x1080 --quiet --no-world --lua <this repository>/tests/areas.lua
--            --game-lua <this repository>/tests/areas.lua --lua-again --frames 60000 --log out.log -- /ai rush
--   /ai <key> (rush by default). /ai off: the control, the keys do nothing and no area is marked.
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

local function near(p, q, within)
    return p ~= nil and q ~= nil and math.abs(p[1] - q[1]) <= within and math.abs(p[3] - q[3]) <= within
end

local function Shown()
    local sync = rawget(_G, "Sync")
    return sync and sync.AICommander or nil
end

local function List()
    local ours = Shown()
    return ours and ours.areas and ours.areas[GetFocusArmy()] or {}
end

local function Count(kind)
    local n, u = 0, 0
    for _, area in List() do
        if area.kind == kind then
            n = n + 1
            u = u + (area.units or 0)
        end
    end
    return n, u
end

local kData = "ai_commander_areas_test"   -- what the front end keeps between a game and its loading

local function File(name)
    return GetSpecialFilePath(import("/lua/user/prefs.lua").GetCurrentProfile().Name, name, "SaveGame")
end

local view

-- the ground under a point of the world given from the Commander: where a click there lands, and where it is clicked
local function Ground(p0, dx, dz)
    -- the view of the world is asked afresh: the one taken at the start of the game is not the one that names
    -- points of the world afterwards
    view = import("/lua/ui/game/worldview.lua").viewLeft
    local q = view:Project({p0[1] + dx, p0[2], p0[3] + dz})
    moho64ui_MouseMove(q.x, q.y)
    WaitFrames(4)
    local m = GetMouseWorldPos()
    return {m[1], m[2], m[3]}, q
end

local function Click(p0, dx, dz)
    local ground, q = Ground(p0, dx, dz)
    moho64ui_MouseButton("Left", true, q.x, q.y)
    moho64ui_MouseButton("Left", false, q.x, q.y)
    WaitFrames(10)
    return ground
end

local function Tanks()
    SelectUnits(nil)
    UISelectionByCategory("UEL0201", false, false, false, false)
    WaitFrames(3)
    return GetSelectedUnits() or {}
end

-- how many tanks stand within an area (a little wider: a patrol's turn lies on its edge)
local function Inside(area, wider)
    local n = 0
    for _, u in Tanks() do
        local p = u:GetPosition()
        local dx, dz = p[1] - area[1], p[3] - area[3]
        if dx * dx + dz * dz <= (20 + wider) * (20 + wider) then n = n + 1 end
    end
    return n
end

if rawget(_G, "SessionIsActive") and SessionIsActive() then
    ForkThread(function()
        WaitSeconds(3)
        -- /ai default: the lobby's option is left as it is, and the AI is the one the mod starts with
        local key = Arg("/ai") or "rush"
        local want = key == "default" and "adaptive" or key
        -- a loaded game: the AI, the defend area and its ring are to be back
        if rawget(_G, "moho64ui_loadedGame") then
            local saved = GetFrontEndData(kData) or {}
            failed = saved.failed or 0
            for i = 1, 600 do
                local ours = Shown()
                if GameTick() >= 10 and ours and ours.players[GetFocusArmy()] then break end
                WaitFrames(1)
            end
            WaitFrames(60)
            local ours = Shown()
            check("after the load an AI still plays for the player", ours and ours.players[GetFocusArmy()], want)
            local attackAreas = Count("attack")
            local defendAreas, defendUnits = Count("defend")
            check("after the load the defend area is back with its units",
                defendAreas .. " area, " .. defendUnits .. " units", "1 area, 3 units")
            check("after the load the attack areas are still taken back", attackAreas, 0)
            check("after the load the marker of the defend area is back", Shown().marks, 1)
            check("after the load the ring of the defend area is back on the ground",
                import("/mods/ai-commander/lua/panel.lua").Rings(), defendAreas)
            return Finish()
        end
        local CommandMode = import("/lua/ui/game/commandmode.lua")
        ConExecute("ui_ScreenEdgeScrollView 0")
        ConExecute("ui_ArrowKeysScrollView 0")
        view = import("/lua/ui/game/worldview.lua").viewLeft
        while GameTick() < 60 do WaitFrames(1) end
        SelectUnits(nil)
        UISelectionByCategory("COMMAND", false, false, false, false)
        WaitFrames(3)
        local acu = (GetSelectedUnits() or {})[1]
        check("the player's Commander is there", acu ~= nil, true)
        if not acu then return Finish() end
        local p0 = acu:GetPosition()
        -- the interface must be up and its view able to name a point of the world before the world can be pointed
        -- at; the game may run much faster than its seconds when nothing holds the program back, so frames are
        -- waited for, not seconds
        local home = {p0[1], p0[2], p0[3]}
        -- the game's opening takes a while, and the view of the world is asked afresh each frame: the one taken at
        -- the start of the game is not the one that names points of the world afterwards. The game may run much
        -- faster than its seconds, so frames are waited for, not seconds
        local q = nil
        for i = 1, 6000 do
            view = import("/lua/ui/game/worldview.lua").viewLeft
            q = view and view:Project(home)
            if GameTick() >= 60 and q and q.x > 1 and q.y > 1 and q.x < 1919 and q.y < 1079 then break end
            WaitFrames(1)
        end
        LOG("TEST note: the Commander's place on the screen " .. tostring(q and q.x) .. ", " .. tostring(q and q.y))
        -- the camera over the three areas and the place of the direct order: the first zoom at which the view
        -- names a screen point inside the picture for each of them
        local places = {{45, 0}, {0, 45}, {-45, 0}, {0, -45}}
        local zoomUsed = nil
        for _, zoom in {200, 260, 330, 400} do
            GetCamera("WorldCamera"):SnapTo(home, nil, zoom)
            WaitFrames(30)
            view = import("/lua/ui/game/worldview.lua").viewLeft
            local inside = true
            for _, d in places do
                local q = view:Project({p0[1] + d[1], p0[2], p0[3] + d[2]})
                if not (q and q.x > 40 and q.x < 1880 and q.y > 160 and q.y < 880) then
                    inside = false
                end
            end
            if inside then
                zoomUsed = zoom
                break
            end
        end
        LOG("TEST note: the camera at zoom " .. tostring(zoomUsed or 400))
        -- attack areas: Ctrl-G, a click: the area is marked and the mode ends; Ctrl-G again with Shift held: the mode
        -- stays on for the next area (read in a window on 2026-12-21: with the mode staying on after every click, a
        -- click meant for something else marked an area too)
        moho64ui_Key("g", "Ctrl")
        WaitFrames(10)
        if key == "off" then
            check("with the option off Ctrl-G turns no command mode on", CommandMode.InCommandMode(), false)
            moho64ui_Key("j", "Ctrl")
            WaitFrames(10)
            check("with the option off Ctrl-J turns no command mode on", CommandMode.InCommandMode(), false)
            check("with the option off no area is marked", table.getn(List()), 0)
            return Finish()
        end
        check("Ctrl-G turns the order mode on", CommandMode.InCommandMode(), true)
        local a1 = Click(p0, 45, 0)
        check("a click marks the area and ends the order mode", CommandMode.InCommandMode(), false)
        moho64ui_Key("g", "Ctrl")
        WaitFrames(10)
        moho64ui_Key(306, "Shift", "down")
        WaitSeconds(0.2)
        LOG("TEST note: Shift held for the next click: " .. tostring(IsKeyDown("Shift")))
        local a2 = Click(p0, 0, 45)
        check("with Shift held the mode stays on for the next area", CommandMode.InCommandMode(), true)
        moho64ui_Key(306, "", "up")
        WaitSeconds(0.2)
        moho64ui_Key("g", "Ctrl")
        WaitFrames(10)
        check("the key again ends the order mode", CommandMode.InCommandMode(), false)

        -- a defend area: Ctrl-J, a click: the area is marked and the mode ends
        moho64ui_Key("j", "Ctrl")
        WaitFrames(10)
        check("Ctrl-J turns the order mode on", CommandMode.InCommandMode(), true)
        local d1 = Click(p0, -45, 0)
        check("a click marks the defend area and ends the order mode", CommandMode.InCommandMode(), false)

        -- the engine ends the game's ping mode at a right click and at a changed selection as at a click, and its own
        -- ping mode pings then too; for the mod only the click is a mark
        moho64ui_Key("g", "Ctrl")
        WaitFrames(10)
        local ground, q = Ground(p0, 0, -45)
        moho64ui_MouseButton("Right", true, q.x, q.y)
        WaitFrames(2)
        moho64ui_MouseButton("Right", false, q.x, q.y)
        WaitFrames(10)
        check("a right click in the order mode marks nothing", Count("attack"), 2)
        check("a right click in the order mode ends it", CommandMode.InCommandMode(), false)
        moho64ui_Key("g", "Ctrl")
        WaitFrames(10)
        SelectUnits(nil)
        WaitFrames(10)
        check("a changed selection in the order mode marks nothing", Count("attack"), 2)
        check("a changed selection in the order mode ends it", CommandMode.InCommandMode(), false)
        WaitSeconds(2)
        check("two attack areas are marked", Count("attack"), 2)
        check("one defend area is marked", Count("defend"), 1)
        local radius
        for _, area in List() do radius = area.r end
        check("an area has the radius the lobby chose", radius, 20)
        check("each area has its marker on the ground, the game's own crosshair kept as long as the area", Shown().marks, 3)

        -- the panel: on the screen (a panel off it was passed by this check once), centred from left to right, under
        -- the bar at the top
        local Panel = import("/mods/ai-commander/lua/panel.lua")
        local screen = import("/lua/ui/game/gamemain.lua").GetGameParent()
        local left, top, width, height = Panel.PanelBox()
        check("the panel is made", left ~= false, true)
        if left ~= false then
            local onScreen = left >= screen.Left() and top >= screen.Top() and left + width <= screen.Left() + screen.Width()
                and top + height <= screen.Top() + screen.Height()
            check("the panel is on the screen, whole", onScreen, true)
            check("the panel is centred from left to right",
                math.abs((left + width / 2) - (screen.Left() + screen.Width() / 2)) <= 2, true)
            check("the panel is under the bar at the top", top >= 64, true)
            LOG("TEST note: the panel at " .. left .. ", " .. top .. ", " .. width .. " by " .. height .. "; the screen "
                .. screen.Width() .. " by " .. screen.Height())
        end
        local marked = ""
        for _, area in List() do marked = marked .. string.format(" %s(%.0f, %.0f)", area.kind, area.x - p0[1], area.z - p0[3]) end
        LOG("TEST note: the areas marked, from the Commander:" .. marked)

        -- ten tanks round the Commander, made once the areas are there so that the areas get their share of them
        -- before the AI forms its own groups of them
        for i = 1, 10 do
            local a = i * 2 * math.pi / 10
            SimCallback({Func = "CheatSpawnUnit", Args = {army = GetFocusArmy(), pos = {p0[1] + 8 * math.cos(a), p0[2], p0[3] + 8 * math.sin(a)},
                bpId = "uel0201", count = 1, yaw = 0}})
        end
        WaitSeconds(1)

        -- units are sent: three to each (the lobby's option for this check)
        local attackAreas, attackUnits, defendAreas, defendUnits = 0, 0, 0, 0
        local limit = GameTick() + 150
        while GameTick() < limit do
            attackAreas, attackUnits = Count("attack")
            defendAreas, defendUnits = Count("defend")
            if attackUnits == 6 and defendUnits == 3 then break end
            WaitSeconds(1)
        end
        LOG("TEST note: sent after " .. (150 - (limit - GameTick())) / 10 .. " s: " .. attackUnits .. " tanks to "
            .. attackAreas .. " attack areas, " .. defendUnits .. " to " .. defendAreas .. " defend areas")
        check("six tanks are sent to the two attack areas", attackUnits, 6)
        check("three tanks are sent to the defend area", defendUnits, 3)

        -- they come
        limit = GameTick() + 450
        while GameTick() < limit and (Inside(a1, 8) < 2 or Inside(a2, 8) < 2 or Inside(d1, 8) < 2) do WaitSeconds(2) end
        LOG("TEST note: tanks in the areas after " .. (450 - (limit - GameTick())) / 10 .. " s: " .. Inside(a1, 8) .. ", "
            .. Inside(a2, 8) .. " and " .. Inside(d1, 8))
        check("tanks reach the first attack area", Inside(a1, 8) >= 2, true)
        check("tanks reach the second attack area", Inside(a2, 8) >= 2, true)
        check("tanks reach the defend area", Inside(d1, 8) >= 2, true)

        -- /picture 1: the run ends here, and the program's --screenshot saves this moment (the areas, their rings and
        -- markers, the panel) as the game's own picture
        if Arg("/picture") then
            LOG("TEST note: the picture is taken here, with " .. import("/mods/ai-commander/lua/panel.lua").Rings()
                .. " rings on the ground")
            return Finish()
        end

        -- the player sends one of them away by hand: it goes, and no area takes it back
        local tank, best = nil, nil
        for _, u in Tanks() do
            local p = u:GetPosition()
            local dx, dz = p[1] - a1[1], p[3] - a1[3]
            local d = dx * dx + dz * dz
            if not best or d < best then tank, best = u, d end
        end
        check("a tank of the first attack area is found", tank ~= nil, true)
        if tank then
            SelectUnits({tank})
            WaitFrames(3)
            local target, q = Ground(p0, 0, -45)
            moho64ui_MouseButton("Right", true, q.x, q.y)
            moho64ui_MouseButton("Right", false, q.x, q.y)
            WaitSeconds(3)
            local h = (tank:GetCommandQueue() or {})[1]
            LOG("TEST note: 3 s after the player's order the tank's queue is " .. table.getn(tank:GetCommandQueue() or {})
                .. ", its head " .. (h and (tostring(h.type) .. " at " .. string.format("%.1f %.1f", h.position[1], h.position[3])) or "none")
                .. "; the target " .. string.format("%.1f %.1f", target[1], target[3]) .. "; tanks found "
                .. table.getn(Tanks()))
            local carries = table.getn(tank:GetCommandQueue() or {}) > 0 and string.lower(tostring(h.type)) == "move"
                and near(h.position, target, 2)
            check("the tank carries the player's order", carries, true)
            WaitSeconds(8)
            h = (tank:GetCommandQueue() or {})[1]
            carries = table.getn(tank:GetCommandQueue() or {}) > 0 and string.lower(tostring(h.type)) == "move"
                and near(h.position, target, 2)
            check("eight seconds on the tank still carries the player's order", carries, true)

            -- the player attack-moves the same tank by the game's Attack order and a click on the ground (an order of the
            -- engine itself): it is to reach a tank that already carries the player's order
            local march, q2 = Ground(p0, 0, -25)
            SelectUnits({tank})
            WaitFrames(3)
            moho64ui_Key("a", "")
            WaitFrames(10)
            check("the game's Attack order turns its command mode on", CommandMode.InCommandMode(), true)
            moho64ui_MouseButton("Left", true, q2.x, q2.y)
            WaitFrames(2)
            moho64ui_MouseButton("Left", false, q2.x, q2.y)
            WaitSeconds(3)
            h = (tank:GetCommandQueue() or {})[1]
            check("the player's attack-move reaches a tank that already carries the player's order",
                table.getn(tank:GetCommandQueue() or {}) > 0 and string.lower(tostring(h.type)) == "attack"
                and near(h.position, march, 2), true)

            -- the game carries some orders of the player's out by its own callbacks, which order the units through the
            -- simulation's order functions (here: the commands of the selection are cleared); they are the player's too,
            -- lock or no lock. The lock stands for two seconds after, so no area and no AI takes the tank at once
            local before = table.getn(tank:GetCommandQueue() or {})
            SimCallback({Func = "ClearCommands"}, true)
            WaitSeconds(1)
            check("an order of the player's that the game carries out by a callback passes the lock",
                before > 0 and table.getn(tank:GetCommandQueue() or {}), 0)
            attackAreas, attackUnits = Count("attack")
            defendAreas, defendUnits = Count("defend")
            LOG("TEST note: after the player's order: " .. attackUnits .. " tanks in " .. attackAreas .. " attack areas, "
                .. defendUnits .. " in " .. defendAreas .. " defend areas; orders of the simulation kept off the player's units: "
                .. tostring(Shown().refused))

            -- the attack areas are taken back by the panel's own button, clicked as a player clicks it; the defend
            -- area stands
            local x, y = Panel.ButtonAt('Clear attack')
            check("the panel has the button Clear attack", x ~= false, true)
            if x ~= false then
                -- the engine looks for a control where its place on the screen says, and takes the deepest one there:
                -- the button is to be what lies at its own middle (in the first play in a window the clicks went
                -- through the buttons to the view of the world)
                check("the button lies where the engine looks for it: its middle is its own",
                    moho64ui_ControlAt(x, y) == Panel.ButtonOf('Clear attack'), true)
                moho64ui_MouseMove(x, y)
                WaitFrames(3)
                moho64ui_MouseButton("Left", true, x, y)
                WaitFrames(2)
                moho64ui_MouseButton("Left", false, x, y)
                WaitFrames(3)
            end
            WaitSeconds(3)
            attackAreas, attackUnits = Count("attack")
            defendAreas, defendUnits = Count("defend")
            check("the attack areas are taken back", attackAreas, 0)
            -- their tanks are let go where they stand: none goes on patrolling round a taken-back area (they did, for a
            -- patrol never ends of itself, and the AI takes back only units standing idle)
            local goneOn = 0
            for _, u in Tanks() do
                local h = (u:GetCommandQueue() or {})[1]
                if h and string.lower(tostring(h.type)) == "patrol" and (near(h.position, a1, 21) or near(h.position, a2, 21)) then
                    goneOn = goneOn + 1
                end
            end
            check("no tank goes on patrolling a taken-back attack area", goneOn, 0)
            check("the markers of the attack areas are gone with them", Shown().marks, 1)
            check("the defend area stands", defendAreas .. " area, " .. defendUnits .. " units", "1 area, 3 units")

            -- the game is saved with the AI and the defend area in it, and loaded from the main menu
            local said = false
            InternalSaveGame(File("AreasTest"), "AreasTest", function(worked, text) said = tostring(worked) .. " " .. tostring(text) end)
            for i = 1, 200 do
                if said ~= false then break end
                WaitFrames(1)
            end
            if said == false then said = "no answer" end
            check("the game is saved with the areas in it", string.find(said, "^true") ~= nil, true)
            if string.find(said, "^true") ~= nil then
                SetFrontEndData(kData, {failed = failed})
                ExitGame()
                WaitSeconds(60)
                check("the main menu is reached after the game", false, true)
            end
        end
        Finish()
    end)
    return
end

ForkThread(function()
    WaitSeconds(3)
    local saved = GetFrontEndData(kData)
    if saved and saved.failed ~= nil then
        failed = saved.failed
        -- back from the saved game: it is loaded from the main menu
        local ok, code, text = LoadSavedGame(File("AreasTest"))
        check("the game saved with the areas loads", ok and true or tostring(code) .. " " .. tostring(text), true)
        if not ok then return Finish() end
        WaitSeconds(90)
        check("the main menu is left for the loaded game", false, true)
        return Finish()
    end
    local key = Arg("/ai") or "rush"
    local Mods = import("/lua/mods.lua")
    local selected = Mods.GetSelectedMods() or {}
    selected["1717b0ea-875c-4526-a7b9-675ec6dae717"] = true
    Mods.SetSelectedMods(selected)
    import("/lua/user/prefs.lua").SetToCurrentProfile("MenuTutorialPrompt", true)
    import("/lua/ui/menus/main.lua").ButtonSkirmish()
    WaitSeconds(4)
    local lobby = import("/lua/ui/lobby/lobby.lua")
    -- the mod's options as the host sets them in the lobby: the AI (left as it is on /ai default), three units to an
    -- area; and cheats, for the tanks
    lobby.SetGameOptions({AICommanderAI = key ~= "default" and key or nil, AICommanderGroup = "3", CheatsEnabled = "true"}, true)
    local GUI = upvalue(lobby.SetRuleTitleText, 'GUI')
    local changelog = import("/lua/ui/lobby/changelog/changelogdialog.lua")
    if changelog.IsOpen() then changelog.CloseChangelogDialog() WaitFrames(3) end
    if GUI and GUI.launchGameButton then clickOn(GUI.launchGameButton) end
    WaitSeconds(120)
    check("Launch Game starts the game", false, true)
    Finish()
end)
