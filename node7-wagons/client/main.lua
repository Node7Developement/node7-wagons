local Node7Core = exports['node7-core']:GetCoreObject()

local dealerPed
local dealerBlip
local spawnedWagon
local spawnedWagonId
local spawnedWagonName
local wagonBlip
local storageBlips = {}
local storageTargetZones = {}
local wagonLocked = false
local openingStorage = false
local dealerTargetRegistered = false
local wagonTargetZones = {}
local lockpickAccess = {}
local knownLockStates = {}
local lockpickBusy = false
local putAwayBusy = false

local function debugPrint(message)
    if Config.Debug then
        print(('[node7-wagons] %s'):format(tostring(message)))
    end
end

local function notify(message, notificationType)
    Node7Core.Functions.Notify({
        title = 'NODE7 Wagons',
        description = tostring(message),
        type = notificationType or 'info',
        duration = 5000,
    })
end

local function controlHash(name)
    return Node7Core.Shared.Keybinds and Node7Core.Shared.Keybinds[name]
end

local function removeBlipSafe(blip)
    if blip and DoesBlipExist(blip) then
        RemoveBlip(blip)
    end
end

local function targetStarted()
    return GetResourceState('ox_target') == 'started'
end

local function isLockedValue(value)
    if value == true or value == 1 then return true end
    if type(value) == 'string' then
        value = value:lower()
        return value == '1' or value == 'true' or value == 'locked'
    end
    return false
end

local function currentCitizenId()
    if not Node7Core or not Node7Core.Functions or type(Node7Core.Functions.GetPlayerData) ~= 'function' then
        return nil
    end

    local ok, data = pcall(Node7Core.Functions.GetPlayerData)
    if not ok or type(data) ~= 'table' then return nil end

    return data.citizenid
        or (data.PlayerData and data.PlayerData.citizenid)
        or (data.charinfo and data.charinfo.citizenid)
        or (data.character and data.character.citizenid)
end

local function isLocalWagonOwner(state)
    if not state or not state.wagonid then return false end

    -- The active wagon ID is assigned only when this character spawns/calls
    -- their own active wagon, so it remains a reliable fallback if player data
    -- is still loading when ox_target evaluates the options.
    if spawnedWagonId and tostring(spawnedWagonId) == tostring(state.wagonid) then
        return true
    end

    local citizenid = currentCitizenId()
    return citizenid ~= nil and state.owner ~= nil
        and tostring(citizenid) == tostring(state.owner)
end

local function hasTemporaryLockpickAccess(wagonid)
    local expiresAt = tonumber(lockpickAccess[tostring(wagonid or '')]) or 0
    if expiresAt <= GetGameTimer() then
        lockpickAccess[tostring(wagonid or '')] = nil
        return false
    end
    return true
end

local function getWagonState(entity)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return nil end
    local state = Entity(entity).state
    if not state then return nil end

    local wagonid = state.node7WagonId
    if not wagonid then return nil end

    local normalizedId = tostring(wagonid)
    local replicatedLocked = isLockedValue(state.node7WagonLocked)
    local cachedLocked = knownLockStates[normalizedId]

    return {
        wagonid = normalizedId,
        owner = state.node7WagonOwner and tostring(state.node7WagonOwner) or nil,
        name = state.node7WagonName and tostring(state.node7WagonName) or 'Wagon',
        locked = cachedLocked ~= nil and cachedLocked or replicatedLocked,
    }
end

local function removeWagonTarget(networkId)
    networkId = tonumber(networkId) or 0
    local entry = wagonTargetZones[networkId]
    if not entry then return end

    if entry.zoneId and targetStarted() then
        pcall(function()
            exports['ox_target']:removeZone(entry.zoneId)
        end)
    end

    wagonTargetZones[networkId] = nil
end

