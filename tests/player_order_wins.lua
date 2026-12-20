-- AI Commander: a unit the player has ordered carries out the player's order, not the AI's. Without a window, on a
-- program of FA Remastered that sees the mod's folder. The skirmish is launched from the lobby with the mod's option
-- set; in the game the player's Commander is sent away by a right click of the engine's own input events, and its
-- queue is watched until it stands. An opponent AI sits in the second slot: with one team alone the lobby puts the
-- victory condition aside, and the game's own victory condition is what must go on seeing a Commander the player has
-- ordered (read in a window on 2026-12-21: the player ordered the Commander to build and the army was declared defeated
-- at once, for the mod hid a locked unit from every reader of the brain's lists).
--   moho64ui --init <init.lua> --own ui/data --mods-folder <this repository> --prefs <a copy> --stage frontend
--            --size 1920x1080 --quiet --no-world --lua <this repository>/tests/player_order_wins.lua
--            --game-lua <this repository>/tests/player_order_wins.lua --lua-again --frames 60000 --log out.log
--            -- /ai rush
--   /ai <key> (rush by default). /ai off: the control, no AI plays and nobody orders the Commander afterwards.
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

local function Locks()
    local sync = rawget(_G, "Sync")
    return sync and sync.AICommander and sync.AICommander.locks or 0
end

if rawget(_G, "SessionIsActive") and SessionIsActive() then
    ForkThread(function()
        WaitSeconds(3)
        local key = Arg("/ai") or "rush"
        ConExecute("ui_ScreenEdgeScrollView 0")
        ConExecute("ui_ArrowKeysScrollView 0")
        while GameTick() < 60 do WaitFrames(1) end
        SelectUnits(nil)
        UISelectionByCategory("COMMAND", false, false, false, false)
        WaitFrames(3)
        local acu = (GetSelectedUnits() or {})[1]
        check("the player's Commander is there", acu ~= nil, true)
        if not acu then return Finish() end
        local p0 = acu:GetPosition()
        local army = GetFocusArmy()
        -- the interface must be up and its view able to name a point of the world before the world can be pointed
        -- at; the game may run much faster than its seconds when nothing holds the program back, so frames are
        -- waited for, not seconds
        local home = {p0[1], p0[2], p0[3]}
        GetCamera("WorldCamera"):SnapTo(home, nil, 130)
        WaitFrames(30)
        -- the view of the world is asked afresh each frame, for the one taken at the start of the game is not the
        -- one that names points of the world afterwards; the game may run much faster than its seconds, so frames
        -- are waited for, not seconds
        local view, q = false, nil
        for i = 1, 6000 do
            view = import("/lua/ui/game/worldview.lua").viewLeft
            q = view and view:Project(home)
            if GameTick() >= 90 and q and q.x > 1 and q.y > 1 and q.x < 1919 and q.y < 1079 then break end
            WaitFrames(1)
        end
        LOG("TEST note: the Commander's place on the screen " .. tostring(q and q.x) .. ", " .. tostring(q and q.y))
        q = view:Project({p0[1] + 30, p0[2], p0[3]})
        moho64ui_MouseMove(q.x, q.y)
        WaitFrames(4)
        local m = GetMouseWorldPos()
        local target = {m[1], m[2], m[3]}
        moho64ui_MouseButton("Right", true, q.x, q.y)
        moho64ui_MouseButton("Right", false, q.x, q.y)
        WaitSeconds(2)

        local queue = acu:GetCommandQueue() or {}
        local h = queue[1]
        check("the player's order reaches the Commander",
            table.getn(queue) > 0 and string.lower(tostring(h.type)) == "move" and near(h.position, target, 2), true)
        -- the victory condition of the game looks every half a second; an army that is declared defeated is left by the
        -- interface (the player becomes an observer)
        WaitSeconds(1)
        check("the player's army is not declared defeated while the Commander carries the player's order",
            GetFocusArmy(), army)
        local replaced, sawLock, arrived, replacedBy = 0, false, nil, {}
        -- while the Commander carries the player's order nothing else may stand at the head of its queue; once it
        -- stands where it was sent, the order is done and the AI may take the Commander again
        while GameTick() < 1500 do
            if Locks() > 0 then sawLock = true end
            queue = acu:GetCommandQueue() or {}
            if near(acu:GetPosition(), target, 4) or table.getn(queue) == 0 then
                arrived = GameTick()
                break
            end
            h = queue[1]
            if not (string.lower(tostring(h.type)) == "move" and near(h.position, target, 2)) then
                replaced = replaced + 1
                replacedBy[string.lower(tostring(h.type))] = (replacedBy[string.lower(tostring(h.type))] or 0) + 1
            end
            WaitSeconds(2)
        end
        if key == "off" then
            check("with the option off the mod tells the interface nothing", Locks(), 0)
        else
            check("the Commander is locked to the player while it carries the order", sawLock, true)
        end
        check("nothing replaced the player's order while the Commander walked", replaced, 0)
        check("the Commander's order ended (it came to where it was sent)", arrived ~= nil, true)
        check("the Commander stands where the player sent it", near(acu:GetPosition(), target, 4), true)
        if arrived then
            local kinds = ""
            for k, n in replacedBy do kinds = kinds .. k .. " x" .. n .. " " end
            LOG("TEST note: what stood in the Commander's queue instead of the player's order: " .. kinds)
            LOG("TEST note: the Commander walked from tick 90 to " .. arrived .. "; orders of the simulation kept off it: "
                .. tostring((rawget(_G, "Sync") and rawget(_G, "Sync").AICommander or {}).refused))
            -- first the player's order is to end in the queue, then somebody may order the Commander again
            local limit = GameTick() + 100
            while GameTick() < limit and table.getn(acu:GetCommandQueue() or {}) > 0 do WaitSeconds(1) end
            local again = nil
            limit = GameTick() + 250
            while GameTick() < limit do
                if table.getn(acu:GetCommandQueue() or {}) > 0 then
                    again = GameTick()
                    break
                end
                WaitSeconds(1)
            end
            if key == "off" then
                check("with the option off nobody orders the Commander afterwards", again, nil)
            else
                check("the AI takes the Commander back once the player's order is done", again ~= nil, true)
            end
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
    -- an opponent takes the second slot, as the lobby's own "Fill Slots" does; without a second team the game starts
    -- with the victory condition put aside
    local HostUtils = upvalue(lobby.InitHostUtils, "HostUtils")
    HostUtils.SetSlotClosed(2, false)
    HostUtils.AddAI("AI Opponent", "adaptive", 2)
    -- the mod's option, as the host sets it in the lobby (the lobby must be up for it)
    lobby.SetGameOptions({AICommanderAI = key}, true)
    local GUI = upvalue(lobby.SetRuleTitleText, 'GUI')
    local changelog = import("/lua/ui/lobby/changelog/changelogdialog.lua")
    if changelog.IsOpen() then changelog.CloseChangelogDialog() WaitFrames(3) end
    if GUI and GUI.launchGameButton then clickOn(GUI.launchGameButton) end
    WaitSeconds(120)
    LOG("TEST FAIL Launch Game did not start the game")
    Finish()
end)
