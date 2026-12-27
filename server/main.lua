-- Locked street cars. The server decides which car is open and which is started; the games are played on the client.
-- Only cars the game made itself are handled. Player cars, job cars and cars of other scripts are never touched.
local core, inv = exports['rsg-core'], exports['rsg-inventory']
local street = {}      -- [entity] = true: made by the game as traffic or parked car
local cars = {}        -- [entity] = 'open' or 'on'
local reported = {}    -- [entity] = true: the police know about it
local tries = {}       -- [src] = { veh, kind, at }: the game somebody is playing. kind: 'pick' or 'wires'
local startedAt = GetGameTimer()
local PIN_MS, STEP_MS = 300, 60 -- nobody is faster than this

local blocked = {}
for _, job in ipairs(Config.BlockedJobs) do blocked[job] = true end
local fewest = Config.Pick.pins -- the class of a car is only known to a game
for _, n in pairs(Config.ClassPins) do fewest = math.min(fewest, n) end

local function fail(err) return { ok = false, err = err } end
local function jobOf(src)
    local j = core:GetJob(src)
    return j and j.name or ''
end
local function held(src)
    if GetResourceState('rsg-police') ~= 'started' then return false end
    local ok, yes = pcall(function() return exports['rsg-police']:IsCuffed(src) or exports['rsg-police']:IsJailed(src) end)
    return ok and yes == true
end
local function ambient(ent)
    local kind = GetEntityPopulationType(ent) -- 2 to 5: made by the game itself; scripts make 7
    return kind >= 2 and kind <= 5
end
local function note(ent) if ent and DoesEntityExist(ent) and GetEntityType(ent) == 2 and ambient(ent) then street[ent] = true end end
AddEventHandler('entityCreated', note)
AddEventHandler('entityRemoved', function(ent) street[ent], cars[ent], reported[ent] = nil, nil, nil end)

local function setState(veh, state)
    cars[veh] = state
    Entity(veh).state:set('rsg_hotwire', state, true)
end
CreateThread(function() -- cars from before a restart of this resource
    for _, veh in ipairs(GetAllVehicles()) do
        note(veh)
        local state = Entity(veh).state.rsg_hotwire
        if state == 'open' or state == 'on' then cars[veh] = state end
    end
end)

-- The street car behind a network id, when this player is alive, in the normal world and close to it.
local function carFor(src, net)
    net = math.tointeger(net)
    local veh = net and NetworkGetEntityFromNetworkId(net)
    if not veh or veh == 0 or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return end
    if not (street[veh] or ambient(veh)) or Entity(veh).state.rsg_owner then return end
    local ped = GetPlayerPed(src)
    if not ped or ped == 0 or not core:GetCitizenId(src) or core:IsDead(src) ~= false or GetPlayerRoutingBucket(src) ~= 0 then return end
    if #(GetEntityCoords(ped) - GetEntityCoords(veh)) > Config.Pick.distance + 6.0 then return end
    return veh, ped
end
local function empty(veh)
    for seat = -1, 6 do
        local ped = GetPedInVehicleSeat(veh, seat)
        if ped and ped ~= 0 then return false end
    end
    return true
end
local function log(on, event, src, title, level, veh)
    if on then core:Log('hotwire', event, { src = src, title = title, level = level, fields = { { name = 'Plate', value = GetVehicleNumberPlateText(veh) or '' } } }) end
end

-- Percent chance that the police are told. True when they were.
local function report(src, veh, chance)
    if reported[veh] or math.random(100) > chance then return false end
    reported[veh] = true
    local pos, model, plate = GetEntityCoords(veh), GetEntityModel(veh), GetVehicleNumberPlateText(veh) or ''
    if Config.Police.anpr > 0 and GetResourceState('rsg-anpr') == 'started' then
        pcall(function() exports['rsg-anpr']:Flag(plate, 'stolen', '', Config.Police.anpr) end)
    end
    for _, id in ipairs(GetPlayers()) do
        id = tonumber(id)
        if jobOf(id) == Config.Police.job then TriggerClientEvent('rsg-hotwire:client:police', id, pos, model, plate) end
    end
    log(Config.LogReported, 'reported', src, 'Car theft reported', 'warn', veh)
    return true
end

---------------------------------------------------------------- the lock
local function atLock(src, net)
    local veh, ped = carFor(src, net)
    if not veh or cars[veh] or GetVehiclePedIsIn(ped, false) ~= 0 or not empty(veh) then return end
    return veh
