-- The two games: the pins of the lock and the wires under the wheel. Drawn by the game itself, so the picture and the key press belong
-- to the same moment, and push-to-talk keeps working.
local P, S = Config.Pick, Config.Wires
local W, H, X = 0.22, 0.022, 0.5 -- the bar, as parts of the screen
local PICK = { 'veh@break_in@0h@p_m_one@', 'low_force_entry_ds' }
local WIRES = { 'anim@amb@clubhouse@tutorial@bkr_tut_ig3@', 'machinic_loop_mechandplayer' }

local function rect(from, to, y, h, r, g, b, a) DrawRect(X - W / 2 + (from + to) / 2 * W, y, (to - from) * W, h, r, g, b, a) end
local function text(x, y, s, scale)
    SetTextFont(4)
    SetTextScale(0.0, scale)
    SetTextColour(255, 255, 255, 230)
    SetTextOutline()
    SetTextCentre(true)
    BeginTextCommandDisplayText('STRING')
    AddTextComponentSubstringPlayerName(s)
    EndTextCommandDisplayText(x, y)
end

local function load(request, loaded, name)
    local limit = GetGameTimer() + 3000
    request(name)
    while not loaded(name) and GetGameTimer() < limit do Wait(10) end
    return loaded(name)
end
local function play(ped, a, flag)
    if load(RequestAnimDict, HasAnimDictLoaded, a[1]) then
        TaskPlayAnim(ped, a[1], a[2], 4.0, -4.0, -1, flag, 0.0, false, false, false)
        RemoveAnimDict(a[1])
    end
end

-- One game at a time; whatever happens, the player is free again afterwards.
local function run(fn, anim, ...)
    Wire.busy = true
    local ok, err = pcall(fn, ...)
    StopAnimTask(PlayerPedId(), anim[1], anim[2], 2.0)
    Wire.busy = false
    if not ok then print(('^1[rsg-hotwire] %s^0'):format(err)) end
end
local function failed(res) return Wire.notify(res and res.err or 'err_generic', 'error') end

---------------------------------------------------------------- the lock
-- Where the marker is (0 to 1), ms after the start, when it needs `once` ms from one end to the other.
function Wire.marker(ms, once)
    local p = (ms / once) % 2
    return p > 1 and 2 - p or p
end

local STAND = { 24, 25, 140, 141, 142, 22, 23, 30, 31, 38, 73, 75 } -- moving, jumping, fighting, getting in
-- One pin: true (hit), false (miss) or nil (stopped, or no longer at the car).
local function pin(n, of, veh)
    local Y = P.height or 0.82
    local ped, once = PlayerPedId(), P.seconds * 1000 * P.faster ^ (n - 1)
    local from = math.random() * (0.85 - P.zone) + 0.1
    local start = GetGameTimer()
    while true do
        Wait(0)
        for _, c in ipairs(STAND) do DisableControlAction(0, c, true) end
        if not DoesEntityExist(veh) or IsEntityDead(ped) or IsPedRagdoll(ped) or IsPauseMenuActive() or not Wire.parked(veh)
            or #(GetEntityCoords(ped) - GetEntityCoords(veh)) > P.distance + 3.0 then return end
        local at = Wire.marker(GetGameTimer() - start, once)
        rect(-0.02, 1.02, Y, H * 1.6, 12, 16, 24, 220)
        rect(0, 1, Y, H, 51, 57, 69, 255)
        rect(from, from + P.zone, Y, H, 45, 212, 191, 255)
        rect(at - 0.006, at + 0.006, Y, H * 1.8, 255, 255, 255, 255)
        text(X, Y - 0.062, L('pick_pin', n, of), 0.42)
        text(X, Y + 0.022, L('pick_keys'), 0.36)
        if IsDisabledControlJustPressed(0, 73) then return end
        if IsDisabledControlJustPressed(0, 38) and GetGameTimer() - start > 300 then return at >= from and at <= from + P.zone end
    end
end

local function pick(veh)
    local ped, net = PlayerPedId(), NetworkGetNetworkIdFromEntity(veh)
    local pins = Config.ClassPins[GetVehicleClass(veh)] or P.pins
    TaskTurnPedToFaceEntity(ped, veh, 500)
    Wait(500)
    play(ped, PICK, 17)
    while true do
        local res = Callback.await('pick', net)
        if not res or not res.ok then return failed(res) end
        local hit
        for n = 1, pins do
            hit = pin(n, pins, veh)
            if not hit then break end
            PlaySoundFrontend(-1, 'TUMBLER_PIN_FALL', 'SAFE_CRACK_SOUNDSET', true)
        end
        if hit == nil then return TriggerServerEvent('rsg-hotwire:server:stop') end
        res = Callback.await(hit and 'picked' or 'slip', net)
        if not res or not res.ok then return failed(res) end
        if hit then
            PlaySoundFrontend(-1, 'TUMBLER_RESET', 'SAFE_CRACK_SOUNDSET', true)
            if Wire.control(veh) then SetVehicleDoorsLocked(veh, 1) end
            return Wire.notify(res.reported and 'lock_open_reported' or 'lock_open', res.reported and 'warn' or 'success')
        end
        if res.alarm then
            Wire.alarm(veh)
            Wire.notify('alarm', 'warn')
        end
        if res.left < 1 then return Wire.notify('pick_last', 'error') end
        Wire.notify('pick_broken', 'warn', res.left)
        Wait(400)
    end