local function removeAllWagonTargets()
    local ids = {}
    for networkId in pairs(wagonTargetZones) do
        ids[#ids + 1] = networkId
    end
    for _, networkId in ipairs(ids) do
        removeWagonTarget(networkId)
    end
end

local function headingDifference(a, b)
    local difference = math.abs((a or 0.0) - (b or 0.0)) % 360.0
    return difference > 180.0 and (360.0 - difference) or difference
end

local function getWagonRearCoords(entity)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return nil end

    local rearOffset = tonumber(Config.Target and Config.Target.wagonRearFallback) or -2.2
    local rearHeight = tonumber(Config.Target and Config.Target.wagonRearHeight) or 0.45
    local rearExtra = tonumber(Config.Target and Config.Target.wagonRearExtra) or 0.35

    if type(GetModelDimensions) == 'function' then
        local ok, minimum, maximum = pcall(GetModelDimensions, GetEntityModel(entity))
        if ok and minimum and maximum and minimum.y then
            rearOffset = minimum.y - rearExtra

            -- Keep the target close to the cargo-bed/rear-frame height across carts,
            -- coaches, and larger wagons without putting it under the map.
            local modelHeight = math.max(0.0, (maximum.z or 1.0) - (minimum.z or 0.0))
            rearHeight = math.max(0.30, math.min(1.10, modelHeight * 0.28))
        end
    end

    return GetOffsetFromEntityInWorldCoords(entity, 0.0, rearOffset, rearHeight)
end

local function applyWagonLockState(entity, locked)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return end

    -- RedM wagons can remain unmountable when SET_VEHICLE_DOORS_LOCKED is toggled.
    -- Use the reversible per-player/all-player lock natives instead.
    local allPlayersOk = pcall(Citizen.InvokeNative, 0x2381977DA948F8DC, entity, locked == true)
    local playerOk = pcall(Citizen.InvokeNative, 0x359A8EA1FB8D6F0F, entity, PlayerId(), locked == true)

    if not allPlayersOk or not playerOk then
        debugPrint('One or more wagon lock natives were unavailable; database/storage lock remains active.')
    end

    if not locked then
        -- Explicitly clear both restrictions and any failed mount task left behind.
        pcall(Citizen.InvokeNative, 0x2381977DA948F8DC, entity, false)
        pcall(Citizen.InvokeNative, 0x359A8EA1FB8D6F0F, entity, PlayerId(), false)

        local playerPed = PlayerPedId()
        if playerPed and playerPed ~= 0 and not IsPedInAnyVehicle(playerPed, false) then
            if type(ClearPedTasks) == 'function' then
                ClearPedTasks(playerPed)
            elseif type(ClearPedSecondaryTask) == 'function' then
                ClearPedSecondaryTask(playerPed)
            end
        end
    end
end

local function deleteSpawnedWagon(silent)
    local previousNetworkId = 0
    if spawnedWagon and DoesEntityExist(spawnedWagon) then
        previousNetworkId = NetworkGetNetworkIdFromEntity(spawnedWagon)
    end
    if previousNetworkId > 0 then removeWagonTarget(previousNetworkId) end
    removeBlipSafe(wagonBlip)
    wagonBlip = nil

    if spawnedWagon and DoesEntityExist(spawnedWagon) then
        SetEntityAsMissionEntity(spawnedWagon, true, true)
        DeleteVehicle(spawnedWagon)
        if DoesEntityExist(spawnedWagon) then
            DeleteEntity(spawnedWagon)
        end
    end

    local removedWagonId = spawnedWagonId
    spawnedWagon = nil
    spawnedWagonId = nil
    spawnedWagonName = nil
    if removedWagonId then
        knownLockStates[tostring(removedWagonId)] = nil
    end
    wagonLocked = false

    if not silent then
        notify('Your wagon was stored.', 'success')
    end
end

local function openMenu(menuData)
    exports['node7-menu']:openMenu(menuData)
end

local function wagonNetworkId()
    if not spawnedWagon or not DoesEntityExist(spawnedWagon) then return 0 end
    return NetworkGetNetworkIdFromEntity(spawnedWagon)
end

local function entityNetworkId(entity)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return 0 end
    local networkId = NetworkGetNetworkIdFromEntity(entity)
    return tonumber(networkId) or 0
end

local function openStorage(wagonid, networkId)
    wagonid = tostring(wagonid or spawnedWagonId or '')
    networkId = tonumber(networkId) or wagonNetworkId()
    if openingStorage or wagonid == '' or networkId <= 0 then return end

    openingStorage = true
    TriggerServerEvent('node7-wagons:server:openStorage', wagonid, networkId)
    SetTimeout(750, function()
        openingStorage = false
    end)
end

local function requestLockpick(wagonid, networkId)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if lockpickBusy or wagonid == '' or networkId <= 0 then return end
    TriggerServerEvent('node7-wagons:server:requestLockpick', wagonid, networkId)
end

local function setWagonLockState(wagonid, networkId, locked)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if wagonid == '' or networkId <= 0 then return end

    TriggerServerEvent('node7-wagons:server:setLockState', {
        wagonid = wagonid,
        networkId = networkId,
        locked = locked == true,
    })
end

local function putAwayWagon(wagonid, networkId)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if putAwayBusy or wagonid == '' or networkId <= 0 then return end

    putAwayBusy = true
    TriggerServerEvent('node7-wagons:server:putAway', wagonid, networkId)

    SetTimeout(2500, function()
        putAwayBusy = false
    end)
end

local function registerWagonTarget(entity, force)
    if not entity or entity == 0 or not DoesEntityExist(entity) or not targetStarted() then
        return
    end

    local wagonState = getWagonState(entity)
    if not wagonState then return end

    local networkId = NetworkGetNetworkIdFromEntity(entity)
    if not networkId or networkId <= 0 then return end

    local rearCoords = getWagonRearCoords(entity)
    if not rearCoords then return end

    local heading = GetEntityHeading(entity)
    local moveThreshold = tonumber(Config.Target and Config.Target.wagonZoneMoveThreshold) or 0.65
    local headingThreshold = tonumber(Config.Target and Config.Target.wagonZoneHeadingThreshold) or 8.0
    local existing = wagonTargetZones[networkId]

    if not force and existing and existing.coords then
        local moved = #(rearCoords - existing.coords)
        local turned = headingDifference(heading, existing.heading)
        if moved < moveThreshold and turned < headingThreshold then
            return
        end
    end

    removeWagonTarget(networkId)

    local targetDistance = tonumber(Config.Target and Config.Target.wagonDistance) or 3.0
    local zoneRadius = tonumber(Config.Target and Config.Target.wagonZoneRadius) or 1.65
    local zoneName = ('node7_wagons_rear_%s'):format(networkId)

    local zoneId = exports['ox_target']:addSphereZone({
        name = zoneName,
        coords = rearCoords,
        radius = zoneRadius,
        debug = Config.Debug == true,
        drawSprite = (Config.Target and Config.Target.drawWagonSprite) == true,
        options = {
            {
                name = ('node7_wagons_storage_%s'):format(networkId),
                label = 'Open Wagon Storage',
                icon = 'fa-solid fa-box-open',
                distance = targetDistance,
                canInteract = function()
                    if IsPedInAnyVehicle(PlayerPedId(), false) then return false end
                    if not DoesEntityExist(entity) then return false end

                    local state = getWagonState(entity)
                    if not state then return false end

                    -- Keep the storage target available at the physical rear.
                    -- The server reads the authoritative database lock state on
                    -- every attempt and returns a NODE7 notification when blocked.
                    local currentRear = getWagonRearCoords(entity)
                    return currentRear ~= nil
                        and #(GetEntityCoords(PlayerPedId()) - currentRear) <= (targetDistance + zoneRadius)
                end,
                onSelect = function()
                    local state = getWagonState(entity)
                    if not state then return end

                    -- Never trust a possibly stale replicated lock flag here.
                    -- The server verifies the database lock before inventory opens.
                    openStorage(state.wagonid, entityNetworkId(entity))
                end,
            },
            {
                name = ('node7_wagons_lock_%s'):format(networkId),
                label = 'Lock Wagon',
                icon = 'fa-solid fa-lock',
                distance = targetDistance,
                canInteract = function()
                    if IsPedInAnyVehicle(PlayerPedId(), false) then return false end
                    if not DoesEntityExist(entity) then return false end

                    local state = getWagonState(entity)
                    if not state or state.locked or not isLocalWagonOwner(state) then return false end

                    local currentRear = getWagonRearCoords(entity)
                    return currentRear ~= nil
                        and #(GetEntityCoords(PlayerPedId()) - currentRear) <= (targetDistance + zoneRadius)
                end,
                onSelect = function()
                    local state = getWagonState(entity)
                    if not state then return end
                    setWagonLockState(state.wagonid, entityNetworkId(entity), true)
                end,
            },
            {
                name = ('node7_wagons_unlock_%s'):format(networkId),
                label = 'Unlock Wagon',
                icon = 'fa-solid fa-lock-open',
                distance = targetDistance,
                canInteract = function()
                    if IsPedInAnyVehicle(PlayerPedId(), false) then return false end
                    if not DoesEntityExist(entity) then return false end

                    local state = getWagonState(entity)
                    if not state or not state.locked or not isLocalWagonOwner(state) then return false end

                    local currentRear = getWagonRearCoords(entity)
                    return currentRear ~= nil
                        and #(GetEntityCoords(PlayerPedId()) - currentRear) <= (targetDistance + zoneRadius)
                end,
                onSelect = function()
                    local state = getWagonState(entity)
                    if not state then return end
                    setWagonLockState(state.wagonid, entityNetworkId(entity), false)
                end,
            },
            {
                name = ('node7_wagons_putaway_%s'):format(networkId),
                label = 'Put Away Wagon',
                icon = 'fa-solid fa-warehouse',
                distance = targetDistance,
                canInteract = function()
                    if putAwayBusy or IsPedInAnyVehicle(PlayerPedId(), false) then return false end
                    if not DoesEntityExist(entity) then return false end

                    local state = getWagonState(entity)
                    if not state or not isLocalWagonOwner(state) then return false end

                    local currentRear = getWagonRearCoords(entity)
                    return currentRear ~= nil
                        and #(GetEntityCoords(PlayerPedId()) - currentRear) <= (targetDistance + zoneRadius)
                end,
                onSelect = function()
                    local state = getWagonState(entity)
                    if not state then return end
                    putAwayWagon(state.wagonid, entityNetworkId(entity))
                end,
            },
            {
                name = ('node7_wagons_lockpick_%s'):format(networkId),
                label = 'Lockpick Wagon Storage',
                icon = 'fa-solid fa-unlock-keyhole',
                distance = targetDistance,
                canInteract = function()
                    if lockpickBusy or GetResourceState('node7-lockpick-minigame') ~= 'started' then return false end
                    if IsPedInAnyVehicle(PlayerPedId(), false) then return false end
                    if not DoesEntityExist(entity) then return false end

                    local state = getWagonState(entity)
                    if not state or not state.locked or hasTemporaryLockpickAccess(state.wagonid) then
                        return false
                    end

                    if isLocalWagonOwner(state) then
                        return false
                    end

                    local currentRear = getWagonRearCoords(entity)
                    return currentRear ~= nil
                        and #(GetEntityCoords(PlayerPedId()) - currentRear) <= (targetDistance + zoneRadius)
                end,
                onSelect = function()
                    local state = getWagonState(entity)
                    if not state then return end
                    requestLockpick(state.wagonid, entityNetworkId(entity))
                end,
            },
        },
    })

    wagonTargetZones[networkId] = {
        zoneId = zoneId,
        entity = entity,
        coords = rearCoords,
        heading = heading,
        wagonid = wagonState.wagonid,
    }
end

local function openDealerMenu()
    local purchaseItems = {}
    for _, wagon in ipairs(Config.Wagons) do
        purchaseItems[#purchaseItems + 1] = {
            header = wagon.name,
            txt = ('Storage: %s slots | Capacity: %.1f kg'):format(wagon.storage, wagon.weight / 1000),
            price = wagon.price,
            params = {
                event = 'node7-wagons:client:nameWagon',
                args = { model = wagon.model },
            },
        }
    end

    openMenu({
        title = 'Wagon Dealer',
        subtitle = 'Purchase and manage owned wagons',
        categories = {
            {
                label = 'Purchase',
                items = purchaseItems,
            },
            {
                label = 'Owned Wagons',
                items = {
                    {
                        header = 'View Owned Wagons',
                        txt = 'Choose which owned wagon is active.',
                        params = {
                            event = 'node7-wagons:client:requestOwned',
                        },
                    },
                    {
                        header = 'Sell Active Wagon',
                        txt = 'Sell the spawned wagon parked at the dealer.',
                        variant = 'danger',
                        params = {
                            event = 'node7-wagons:client:confirmSell',
                        },
                    },
                },
            },
            {
                label = 'Keys & Trade',
                items = {
                    {
                        header = 'Share Wagon Key',
                        txt = 'Give another online character access to the active wagon.',
                        params = {
                            event = 'node7-wagons:client:shareKey',
                        },
                    },
                    {
                        header = 'Revoke Shared Keys',
                        txt = 'Remove all shared access from the active wagon.',
                        params = {
                            event = 'node7-wagons:client:revokeKeys',
                        },
                    },
                    {
                        header = 'Trade Active Wagon',
                        txt = 'Transfer the spawned wagon to another online character.',
                        params = {
                            event = 'node7-wagons:client:tradeWagon',
                        },
                    },
                },
            },
        },
    })
end

RegisterNetEvent('node7-wagons:client:startLockpick', function(data)
    if lockpickBusy or type(data) ~= 'table' then return end
    if GetResourceState('node7-lockpick-minigame') ~= 'started' then
        notify('The lockpick minigame is not available.', 'error')
        TriggerServerEvent('node7-wagons:server:completeLockpick', data.wagonid, data.networkId, false)
        return
    end

    lockpickBusy = true
    local started = pcall(function()
        exports['node7-lockpick-minigame']:StartLockpick({
            difficulty = data.difficulty or ((Config.Lockpick or {}).difficulty or 'normal'),
        }, function(success)
            lockpickBusy = false
            TriggerServerEvent(
                'node7-wagons:server:completeLockpick',
                tostring(data.wagonid or ''),
                tonumber(data.networkId) or 0,
                success == true
            )
        end)
    end)

    if not started then
        lockpickBusy = false
        notify('The lockpick minigame could not start.', 'error')
        TriggerServerEvent('node7-wagons:server:completeLockpick', data.wagonid, data.networkId, false)
    end
end)

RegisterNetEvent('node7-wagons:client:grantLockpickAccess', function(wagonid, seconds)
    wagonid = tostring(wagonid or '')
    if wagonid == '' then return end
    lockpickAccess[wagonid] = GetGameTimer() + ((tonumber(seconds) or 60) * 1000)
end)

RegisterNetEvent('node7-wagons:client:requestOwned', function()
    TriggerServerEvent('node7-wagons:server:requestOwned')
end)

RegisterNetEvent('node7-wagons:client:setActive', function(data)
    local wagonid = type(data) == 'table' and tostring(data.wagonid or '') or tostring(data or '')
    if wagonid == '' then
        notify('The selected wagon could not be identified.', 'error')
        return
    end
    TriggerServerEvent('node7-wagons:server:activate', wagonid)
end)

RegisterNetEvent('node7-wagons:client:nameWagon', function(data)
    local model = type(data) == 'table' and data.model or nil
    if not model then return end

    local result = lib.inputDialog('Name Your Wagon', {
        {
            type = 'input',
            label = 'Wagon Name',
            description = 'Maximum 32 characters.',
            required = true,
            min = 1,
            max = 32,
        },
    })

    local name = result and tostring(result[1] or '') or ''
    if name == '' then return end

    TriggerServerEvent('node7-wagons:server:buy', name, model)
end)

RegisterNetEvent('node7-wagons:client:requestStore', function()
    if not spawnedWagonId or not spawnedWagon or not DoesEntityExist(spawnedWagon) then
        notify('You do not have a wagon spawned.', 'error')
        return
    end

    TriggerServerEvent('node7-wagons:server:store', spawnedWagonId, wagonNetworkId())
end)

RegisterNetEvent('node7-wagons:client:confirmSell', function()
    if not spawnedWagonId or not spawnedWagon or not DoesEntityExist(spawnedWagon) then
        notify('You do not have a wagon spawned.', 'error')
        return
    end

    local confirmation = lib.alertDialog({
        header = 'Sell Wagon',
        content = 'Selling permanently removes the wagon and its stored inventory.',
        centered = true,
        cancel = true,
    })

    if confirmation ~= 'confirm' then return end
    TriggerServerEvent('node7-wagons:server:sell', spawnedWagonId, wagonNetworkId())
end)

RegisterNetEvent('node7-wagons:client:shareKey', function()
    local result = lib.inputDialog('Share Wagon Key', {
        { type = 'number', label = 'Target Server ID', required = true, min = 1 },
    })
    if not result then return end
    TriggerServerEvent('node7-wagons:server:shareKey', tonumber(result[1]))
end)

RegisterNetEvent('node7-wagons:client:revokeKeys', function()
    local confirmation = lib.alertDialog({
        header = 'Revoke Wagon Keys',
        content = 'Remove every key shared for your active wagon?',
        centered = true,
        cancel = true,
    })
    if confirmation ~= 'confirm' then return end
    TriggerServerEvent('node7-wagons:server:revokeKeys')
end)

RegisterNetEvent('node7-wagons:client:tradeWagon', function()
    if not spawnedWagonId or not spawnedWagon or not DoesEntityExist(spawnedWagon) then
        notify('You do not have a wagon spawned.', 'error')
        return
    end

    local result = lib.inputDialog('Trade Wagon', {
        { type = 'number', label = 'Target Server ID', required = true, min = 1 },
    })
    if not result then return end

    TriggerServerEvent('node7-wagons:server:trade', tonumber(result[1]), spawnedWagonId, wagonNetworkId())
end)

RegisterNetEvent('node7-wagons:client:ownedList', function(wagons)
    if type(wagons) ~= 'table' or #wagons == 0 then
        notify('You do not own any wagons.', 'error')
        return
    end

    local items = {}
    for _, wagon in ipairs(wagons) do
        items[#items + 1] = {
            header = wagon.name,
            txt = ('ID: %s | Storage: %s slots'):format(wagon.wagonid, wagon.storage),
            badge = tonumber(wagon.active) == 1 and 'ACTIVE' or nil,
            checked = tonumber(wagon.active) == 1,
            params = {
                event = 'node7-wagons:client:setActive',
                args = { wagonid = wagon.wagonid },
            },
        }
    end

    openMenu({
        title = 'Owned Wagons',
        subtitle = 'Select the active wagon',
        categories = {
            { label = 'Owned', items = items },
        },
    })
end)

RegisterNetEvent('node7-wagons:client:spawn', function(data)
    if type(data) ~= 'table' or not data.model or not data.wagonid then return end

    deleteSpawnedWagon(true)

    local modelHash = joaat(data.model)
    RequestModel(modelHash)
    local timeout = GetGameTimer() + 10000
    while not HasModelLoaded(modelHash) and GetGameTimer() < timeout do
        Wait(10)
    end

    if not HasModelLoaded(modelHash) then
        notify('The wagon model could not be loaded.', 'error')
        return
    end

    local playerPed = PlayerPedId()
    local spawnDistance = tonumber(Config.Call.spawnDistance) or 12.0
    local spawnCoords = GetOffsetFromEntityInWorldCoords(playerPed, 0.0, spawnDistance, 0.35)
    local heading = GetEntityHeading(playerPed)

    spawnedWagon = CreateVehicle(modelHash, spawnCoords.x, spawnCoords.y, spawnCoords.z, heading, true, true, false, false)
    if not spawnedWagon or spawnedWagon == 0 then
        notify('The wagon could not be created.', 'error')
        SetModelAsNoLongerNeeded(modelHash)
        return
    end

    SetEntityAsMissionEntity(spawnedWagon, true, true)
    if NetworkRegisterEntityAsNetworked then
        NetworkRegisterEntityAsNetworked(spawnedWagon)
    end
    local networkId = NetworkGetNetworkIdFromEntity(spawnedWagon)

    spawnedWagonId = data.wagonid
    spawnedWagonName = data.name or 'Owned Wagon'
    wagonLocked = isLockedValue(data.locked)
    knownLockStates[tostring(spawnedWagonId)] = wagonLocked
    applyWagonLockState(spawnedWagon, wagonLocked)

    Entity(spawnedWagon).state:set('node7WagonId', spawnedWagonId, true)
    Entity(spawnedWagon).state:set('node7WagonOwner', data.citizenid, true)
    Entity(spawnedWagon).state:set('node7WagonName', spawnedWagonName, true)
    Entity(spawnedWagon).state:set('node7WagonLocked', wagonLocked, true)
    registerWagonTarget(spawnedWagon, true)

    wagonBlip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, GetEntityCoords(spawnedWagon))
    SetBlipSprite(wagonBlip, 874255393)
    SetBlipScale(wagonBlip, 0.2)
    Citizen.InvokeNative(0x9CB1A1623062F402, wagonBlip, spawnedWagonName)

    TriggerServerEvent('node7-wagons:server:registerSpawn', spawnedWagonId, networkId)
    SetModelAsNoLongerNeeded(modelHash)
    notify(('%s is ready. Storage is at the rear.'):format(spawnedWagonName), 'success')
end)

