-- AI Commander Mode, the simulation's part (github.com/axisrow/ai-commander, ai-commander/lua/state.lua): the AI
-- that plays a human army, the locks that keep a unit the player has ordered to the player, and the areas the player
-- points at with the units kept in them. The hook of /lua/simInit.lua reaches it when a brain is created; the hook
-- of /lua/SimCallbacks.lua brings it what the interface sends. Everything here is a global of this file, for the
-- game's import gives the file's globals, not what it returns.
--
-- Read on the way (2026-12-20, a build of FA Remastered):
--  - The game loads an AI's builders and base templates only when it has seen an AI brain at the end of its own
--    OnCreateArmyBrain (GameHasAIs), and the brain is switched after that: the flag is set here too.
--  - type() answers "cfunction" for the engine's functions.
--  - GetCurrentCommandSource() keeps the last source that sent commands; it does not say who is calling now. So a
--    wrapper refuses every order of the simulation to a locked unit, and the mod's own orders go through the saved
--    originals while mine is true. The player's orders never come through these functions: the engine applies them
--    itself and tells the interface, which tells the simulation (PlayerOrdered).
--  - The game's Sync table is a message of one beat: the game empties it after each one (ResetSyncTable). So what the
--    interface is to see is kept in shown, and the mod's hook of /lua/SimSync.lua puts it into Sync right after every
--    emptying, so that each beat carries it.
--  - The lists of a brain are read by the game itself too: its victory condition looks every half a second for the
--    Commander of each army. A filter that hid the locked units from the AI hid the Commander the player had just
--    ordered, and the army was declared defeated at once (a window, 2026-12-21). The lists are not touched now: the AI
--    sees a locked unit as the busy unit it is, and the orders it gives are refused by the wrappers.
local G = getfenv(0)

held = {}       -- a unit the player has ordered -> 0 while it has commands, else the tick it was first seen idle
brains = {}     -- a brain the mod gave an AI -> the AI's key
orig = {}       -- the engine's functions as they were
areas = {}      -- an army index -> {attack = {areas}, defend = {areas}}; an area: {id, kind, x, y, z, radius, units}
areaOf = {}     -- a unit -> the area it is kept in
mine = false    -- true while the mod itself orders units
refused = 0     -- the orders of the simulation that were kept off a locked unit
shown = false   -- what the interface is shown through Sync: {players, locks, refused, areas, marks}
local wrapped, watching, nextId = false, false, 1

local orderNames = {'IssueMove', 'IssueAggressiveMove', 'IssueFormMove', 'IssueFormAggressiveMove', 'IssueAttack',
    'IssueFormAttack', 'IssuePatrol', 'IssueFormPatrol', 'IssueGuard', 'IssueBuildMobile', 'IssueBuildFactory',
    'IssueReclaim', 'IssueRepair', 'IssueCapture', 'IssueStop', 'IssueClearCommands', 'IssueClearFactoryCommands',
    'IssueUpgrade', 'IssueFactoryAssist', 'IssueFactoryRallyPoint', 'IssueTransportLoad', 'IssueTransportUnload',
    'IssueNuke', 'IssueTactical', 'IssueScript', 'IssueOverCharge', 'IssueSacrifice', 'IssueDive', 'IssueTeleport',
    'IssuePause', 'IssueDestroySelf', 'IssueKillSelf'}

local function Callable(f)
    local t = type(f)
    return t == 'function' or t == 'cfunction'
end