end
function Wire.pick(veh) if veh and Wire.canPick(veh) then run(pick, PICK, veh) end end

---------------------------------------------------------------- the wires
-- The four movement keys, with the controls for on foot and in a vehicle, and the letter when the game does not tell which key it is.
local WAYS = { { letter = 'W', keys = { 32, 71 } }, { letter = 'A', keys = { 34, 63 } }, { letter = 'S', keys = { 33, 72 } }, { letter = 'D', keys = { 35, 64 } } }
local function label(way) -- as the player has set it, so another keyboard layout shows its own letters
    return (GetControlInstructionalButton(0, way.keys[1], true) or ''):match('^t_(%w)$') or way.letter
end
local HOLD = { 32, 33, 34, 35, 59, 60, 63, 64, 71, 72, 73, 75, 76, 38, 86 }

local function pressed()
    for i, way in ipairs(WAYS) do
        for _, key in ipairs(way.keys) do if IsDisabledControlJustPressed(0, key) then return i end end
    end
end

local function stillIn(veh)
    local ped = PlayerPedId()
    return DoesEntityExist(veh) and not IsEntityDead(ped) and GetPedInVehicleSeat(veh, -1) == ped and not IsPauseMenuActive()
end

-- One row of keys: true (connected), false (wrong or too late) or nil (stopped).
local function row(veh)
    local Y = S.height or 0.55
    local ways, letters, at = {}, {}, 1
    for i = 1, S.steps do ways[i] = math.random(#WAYS) letters[i] = label(WAYS[ways[i]]) end
    local start, total = GetGameTimer(), S.seconds * 1000
    while true do
        Wait(0)
        for _, c in ipairs(HOLD) do DisableControlAction(0, c, true) end
        if not stillIn(veh) then return end
        local gone = GetGameTimer() - start
        rect(-0.02, 1.02, Y, 0.075, 12, 16, 24, 220)
        for i, letter in ipairs(letters) do
            local mid, half = (i - 0.5) / S.steps, 0.45 / S.steps
            -- The key to press now has a light field; keys that are done have a line under them.
            if i == at then rect(mid - half, mid + half, Y, 0.06, 45, 212, 191, 110)
            elseif i < at then rect(mid - half, mid + half, Y + 0.027, 0.005, 45, 212, 191, 255) end
            text(X - W / 2 + mid * W, Y - 0.025, letter, 0.7)
        end
        rect(0, math.max(0.0, 1 - gone / total), Y + 0.046, 0.006, 255, 255, 255, 220)
        text(X, Y - 0.085, L('wires_title'), 0.42)
        text(X, Y + 0.054, L('wires_keys'), 0.36)
        if gone > total then return false end
        if IsDisabledControlJustPressed(0, 73) then return end
        local way = gone > 300 and pressed()
        if way then
            if way ~= ways[at] then return false end
            PlaySoundFrontend(-1, 'NAV_UP_DOWN', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
            at = at + 1
            if at > S.steps then return true end
        end
    end
end

local function wires(veh)
    local net = NetworkGetNetworkIdFromEntity(veh)
    play(PlayerPedId(), WIRES, 49)
    while true do
        local res = Callback.await('wires', net)
        if not res or not res.ok then return failed(res) end
        local done = row(veh)
        if done == nil then return TriggerServerEvent('rsg-hotwire:server:stop') end
        res = Callback.await(done and 'started' or 'spark', net)
        if not res or not res.ok then return failed(res) end
        if done then
            SetVehicleNeedsToBeHotwired(veh, false)
            SetVehicleUndriveable(veh, false)
            local fuel = tonumber(Entity(veh).state.fuel)
            local limit = GetGameTimer() + 2000
            while Wire.state(veh) ~= 'on' and GetGameTimer() < limit do Wait(50) end -- the engine is held off until then
            if (not fuel or fuel > 0) and stillIn(veh) then SetVehicleEngineOn(veh, true, false, false) end
            return Wire.notify('engine_on', 'success')
        end
        PlaySoundFrontend(-1, 'ERROR', 'HUD_FRONTEND_DEFAULT_SOUNDSET', true)
        if res.alarm then
            Wire.alarm(veh)
            Wire.notify('alarm', 'warn')
        else Wire.notify('wires_spark', 'warn') end
        local limit = GetGameTimer() + S.pause
        while GetGameTimer() < limit do
            Wait(0)
            for _, c in ipairs(HOLD) do DisableControlAction(0, c, true) end
        end
        if not stillIn(veh) then return end
    end
end
function Wire.connect(veh)
    if Wire.busy or not DoesEntityExist(veh) then return end
    run(wires, WIRES, veh)
end