RegisterNetEvent('node7-wagons:client:lockState', function(wagonid, locked, notifyOwner)
    wagonid = tostring(wagonid or '')
    locked = locked == true
    knownLockStates[wagonid] = locked
    lockpickAccess[wagonid] = nil

    local vehicles = type(GetGamePool) == 'function' and GetGamePool('CVehicle') or {}
    for _, vehicle in ipairs(vehicles or {}) do
        if DoesEntityExist(vehicle) then
            local state = getWagonState(vehicle)
            if state and state.wagonid == wagonid then
                applyWagonLockState(vehicle, locked)
                registerWagonTarget(vehicle, true)
            end
        end
    end

    if wagonid == tostring(spawnedWagonId or '') then
        wagonLocked = locked
        if notifyOwner ~= false then
            notify(wagonLocked and 'Wagon locked.' or 'Wagon unlocked.', 'success')
        end
    end
end)

RegisterNetEvent('node7-wagons:client:despawn', function(message, networkId, wagonid)
    putAwayBusy = false

    local resolvedEntity
    networkId = tonumber(networkId) or 0
    if networkId > 0 then
        local ok, entity = pcall(NetworkGetEntityFromNetworkId, networkId)
        if ok and entity and entity ~= 0 and DoesEntityExist(entity) then
            resolvedEntity = entity
        end
    end

    if spawnedWagon and DoesEntityExist(spawnedWagon) then
        deleteSpawnedWagon(true)
    elseif resolvedEntity and DoesEntityExist(resolvedEntity) then
        removeWagonTarget(networkId)
        SetEntityAsMissionEntity(resolvedEntity, true, true)
        DeleteVehicle(resolvedEntity)
        if DoesEntityExist(resolvedEntity) then
            DeleteEntity(resolvedEntity)
        end

        wagonid = tostring(wagonid or '')
        if wagonid ~= '' then
            knownLockStates[wagonid] = nil
        end
    end

    if message then notify(message, 'success') end
end)