-- a call with exactly as many arguments as were given (the engine's functions count them); the first answer only
function Call(f, a, b, c, d, e)
    local n = e ~= nil and 5 or (d ~= nil and 4 or (c ~= nil and 3 or (b ~= nil and 2 or (a ~= nil and 1 or 0))))
    if n == 0 then return f() end
    if n == 1 then return f(a) end
    if n == 2 then return f(a, b) end
    if n == 3 then return f(a, b, c) end
    if n == 4 then return f(a, b, c, d) end
    return f(a, b, c, d, e)
end

local function AnyLocked()
    return next(held) ~= nil or next(areaOf) ~= nil
end

-- A builder can itself be a table. Its fields are not a list of units.
local function UnitLocked(unit)
    return held[unit] ~= nil or areaOf[unit] ~= nil
end

-- is any of the units locked, by the player's order or by an area? (a list of units, or one unit)
function Locked(units)
    if UnitLocked(units) then return true end
    if type(units) == 'table' then
        for _, u in units do
            if UnitLocked(u) then return true end
        end
    end
    return false
end

-- the units of a list that are not locked: a new list, or nil when there are none
local function Free(units)
    local free, n = {}, 0
    for _, u in units or {} do
        if not UnitLocked(u) then
            n = n + 1
            free[n] = u
        end
    end
    if n == 0 then return nil end
    return free
end

local function WrapOrders()
    for _, name in orderNames do
        local old = rawget(G, name)
        if Callable(old) then
            orig[name] = old
            G[name] = function(a, b, c, d)
                if not mine and AnyLocked() and Locked(a) then
                    refused = refused + 1
                    -- the order goes to the units that are nobody's, as a platoon's does; when there are none, nil is
                    -- answered, as a function answers nothing to order: the game's scripts use what the engine answers
                    -- (`table.insert(commands, Issue...(units, ...))`), and an order refused with no answer at all killed
                    -- the thread of an AI platoon in the sixth play in a window (2026-12-21)
                    a = type(a) == 'table' and Free(a) or nil
                    if not a then return nil end
                end
                return Call(old, a, b, c, d)
            end
        end
    end
    -- a platoon's order goes to its free units alone when some of them are locked: the usual ones are given again to
    -- those by the engine's functions; the rest are refused while any unit of the platoon is locked
    local by = {MoveToLocation = 'IssueMove', AggressiveMoveToLocation = 'IssueAggressiveMove', Patrol = 'IssuePatrol',
        AttackTarget = 'IssueAttack', GuardTarget = 'IssueGuard', Stop = 'IssueStop'}
    local platoons = moho.platoon_methods
    for _, name in {'MoveToLocation', 'AggressiveMoveToLocation', 'Patrol', 'AttackTarget', 'Stop', 'MoveToTarget',
        'GuardTarget', 'FerryToLocation', 'UseFerryBeacon', 'UseTeleporter', 'LoadUnits', 'UnloadAllAtLocation',
        'UnloadUnitsAtLocation'} do
        local method = name
        local old = platoons[method]
        if Callable(old) then
            platoons[method] = function(self, a, b, c)
                if not mine and AnyLocked() then
                    -- Stop takes only a squad; MoveToLocation takes a transport flag before it.
                    local squad = b
                    if method == 'Stop' then squad = a
                    elseif method == 'MoveToLocation' or method == 'MoveToTarget' then squad = c
                    elseif not by[method] then squad = nil end
                    local units
                    if squad and Callable(self.GetSquadUnits) then
                        units = self:GetSquadUnits(squad)
                    else
                        units = self:GetPlatoonUnits()
                        -- Without squad membership we cannot safely redirect to a subset.
                        if squad and Locked(units) then
                            refused = refused + 1
                            return nil
                        end
                    end
                    if Locked(units) then
                        local issue = by[method]
                        local f = issue and (orig[issue] or G[issue])
                        local free = f and Free(units)
                        if not free then
                            refused = refused + 1
                            return nil
                        end
                        if method == 'Stop' then f(free) else f(free, a) end
                        -- An Issue command is not a platoon command handle.
                        return nil
                    end
                end
                return Call(old, self, a, b, c)
            end
        end
    end
    -- the brain's own build orders, given to the builder or the factory named first
    for _, name in {'BuildStructure', 'BuildUnit'} do
        local old = moho.aibrain_methods[name]
        if Callable(old) then
            moho.aibrain_methods[name] = function(self, a, b, c, d)
                if not mine and UnitLocked(a) then
                    refused = refused + 1
                    return nil
                end
                return Call(old, self, a, b, c, d)
            end
        end
    end
end

-- the AI's groups never get a locked unit
local function WrapPicking()
    local assign = moho.aibrain_methods.AssignUnitsToPlatoon
    if Callable(assign) then
        moho.aibrain_methods.AssignUnitsToPlatoon = function(self, platoon, units, use, formation)
            if not mine and AnyLocked() then
                units = Free(units)
                if not units then return nil end
            end
            return assign(self, platoon, units, use, formation)
        end
    end
end

local function PutWraps()
    if wrapped then return end
    wrapped = true
    WrapOrders()
    WrapPicking()
    shown = {players = {}, locks = 0, refused = 0, areas = {}, marks = 0}
end

-- what the interface shows: the areas of an army and the units kept in them
function Publish(army)
    local list = {}
    local own = areas[army]
    if own then
        for _, kind in {'attack', 'defend'} do
            for _, area in own[kind] do
                table.insert(list, {id = area.id, kind = kind, x = area.x, y = area.y, z = area.z, r = area.radius,
                    units = table.getn(area.units)})
            end
        end
    end
    shown.areas[army] = list
end

-- the mod's own orders: fn calls the engine's functions while mine is true, come what may
function Mine(fn)
    local was = mine
    mine = true
    local ok, err = pcall(fn)
    mine = was
    if not ok then error(err, 0) end
end

-- the mod's own orders. The engine's functions append to what a unit has, so its orders are cleared first; a place
-- is a table of three, as the engine wants it; a patrol is one call per point of its way
local function Order(name, units, places)
    Mine(function()
        (orig.IssueClearCommands or G.IssueClearCommands)(units)
        local f = orig[name] or G[name]
        for _, p in places do f(units, p) end
    end)
end

local function Idle(unit)
    return table.getn(unit:GetCommandQueue() or {}) == 0
end

local function Distance(unit, area)
    local p = unit:GetPosition()
    local dx, dz = p[1] - area.x, p[3] - area.z
    return math.sqrt(dx * dx + dz * dz)
end

-- a unit is sent to its area, or kept in it: an attacked area is swept by a patrol of its whole width, a defended one
-- by a patrol of half of it
local function Employ(area, unit, arriving)
    local kind = area.kind
    if arriving or Distance(unit, area) > area.radius then
        Order(kind == 'attack' and 'IssueAggressiveMove' or 'IssueMove', {unit}, {{area.x, area.y, area.z}})
    else
        local r = kind == 'attack' and area.radius or area.radius * 0.5
        local x, z = area.x, area.z
        Order('IssuePatrol', {unit}, {
            {x - r, GetTerrainHeight(x - r, z), z},
            {x, GetTerrainHeight(x, z + r), z + r},
            {x + r, GetTerrainHeight(x + r, z), z},
            {x, GetTerrainHeight(x, z - r), z - r},
        })
    end
end

local combat   -- the units an area is filled with: the army's land units that are not engineers; made at first use
local function Fighters()
    if not combat then combat = categories.LAND * categories.MOBILE - categories.ENGINEER - categories.COMMAND end
    return combat
end

local function Ready(unit)
    return not unit:IsDead() and not unit:IsUnitState('BeingBuilt')
end

-- one pass over the areas of an army: the dead and the taken away are let go, those idle are kept at work, and each
-- area is filled up to the wanted number with the nearest units that are nobody's: those standing idle first, then
-- those the AI has already given work (the player's areas come first). The engine's list of a brain names every unit
-- of the army in the category, unfinished and dead ones too; the player's units and those of other areas are left out
-- here.
function Step(army, brain, own)
    local want = tonumber((ScenarioInfo.Options or {}).AICommanderGroup) or 6
    local lists = false
    for _, kind in {'attack', 'defend'} do
        for _, area in own[kind] do
            for i = table.getn(area.units), 1, -1 do
                local u = area.units[i]
                if u:IsDead() or areaOf[u] ~= area then
                    if areaOf[u] == area then areaOf[u] = nil end
                    table.remove(area.units, i)
                end
            end
            for _, u in area.units do
                if Idle(u) then Employ(area, u, false) end
            end
            local missing = want - table.getn(area.units)
            while missing > 0 do
                if not lists then
                    lists = {{}, {}}
                    for _, u in brain:GetListOfUnits(Fighters()) or {} do
                        if Ready(u) and not held[u] and not areaOf[u] then
                            table.insert(lists[Idle(u) and 1 or 2], u)
                        end
                    end
                end
                local best, bestFrom, bestAt, bestDistance = nil, nil, nil, nil
                for priority = 1, 2 do
                    local list = lists[priority]
                    for i, u in list do
                        local d = Distance(u, area)
                        if not bestDistance or d < bestDistance then best, bestFrom, bestAt, bestDistance = u, list, i, d end
                    end
                    if best then break end
                end
                if not best then break end
                table.remove(bestFrom, bestAt)
                areaOf[best] = area
                table.insert(area.units, best)
                Employ(area, best, true)
                missing = missing - 1
            end
        end
    end
    Publish(army)
end

-- the threads, started once: the locks come off a unit that has been idle for two seconds, and the areas are seen to
-- twice a second (the AI forms its own groups of idle units quickly, and the areas are to get their share)
local function Watch()
    if watching then return end
    watching = true
    ForkThread(function()
        while true do
            WaitTicks(10)
            local tick, n = GetGameTick(), 0
            for u, idleSince in held do
                if u:IsDead() then
                    held[u] = nil
                elseif Idle(u) then
                    if idleSince == 0 then
                        held[u] = tick
                        n = n + 1
                    elseif tick - idleSince >= 20 then
                        held[u] = nil
                    else
                        n = n + 1
                    end
                else
                    held[u] = 0
                    n = n + 1
                end
            end
            shown.locks = n
            shown.refused = refused
        end
    end)
    ForkThread(function()
        local said = 0
        while true do
            WaitTicks(5)
            for army, own in areas do
                local brain = ArmyBrains[army]
                if brain then
                    local ok, err = pcall(Step, army, brain, own)
                    if not ok and said < 3 then
                        said = said + 1
                        WARN('AI Commander: the areas could not be seen to: ' .. tostring(err))
                    end
                end
            end
        end
    end)
end

-- the lobby's choice: the key of the AI, or nil for off. The lobby sends an option of a mod only when the host has
-- set it (it fills in defaults for the map's options alone), so an option that did not come means the default AI.
function Chosen()
    local key = (ScenarioInfo.Options or {}).AICommanderAI
    if key == nil or key == '' then return 'adaptive' end
    if key ~= 'off' then return key end
    return nil
end

-- a brain is created: a human army's gets the chosen AI, started as the game starts an AI army's
function OnBrainCreated(brain, name, given)
    local key = Chosen()
    if not key then return end
    PutWraps()
    local info = ScenarioInfo.ArmySetup[name]
    if not info or not info.Human or info.Civilian then return end
    local reference = import('/lua/aibrains/index.lua').keyToBrain[key]
    if not reference then
        WARN('AI Commander: no AI of the key ' .. tostring(key))
        return
    end
    local class = import(reference[1])[reference[2]]
    -- a brain that already plays (a loaded game) is left as it is
    if brains[brain] or getmetatable(brain) == class then return end
    info.AIPersonality = key
    setmetatable(brain, class)
    brain:OnCreateAI(given or '')
    ScenarioInfo.GameHasAIs = true
    brains[brain] = key
    shown.players[brain:GetArmyIndex()] = key
    Watch()
    LOG('AI Commander: the army ' .. tostring(name) .. ' is played by ' .. key)
end

-- Resolve ownership in the simulation, as SecureUnits does in FAF.
local function CanOrder(unit)
    if not unit or not unit.IsUnitState or unit:IsDead() then return false end
    local army = unit.Army or (unit.GetArmy and unit:GetArmy())
    if not army then return false end
    if OkayToMessWithArmy then return OkayToMessWithArmy(army) end
    return GetCurrentCommandSourceArmy and army == GetCurrentCommandSourceArmy()
end

-- the interface tells the units the player has just ordered: they are the player's from now on; one that was kept in
-- an area leaves it
function PlayerOrdered(ids)
    if type(ids) ~= 'table' then return end
    for _, id in ids do
        local u = type(id) == 'number' and GetEntityById(id)
        if CanOrder(u) then
            held[u] = 0
            local area = areaOf[u]
            if area then
                areaOf[u] = nil
                for i = table.getn(area.units), 1, -1 do
                    if area.units[i] == u then table.remove(area.units, i) end
                end
            end
        end
    end
end

-- the marker of an area on the ground: the game's own marker of such a ping (the crosshair an attack ping leaves),
-- made as the game makes a ping's and kept pulsing as long as the area stands. The game's own pings end after six
-- seconds; this one ends when the area is taken back.
function Mark(area)
    local ok, mark = pcall(function()
        local ping = import('/lua/sim/entity.lua').Entity({Owner = area.army - 1, Location = {area.x, area.y + 2, area.z}})
        Warp(ping, Vector(area.x, area.y + 2, area.z))
        ping:SetVizToFocusPlayer('Always')
        ping:SetVizToEnemies('Never')
        ping:SetVizToAllies('Always')
        ping:SetVizToNeutrals('Never')
        ping:SetMesh('/meshes/game/ping_' .. (area.kind == 'attack' and 'attack_marker' or 'alert_marker'))
        return ping
    end)
    if not ok then
        WARN('AI Commander: the marker of an area could not be made: ' .. tostring(mark))
        return false
    end
    mark.kept = true
    ForkThread(function()
        local time = 0
        while mark.kept do
            mark:SetScale(MATH_Lerp(math.sin(time), -0.5, 0.5, 0.3, 0.5))
            time = time + 0.3
            WaitSeconds(0.1)
        end
    end)
    shown.marks = shown.marks + 1
    return mark
end

function Unmark(area)
    local mark = area.mark
    area.mark = false
    if not mark then return end
    mark.kept = false
    mark:Destroy()
    shown.marks = shown.marks - 1
end

-- the player points at an area
function AddArea(army, kind, position)
    if not shown then return end
    local own = areas[army]
    if not own then
        own = {attack = {}, defend = {}}
        areas[army] = own
    end
    if not own[kind] then return end
    local radius = tonumber((ScenarioInfo.Options or {}).AICommanderRadius) or 20
    local area = {id = nextId, kind = kind, army = army, x = position[1], y = GetTerrainHeight(position[1], position[3]),
        z = position[3], radius = radius, units = {}, mark = false}
    table.insert(own[kind], area)
    nextId = nextId + 1
    area.mark = Mark(area)
    Publish(army)
end

-- the areas of a kind are taken back: their markers go, and their units are let go where they stand, their orders
-- cleared. A patrol of an area never ends of itself, and the AI takes back only units standing idle: units let go with
-- their patrol went on walking round a taken-back area for good.
function ClearAreas(army, kind)
    local own = areas[army]
    if not own or not own[kind] then return end
    for _, area in own[kind] do
        local standing = {}
        for _, u in area.units do
            areaOf[u] = nil
            if not u:IsDead() then table.insert(standing, u) end
        end
        if standing[1] then
            Mine(function() (orig.IssueClearCommands or G.IssueClearCommands)(standing) end)
        end
        area.units = {}
        Unmark(area)
    end
    own[kind] = {}
    Publish(army)
end
