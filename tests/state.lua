-- Run from the repository root with texlua tests/state.lua (Lua 5.3).
-- Use ordinary Lua iterators for FA's direct table iteration.
local function run(path)
    local file = assert(io.open(path))
    local source = file:read('*a')
    file:close()
    source = source:gsub('(for [^\n]- in )(.-) do', '%1pairs(%2) do')
    assert(load(source, '@' .. path))()
end
table.getn = function(t) return #t end
function getfenv() return _G end

ScenarioInfo = {Options = {AICommanderGroup = 3}, ArmySetup = {}}
categories = {LAND = 1, MOBILE = 1, ENGINEER = 0, COMMAND = 0}
local calls = {}
local function record(name)
    return function(...)
        calls[#calls + 1] = {name, ...}
        return name
    end
end
local brain = {BuildStructure = record('build'), BuildUnit = record('factory')}
local platoon = {Stop = record('stop'), MoveToLocation = record('move'), Patrol = record('patrol'), GuardTarget = record('guard')}
moho = {aibrain_methods = brain, platoon_methods = platoon}
IssueStop = record('IssueStop')
IssueMove = record('IssueMove')
IssueGuard = record('IssueGuard')
IssuePatrol = record('IssuePatrol')
IssueClearCommands = record('clear')
IssueAggressiveMove = record('attack')

IssueTransportLoad = record('load')
run('ai-commander/lua/state.lua')
OnBrainCreated(brain, 'test')
local failed, total = 0, 0
local function check(name, got, expected)
    total = total + 1
    if got ~= expected then
        print(name, 'got', got, 'expected', expected)
        failed = failed + 1
    end
end

local player, free, target = {}, {}, {}
held[player] = 0
check('single', Locked(player), true)
check('list', Locked({player}), true)
brain:BuildStructure(player, 'unit', {}, false)
check('build calls', #calls, 0)
check('factory', brain:BuildUnit(player, 'unit', 2), nil)
check('free builder', brain:BuildStructure({owner = player}, 'unit', {}, false), 'build')
Mine(function() check('player callback', brain:BuildUnit(player, 'unit', 2), 'factory') end)
local members = {player, free}
function platoon:GetPlatoonUnits() return members end
for _, method in ipairs({'Patrol', 'GuardTarget'}) do
    calls = {}
    platoon[method](platoon, target)
    local call = calls[1] or {}
    check(method .. ' count', #calls, 1)
    check(method, call[1], method == 'Patrol' and 'IssuePatrol' or 'IssueGuard')
    check(method .. ' recipients', #(call[2] or {}), 1)
    check(method .. ' unit', (call[2] or {})[1], free)
    check(method .. ' target', call[3], target)
end
local scout = {}
members = {player, free, scout}
function platoon:GetSquadUnits(squad)
    if squad == 'Scout' then return {scout} end
    if squad == 'Attack' then return {player, free} end
end
check('unlocked squad', platoon:GuardTarget(target, 'Scout'), 'guard')
for _, method in ipairs({'Patrol', 'GuardTarget', 'MoveToLocation', 'Stop'}) do
    calls = {}
    if method == 'Stop' then platoon:Stop('Attack')
    elseif method == 'MoveToLocation' then platoon:MoveToLocation(target, false, 'Attack')
    else platoon[method](platoon, target, 'Attack') end
    local call = calls[1] or {}
    check(method .. ' squad size', #(call[2] or {}), 1)
    check(method .. ' squad unit', (call[2] or {})[1], free)
    check(method .. ' arguments', #call, method == 'Stop' and 2 or 3)
end
platoon.GetSquadUnits = nil
calls = {}
platoon:Patrol(target, 'Scout')
check('unknown squad never orders the whole platoon', #calls, 0)
areaOf[free] = {}
check('area builder', brain:BuildStructure(free, 'unit', {}, false), nil)
areaOf[free] = nil
members = {player}
calls = {}
check('all held', platoon:GuardTarget(target), nil)
check('no issues', #calls, 0)
members = {free}
check('original', platoon:Patrol(target), 'patrol')

local function fighter(x, busy)
    return {
        x = x,
        IsDead = function(self) return self.dead end,
        IsUnitState = function() return false end,
        GetPosition = function() return {x, 0, 0} end,
        GetCommandQueue = function() return busy and {1} or {} end,
    }
end
local busy, near, mid, far = fighter(1, true), fighter(10), fighter(20), fighter(30)
function brain:GetListOfUnits() return {busy, far, mid, near} end
local area = {units = {}, kind = 'attack', x = 0, y = 0, z = 0, radius = 5}
areas[1] = {attack = {area}, defend = {}}
Step(1, brain, areas[1])
local chosen = {}
for i, u in ipairs(area.units) do chosen[i] = u.x end
check('idle first', table.concat(chosen, ','), '10,20,30')
near.dead = true
Step(1, brain, areas[1])
check('replaced', #area.units, 3)
check('busy fallback', areaOf[busy], area)
check('dead removed', areaOf[near], nil)
local other = {}
areaOf[mid] = other
Step(1, brain, areas[1])
check('new assignment preserved', areaOf[mid], other)
ClearAreas(1, 'attack')
check('area cleared', areaOf[busy], nil)
-- A direct order may affect only units the command source controls.
function import() return _G end
local function unit(army)
    return {Army = army, IsDead = function() return false end, IsUnitState = function() return false end}
end
local own, other = unit(1), unit(2)
local zone = {units = {own, other}}
areaOf[own], areaOf[other] = zone, zone
local dead, prop = unit(1), {Army = 1}
function dead:IsDead() return true end
function GetEntityById(id) return ({own, other, dead, prop})[id] end
function OkayToMessWithArmy(army) return army == 1 end
Callbacks = {}
local orders = {CopyOrders = 'IssueMove', DistributeOrders = 'IssueMove', LoadIntoTransports = 'IssueTransportLoad'}
for name, issue in pairs(orders) do
    Callbacks[name] = function(data, units)
        IssueClearCommands(units)
        _G[issue](units, data.Target)
    end
end
run('ai-commander/hook/lua/SimCallbacks.lua')
Callbacks.AICommanderOrdered(nil)
Callbacks.AICommanderOrdered({units = 1})
Callbacks.AICommanderOrdered({units = {1, 2, 3, 4, 5, '2'}})
check('dead ignored', held[dead], nil)
check('non-unit ignored', held[prop], nil)
check('own held', held[own], 0)
check('own released', areaOf[own], nil)
check('foreign untouched', held[other], nil)
check('foreign area', areaOf[other], zone)
check('foreign membership', zone.units[1], other)
for name, issue in pairs(orders) do
    calls = {}
    local before = refused
    Callbacks[name]({Target = target}, {own})
    check(name .. ' commands', #calls, 2)
    check(name .. ' clear', (calls[1] or {})[1], 'clear')
    check(name .. ' order', (calls[2] or {})[1], issue == 'IssueMove' and 'IssueMove' or 'load')
    check(name .. ' target', (calls[2] or {})[3], target)
    check(name .. ' refusals', refused, before)
    check(name .. ' AI still blocked', IssueMove({own}, target), nil)
end
-- A build without the FAF permission helper can still identify the issuing army.
OkayToMessWithArmy = nil
function GetCurrentCommandSourceArmy() return 1 end
held[own], own.Army = nil, nil
function own:GetArmy() return 1 end
Callbacks.AICommanderOrdered({units = {1, 2}})
check('source army accepted', held[own], 0)
check('other army rejected', held[other], nil)
check('other area preserved', areaOf[other], zone)
print(total .. ' checks, ' .. failed .. ' failed')
assert(failed == 0)