RegisterNetEvent('node7-wagons:client:forceReplace', function()
    deleteSpawnedWagon(true)
end)

CreateThread(function()
    local dealerModel = joaat(Config.Dealer.model)
    RequestModel(dealerModel)
    while not HasModelLoaded(dealerModel) do Wait(10) end

    local coords = Config.Dealer.coords
    dealerPed = CreatePed(dealerModel, coords.x, coords.y, coords.z - 1.0, coords.w, false, false, false, false)
    Citizen.InvokeNative(0x283978A15512B2FE, dealerPed, true)
    SetEntityInvincible(dealerPed, true)
    SetEntityCanBeDamaged(dealerPed, false)
    SetBlockingOfNonTemporaryEvents(dealerPed, true)
    FreezeEntityPosition(dealerPed, true)
    SetModelAsNoLongerNeeded(dealerModel)

    if Config.Dealer.showBlip then
        dealerBlip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, vector3(coords.x, coords.y, coords.z))
        SetBlipSprite(dealerBlip, Config.Dealer.blipSprite)
        SetBlipScale(dealerBlip, 0.2)
        Citizen.InvokeNative(0x9CB1A1623062F402, dealerBlip, Config.Dealer.blipName)
    end

    if targetStarted() then
        exports['ox_target']:addLocalEntity(dealerPed, {
            {
                name = 'node7_wagons_dealer',
                label = 'Open Wagon Dealer',
                icon = 'fas fa-horse-head',
                distance = (Config.Target and Config.Target.dealerDistance) or 2.5,
                onSelect = function()
                    openDealerMenu()
                end,
            },
        })
        dealerTargetRegistered = true
    end

    for index, location in ipairs(Config.StorageLocations or {}) do
        local locationCoords = location.coords
        local point = vector3(locationCoords.x, locationCoords.y, locationCoords.z)

        if location.showBlip ~= false then
            local blip = Citizen.InvokeNative(
                0x554D9D53F696D002,
                1664425300,
                point
            )
            SetBlipSprite(blip, location.blipSprite or Config.Storage.blipSprite)
            SetBlipScale(blip, location.blipScale or Config.Storage.blipScale or 0.2)
            Citizen.InvokeNative(0x9CB1A1623062F402, blip, location.name or 'Wagon Storage')
            storageBlips[index] = blip
        end

        if targetStarted() then
            local serviceDistance = location.serviceDistance or Config.Storage.locationServiceDistance
            local zoneId = exports['ox_target']:addSphereZone({
                name = ('node7_wagons_storage_%s'):format(index),
                coords = point,
                radius = location.targetRadius or ((Config.Target and Config.Target.storageZoneRadius) or 2.5),
                debug = Config.Debug == true,
                drawSprite = (Config.Target and Config.Target.drawStorageSprite) ~= false,
                options = {
                    {
                        name = ('node7_wagons_store_%s'):format(index),
                        label = 'Store Active Wagon',
                        icon = 'fas fa-warehouse',
                        distance = (Config.Target and Config.Target.storageDistance) or 3.0,
                        canInteract = function()
                            if not spawnedWagon or not spawnedWagonId or not DoesEntityExist(spawnedWagon) then
                                return false
                            end
                            return #(GetEntityCoords(spawnedWagon) - point) <= serviceDistance
                        end,
                        onSelect = function()
                            TriggerServerEvent('node7-wagons:server:store', spawnedWagonId, wagonNetworkId())
                        end,
                    },
                    {
                        name = ('node7_wagons_manage_%s'):format(index),
                        label = 'Manage Owned Wagons',
                        icon = 'fas fa-list',
                        distance = (Config.Target and Config.Target.storageDistance) or 3.0,
                        onSelect = function()
                            TriggerServerEvent('node7-wagons:server:requestOwned')
                        end,
                    },
                },
            })
            storageTargetZones[index] = zoneId
        end
    end