end
-- Ends the try this player has at this car. Returns how long it took, or nil when there is none.
local function finish(src, veh, kind)
    local t = tries[src]
    if not veh or not t or t.veh ~= veh or t.kind ~= kind then return end
    tries[src] = nil
    return GetGameTimer() - t.at
end

Callback.register('pick', function(src, net)
    local veh = atLock(src, net)
    if not veh then return fail('err_car') end
    if held(src) then return fail('err_generic') end
    if blocked[jobOf(src)] then return fail('err_job') end
    if inv:GetItemCount(src, Config.Pick.item) < 1 then return fail('err_lockpick') end
    tries[src] = { veh = veh, kind = 'pick', at = GetGameTimer() }
    return { ok = true }
end)

-- A miss: the lockpick is broken, and the alarm may go off.
Callback.register('slip', function(src, net)
    local veh = atLock(src, net)
    if not finish(src, veh, 'pick') then return fail('err_car') end
    if not inv:RemoveItem(src, Config.Pick.item, 1) then return fail('err_lockpick') end
    return { ok = true, alarm = report(src, veh, Config.Pick.alarm), left = inv:GetItemCount(src, Config.Pick.item) }
end)

Callback.register('picked', function(src, net)
    local veh = atLock(src, net)
    local took = finish(src, veh, 'pick')
    if not took then return fail('err_car') end
    if took < fewest * PIN_MS or inv:GetItemCount(src, Config.Pick.item) < 1 then return fail('err_generic') end
    setState(veh, 'open')
    SetVehicleDoorsLocked(veh, 1)
    return { ok = true, reported = report(src, veh, Config.Pick.alert) }
end)

---------------------------------------------------------------- the wires
local function atWheel(src, net)
    local veh, ped = carFor(src, net)
    if veh and cars[veh] == 'open' and GetPedInVehicleSeat(veh, -1) == ped then return veh end
end

Callback.register('wires', function(src, net)
    local veh = atWheel(src, net)
    if not veh then return fail('err_wheel') end
    if held(src) then return fail('err_generic') end
    if blocked[jobOf(src)] then return fail('err_job') end
    tries[src] = { veh = veh, kind = 'wires', at = GetGameTimer() }
    return { ok = true }
end)
Callback.register('spark', function(src, net)
    local veh = atWheel(src, net)
    if not finish(src, veh, 'wires') then return fail('err_wheel') end
    return { ok = true, alarm = report(src, veh, Config.Wires.alarm) }
end)
Callback.register('started', function(src, net)
    local veh = atWheel(src, net)
    local took = finish(src, veh, 'wires')
    if not took then return fail('err_wheel') end
    if took < 300 + Config.Wires.steps * STEP_MS then return fail('err_generic') end
    setState(veh, 'on')
    log(Config.LogStolen, 'stolen', src, 'Street car hotwired', 'info', veh)
    return { ok = true }
end)

RegisterNetEvent('rsg-hotwire:server:stop', function() tries[source] = nil end)

-- Somebody drives a street car that was never opened. Cars another script made and let go, and cars that were driven when this
-- resource started, are free. Any other one still has to be hotwired.
RegisterNetEvent('rsg-hotwire:server:seated', function()
    local ped = GetPlayerPed(source)
    local veh = ped and ped ~= 0 and GetVehiclePedIsIn(ped, false) or 0
    if veh == 0 or not DoesEntityExist(veh) or cars[veh] or Entity(veh).state.rsg_owner or GetPedInVehicleSeat(veh, -1) ~= ped then return end
    setState(veh, street[veh] and GetGameTimer() - startedAt > 15000 and 'open' or 'on')
end)

AddEventHandler('playerDropped', function() tries[source] = nil end)
AddEventHandler('rsg-core:server:playerUnloaded', function(src) tries[src] = nil end)

---------------------------------------------------------------- for other resources
exports('Release', function(veh) -- frees a street car: open and ready to drive
    if not veh or not DoesEntityExist(veh) or GetEntityType(veh) ~= 2 then return false end
    setState(veh, 'on')
    SetVehicleDoorsLocked(veh, 1)
    return true
end)
exports('GetState', function(veh) return cars[veh] end) -- 'open', 'on', or nil when nobody opened it
