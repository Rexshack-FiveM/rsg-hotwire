-- Street cars are locked. Every game locks the ones it controls; the server decides who opens one.
-- State bag rsg_hotwire on the car: nothing (locked), 'open' (lock picked, wires not connected), 'on' (free to use).
Wire = { busy = false }
local LOCKED, OPEN = 2, 1
local DRIVE = { 71, 72, 86 } -- accelerate, brake, horn
local openClass, asked = {}, {}
for _, c in ipairs(Config.OpenClasses) do openClass[c] = true end

function Wire.notify(key, kind, ...) exports['rsg-core']:Notify({ description = L(key, ...), type = kind, icon = 'car' }) end
function Wire.useTarget() return Config.UseTarget and GetResourceState('rsg-target') == 'started' end
function Wire.state(veh) return Entity(veh).state.rsg_hotwire end
function Wire.help(key)
    BeginTextCommandDisplayHelp('STRING')
    AddTextComponentSubstringPlayerName(L(key))
    EndTextCommandDisplayHelp(0, false, true, -1)
end

-- Made by the game itself. Everything a script made (player cars, job cars, heist cars) has another population type.
local function streetCar(veh)
    local kind = GetEntityPopulationType(veh)
    return kind >= 2 and kind <= 5 and not openClass[GetVehicleClass(veh)] and GetVehicleModelNumberOfSeats(GetEntityModel(veh)) > 0 and not Entity(veh).state.rsg_owner
end
function Wire.isLocked(veh) return streetCar(veh) and not Wire.state(veh) end

-- Parked: nobody in it and not moving.
function Wire.parked(veh)
    if GetEntitySpeed(veh) > 1.0 then return false end
    for seat = -1, GetVehicleModelNumberOfSeats(GetEntityModel(veh)) - 2 do
        if not IsVehicleSeatFree(veh, seat) then return false end
    end
    return true
end

function Wire.canPick(veh)
    local ped = PlayerPedId()
    return not Wire.busy and DoesEntityExist(veh) and not IsPedInAnyVehicle(ped, false) and not IsEntityDead(ped) and not IsEntityDead(veh)
        and #(GetEntityCoords(ped) - GetEntityCoords(veh)) < Config.Pick.distance + 3.0 and Wire.isLocked(veh) and NetworkGetEntityIsNetworked(veh) and Wire.parked(veh)
end

function Wire.control(veh)
    local limit = GetGameTimer() + 1500
    while DoesEntityExist(veh) and not NetworkHasControlOfEntity(veh) and GetGameTimer() < limit do
        NetworkRequestControlOfEntity(veh)
        Wait(50)
    end
    return DoesEntityExist(veh) and NetworkHasControlOfEntity(veh)
end

function Wire.alarm(veh)
    CreateThread(function()
        if not Wire.control(veh) then return end
        SetVehicleAlarm(veh, true)
        SetVehicleAlarmTimeLeft(veh, Config.AlarmSeconds * 1000)
        StartVehicleAlarm(veh)
    end)
end

local function playerInside(veh)
    for seat = -1, GetVehicleModelNumberOfSeats(GetEntityModel(veh)) - 2 do
        local ped = GetPedInVehicleSeat(veh, seat)
        if ped ~= 0 and IsPedAPlayer(ped) then return true end
    end
    return false
end

-- Keeps the locks as they should be, also for cars that have just appeared or changed hands between two games.
local function sweep()
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if not NetworkGetEntityIsNetworked(veh) or NetworkHasControlOfEntity(veh) then
            local state, lock = Wire.state(veh), GetVehicleDoorLockStatus(veh)
            if state == 'open' then
                if lock ~= OPEN then SetVehicleDoorsLocked(veh, OPEN) end
            elseif not state and lock ~= LOCKED and streetCar(veh) and not playerInside(veh) then
                SetVehicleDoorsLocked(veh, LOCKED)
            end
        end
    end
end
CreateThread(function()
    while true do
        local ok, err = pcall(sweep)
        if not ok then print(('^1[rsg-hotwire] %s^0'):format(err)) end
        for veh in pairs(asked) do if not DoesEntityExist(veh) then asked[veh] = nil end end
        Wait(500)
    end
end)

-- A car whose lock has not arrived yet: the player is stopped at the door.
CreateThread(function()
    local told = 0
    while true do
        local ped = PlayerPedId()
        local veh = GetVehiclePedIsTryingToEnter(ped)
        if veh ~= 0 and DoesEntityExist(veh) and Wire.isLocked(veh) then
            if GetVehicleDoorLockStatus(veh) ~= LOCKED then
                SetVehicleDoorsLocked(veh, LOCKED)
                ClearPedTasks(ped)
            end
            if GetGameTimer() > told then
                told = GetGameTimer() + 5000
                Wire.notify(Wire.parked(veh) and 'locked_parked' or 'locked_driven', 'warn')
            end
        end
        Wait(100)
    end
end)