end)

CreateThread(function()
    while true do
        if not targetStarted() then
            removeAllWagonTargets()
            Wait(1500)
        else
            local playerCoords = GetEntityCoords(PlayerPedId())
            local scanDistance = tonumber(Config.Target and Config.Target.wagonScanDistance) or 80.0
            local vehicles = type(GetGamePool) == 'function' and GetGamePool('CVehicle') or {}

            for _, vehicle in ipairs(vehicles or {}) do
                if DoesEntityExist(vehicle) then
                    local state = getWagonState(vehicle)
                    if state and #(GetEntityCoords(vehicle) - playerCoords) <= scanDistance then
                        local networkId = NetworkGetNetworkIdFromEntity(vehicle)
                        if networkId and networkId > 0 and not wagonTargetZones[networkId] then
                            registerWagonTarget(vehicle, true)
                        end
                    end
                end
            end

            Wait(tonumber(Config.Target and Config.Target.wagonDiscoveryInterval) or 1500)
        end
    end
end)

CreateThread(function()
    while true do
        if targetStarted() then
            local playerCoords = GetEntityCoords(PlayerPedId())
            local scanDistance = tonumber(Config.Target and Config.Target.wagonScanDistance) or 80.0
            local stale = {}

            for networkId, entry in pairs(wagonTargetZones) do
                if not entry.entity or not DoesEntityExist(entry.entity)
                    or #(GetEntityCoords(entry.entity) - playerCoords) > (scanDistance + 10.0) then
                    stale[#stale + 1] = networkId
                else
                    registerWagonTarget(entry.entity, false)
                end
            end

            for _, networkId in ipairs(stale) do
                removeWagonTarget(networkId)
            end
        end

        Wait(tonumber(Config.Target and Config.Target.wagonZoneUpdateInterval) or 700)
    end
end)

CreateThread(function()
    local callControl = controlHash(Config.Controls.call) or 0xF3830D8E

    while true do
        Wait(0)
        if IsControlJustReleased(0, callControl) then
            local playerCoords = GetEntityCoords(PlayerPedId())

            if spawnedWagon and DoesEntityExist(spawnedWagon) then
                local wagonDistance = #(playerCoords - GetEntityCoords(spawnedWagon))
                if wagonDistance <= (Config.Call.nearbyDistance or 50.0) then
                    notify('Your wagon is already nearby.', 'info')
                else
                    deleteSpawnedWagon(true)
                    TriggerServerEvent('node7-wagons:server:spawnActive')
                end
            else
                TriggerServerEvent('node7-wagons:server:spawnActive')
            end
        end
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    deleteSpawnedWagon(true)

    if dealerTargetRegistered and dealerPed and DoesEntityExist(dealerPed) and targetStarted() then
        pcall(function()
            exports['ox_target']:removeLocalEntity(dealerPed, 'node7_wagons_dealer')
        end)
    end
    dealerTargetRegistered = false

    if targetStarted() then
        for _, zoneId in pairs(storageTargetZones) do
            pcall(function()
                exports['ox_target']:removeZone(zoneId)
            end)
        end
    end
    storageTargetZones = {}

    removeAllWagonTargets()

    removeBlipSafe(dealerBlip)
    for _, blip in pairs(storageBlips) do
        removeBlipSafe(blip)
    end
    storageBlips = {}
    if dealerPed and DoesEntityExist(dealerPed) then
        DeletePed(dealerPed)
    end
end)