-- At the wheel: no engine before the wires are connected.
CreateThread(function()
    while true do
        local wait, ped = 250, PlayerPedId()
        local veh = GetVehiclePedIsIn(ped, false)
        if veh ~= 0 and GetPedInVehicleSeat(veh, -1) == ped then
            local state = Wire.state(veh)
            if state == 'open' then
                wait = 0
                if GetIsVehicleEngineRunning(veh) then SetVehicleEngineOn(veh, false, true, true) end
                for _, c in ipairs(DRIVE) do DisableControlAction(0, c, true) end
                if not Wire.busy and not IsPauseMenuActive() and not IsEntityDead(ped) then
                    Wire.help('prompt_wires')
                    if IsControlJustPressed(0, 38) then CreateThread(function() Wire.connect(veh) end) end
                end
            elseif not state and streetCar(veh) and NetworkGetEntityIsNetworked(veh) and (asked[veh] or 0) < GetGameTimer() then
                -- In a street car without having opened it: put there by a script, or this resource was started just now.
                asked[veh] = GetGameTimer() + 5000
                TriggerServerEvent('rsg-hotwire:server:seated')
            end
        end
        Wait(wait)
    end
end)

---------------------------------------------------------------- the lock: rsg-target, or E
local function nearest()
    local pos, best, gap = GetEntityCoords(PlayerPedId()), nil, Config.Pick.distance + 0.5 -- to the middle of the car
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        local d = #(GetEntityCoords(veh) - pos)
        if d < gap and Wire.canPick(veh) then best, gap = veh, d end
    end
    return best
end

local added = false
CreateThread(function()
    local near, nextLook = nil, 0
    while true do
        local wait = 500
        if Wire.useTarget() then
            if not added then
                added = true
                exports['rsg-target']:addGlobalVehicle({ { name = 'hotwire_pick', label = L('target_pick'), icon = 'fa-solid fa-key', distance = Config.Pick.distance,
                    items = Config.Pick.item, indicator = false, canInteract = function(ent) return Wire.canPick(ent) end,
                    onSelect = function(data) CreateThread(function() Wire.pick(data.entity) end) end } })
            end
        elseif not Wire.busy and not IsPedInAnyVehicle(PlayerPedId(), false) then
            if GetGameTimer() > nextLook then near, nextLook = nearest(), GetGameTimer() + 400 end
            if near then
                wait = 0
                Wire.help('prompt_pick')
                if IsControlJustPressed(0, 38) then
                    local veh = near
                    near = nil
                    CreateThread(function() Wire.pick(veh) end)
                end
            end
        else near = nil end
        Wait(wait)
    end
end)
AddEventHandler('onClientResourceStop', function(res) if res == 'rsg-target' then added = false end end)

---------------------------------------------------------------- for the police
local blips = {}
RegisterNetEvent('rsg-hotwire:client:police', function(pos, model, plate)
    local name, zone = GetLabelText(GetDisplayNameFromVehicleModel(model)), GetLabelText(GetNameOfZone(pos.x, pos.y, pos.z))
    if name == 'NULL' then name = L('a_car') end
    exports['rsg-core']:Notify({ description = L('police_alert', name, plate, zone), type = 'warn', icon = 'shield' })
    local cfg = Config.Police.blip
    if not cfg then return end
    local b = AddBlipForCoord(pos.x, pos.y, pos.z)
    SetBlipSprite(b, cfg.sprite)
    SetBlipColour(b, cfg.colour)
    SetBlipScale(b, cfg.scale)
    BeginTextCommandSetBlipName('STRING')
    AddTextComponentSubstringPlayerName(L('blip_stolen'))
    EndTextCommandSetBlipName(b)
    blips[b] = true
    SetTimeout(Config.Police.seconds * 1000, function()
        if blips[b] then blips[b] = nil RemoveBlip(b) end
    end)
end)

AddEventHandler('onResourceStop', function(res)
    if res ~= GetCurrentResourceName() then return end
    for b in pairs(blips) do RemoveBlip(b) end
    if added and GetResourceState('rsg-target') == 'started' then exports['rsg-target']:removeGlobalVehicle({ 'hotwire_pick' }) end
    -- Without this resource nobody could open them any more.
    for _, veh in ipairs(GetGamePool('CVehicle')) do
        if Wire.isLocked(veh) and NetworkHasControlOfEntity(veh) then SetVehicleDoorsLocked(veh, OPEN) end
    end
end)
