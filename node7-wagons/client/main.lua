local Node7Core = exports['node7-core']:GetCoreObject()

local dealerPed
local dealerBlip
local spawnedWagon
local spawnedWagonId
local spawnedWagonName
local wagonBlip
local storageBlips = {}
local wagonLocked = false
local textUiContext
local openingStorage = false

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

local function setTextUi(context, text, icon)
    if textUiContext == context then return end

    if textUiContext then
        lib.hideTextUI()
    end

    textUiContext = context
    if context then
        lib.showTextUI(text, {
            position = Config.Storage.textPosition or 'right-center',
            icon = icon,
        })
    end
end

local function closeTextUi()
    setTextUi(nil)
end

local function removeBlipSafe(blip)
    if blip and DoesBlipExist(blip) then
        RemoveBlip(blip)
    end
end

local function deleteSpawnedWagon(silent)
    closeTextUi()
    removeBlipSafe(wagonBlip)
    wagonBlip = nil

    if spawnedWagon and DoesEntityExist(spawnedWagon) then
        SetEntityAsMissionEntity(spawnedWagon, true, true)
        DeleteVehicle(spawnedWagon)
        if DoesEntityExist(spawnedWagon) then
            DeleteEntity(spawnedWagon)
        end
    end

    spawnedWagon = nil
    spawnedWagonId = nil
    spawnedWagonName = nil
    wagonLocked = false

    if not silent then
        notify('Your wagon was stored.', 'success')
    end
end

local function openMenu(menuData)
    exports['node7-menu']:openMenu(menuData)
end

local function getRearPosition(entity)
    if not entity or entity == 0 or not DoesEntityExist(entity) then return nil end

    local model = GetEntityModel(entity)
    local minDimension = vector3(-1.0, -2.5, -0.5)
    local ok, minDim = pcall(function()
        local minimum = GetModelDimensions(model)
        return minimum
    end)

    if ok and minDim and minDim.y then
        minDimension = minDim
    end

    return GetOffsetFromEntityInWorldCoords(
        entity,
        0.0,
        (tonumber(minDimension.y) or -2.5) - (Config.Storage.rearExtraOffset or 0.8),
        0.25
    )
end

local function wagonNetworkId()
    if not spawnedWagon or not DoesEntityExist(spawnedWagon) then return 0 end
    return NetworkGetNetworkIdFromEntity(spawnedWagon)
end

local function openStorage()
    if openingStorage or not spawnedWagonId then return end
    openingStorage = true
    TriggerServerEvent('node7-wagons:server:openStorage', spawnedWagonId, wagonNetworkId())
    SetTimeout(750, function()
        openingStorage = false
    end)
end

local function openWagonActions()
    if not spawnedWagonId then return end

    local lockLabel = wagonLocked and 'Unlock Wagon' or 'Lock Wagon'
    openMenu({
        title = spawnedWagonName or 'Owned Wagon',
        subtitle = 'Wagon actions',
        categories = {
            {
                label = 'Wagon',
                items = {
                    {
                        header = 'Open Storage',
                        txt = 'Open the persistent wagon inventory.',
                        params = {
                            event = 'node7-wagons:client:openStorage',
                        },
                    },
                    {
                        header = lockLabel,
                        txt = wagonLocked and 'Allow key holders to access this wagon.' or 'Prevent shared-key access.',
                        params = {
                            event = 'node7-wagons:client:toggleLock',
                            args = {
                                wagonid = spawnedWagonId,
                                networkId = wagonNetworkId(),
                            },
                        },
                    },
                },
            },
        },
    })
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
                        header = 'Store Active Wagon',
                        txt = 'Store the spawned wagon at any marked wagon yard.',
                        params = {
                            event = 'node7-wagons:client:requestStore',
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
                        header = 'Access Shared Wagon',
                        txt = 'Open a currently unlocked wagon shared with you.',
                        params = {
                            event = 'node7-wagons:client:requestShared',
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

RegisterNetEvent('node7-wagons:client:openStorage', openStorage)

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

RegisterNetEvent('node7-wagons:client:toggleLock', function(data)
    if type(data) ~= 'table' then return end
    TriggerServerEvent('node7-wagons:server:toggleLock', {
        wagonid = tostring(data.wagonid or ''),
        networkId = tonumber(data.networkId) or 0,
    })
end)

RegisterNetEvent('node7-wagons:client:requestShared', function()
    TriggerServerEvent('node7-wagons:server:requestShared')
end)

RegisterNetEvent('node7-wagons:client:openShared', function(data)
    local wagonid = type(data) == 'table' and tostring(data.wagonid or '') or tostring(data or '')
    if wagonid == '' then return end
    TriggerServerEvent('node7-wagons:server:openShared', wagonid)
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

RegisterNetEvent('node7-wagons:client:sharedList', function(wagons)
    if type(wagons) ~= 'table' or #wagons == 0 then
        notify('No unlocked shared wagons are available.', 'error')
        return
    end

    local items = {}
    for _, wagon in ipairs(wagons) do
        items[#items + 1] = {
            header = wagon.name,
            txt = ('Owner: %s | Storage: %s slots'):format(wagon.ownerName or 'Unknown', wagon.storage),
            params = {
                event = 'node7-wagons:client:openShared',
                args = { wagonid = wagon.wagonid },
            },
        }
    end

    openMenu({
        title = 'Shared Wagons',
        subtitle = 'Unlocked storage shared with you',
        categories = {
            { label = 'Shared', items = items },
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
    wagonLocked = data.locked == true or tonumber(data.locked) == 1
    SetVehicleDoorsLocked(spawnedWagon, wagonLocked and 2 or 1)

    Entity(spawnedWagon).state:set('node7WagonId', spawnedWagonId, true)
    Entity(spawnedWagon).state:set('node7WagonOwner', data.citizenid, true)

    wagonBlip = Citizen.InvokeNative(0x554D9D53F696D002, 1664425300, GetEntityCoords(spawnedWagon))
    SetBlipSprite(wagonBlip, 874255393)
    SetBlipScale(wagonBlip, 0.2)
    Citizen.InvokeNative(0x9CB1A1623062F402, wagonBlip, spawnedWagonName)

    TriggerServerEvent('node7-wagons:server:registerSpawn', spawnedWagonId, networkId)
    SetModelAsNoLongerNeeded(modelHash)
    notify(('%s is ready. Storage is at the rear.'):format(spawnedWagonName), 'success')
end)

RegisterNetEvent('node7-wagons:client:lockState', function(wagonid, locked)
    if wagonid ~= spawnedWagonId then return end
    wagonLocked = locked == true
    if spawnedWagon and DoesEntityExist(spawnedWagon) then
        SetVehicleDoorsLocked(spawnedWagon, wagonLocked and 2 or 1)
    end
    notify(wagonLocked and 'Wagon locked.' or 'Wagon unlocked.', 'success')
end)

RegisterNetEvent('node7-wagons:client:despawn', function(message)
    deleteSpawnedWagon(true)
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

    for index, location in ipairs(Config.StorageLocations or {}) do
        if location.showBlip ~= false then
            local locationCoords = location.coords
            local blip = Citizen.InvokeNative(
                0x554D9D53F696D002,
                1664425300,
                vector3(locationCoords.x, locationCoords.y, locationCoords.z)
            )
            SetBlipSprite(blip, location.blipSprite or Config.Storage.blipSprite)
            SetBlipScale(blip, location.blipScale or Config.Storage.blipScale or 0.2)
            Citizen.InvokeNative(0x9CB1A1623062F402, blip, location.name or 'Wagon Storage')
            storageBlips[index] = blip
        end
    end
end)

CreateThread(function()
    local interact = controlHash(Config.Controls.interact) or 0xCEFD9220
    local actions = controlHash(Config.Controls.actions) or 0x760A9C6F

    while true do
        local waitTime = 500
        local playerPed = PlayerPedId()
        local playerCoords = GetEntityCoords(playerPed)
        local context

        for index, location in ipairs(Config.StorageLocations or {}) do
            local locationCoords = location.coords
            local point = vector3(locationCoords.x, locationCoords.y, locationCoords.z)
            local playerDistance = #(playerCoords - point)

            if playerDistance <= (location.interactDistance or Config.Storage.locationInteractDistance) then
                waitTime = 0
                local wagonAtLocation = false

                if spawnedWagon and DoesEntityExist(spawnedWagon) then
                    local wagonDistance = #(GetEntityCoords(spawnedWagon) - point)
                    wagonAtLocation = wagonDistance <= (location.serviceDistance or Config.Storage.locationServiceDistance)
                end

                context = ('wagon-storage-%s'):format(index)
                if wagonAtLocation then
                    setTextUi(
                        context,
                        ('[%s] Store Wagon  [%s] Manage Wagons'):format(Config.Controls.interact, Config.Controls.actions),
                        'warehouse'
                    )
                    if IsControlJustReleased(0, interact) then
                        TriggerServerEvent('node7-wagons:server:store', spawnedWagonId, wagonNetworkId())
                    elseif IsControlJustReleased(0, actions) then
                        TriggerServerEvent('node7-wagons:server:requestOwned')
                    end
                else
                    setTextUi(
                        context,
                        ('[%s] Manage Wagons  [%s] Call Active Wagon'):format(Config.Controls.actions, Config.Controls.call),
                        'warehouse'
                    )
                    if IsControlJustReleased(0, actions) then
                        TriggerServerEvent('node7-wagons:server:requestOwned')
                    end
                end
                break
            end
        end

        if not context and spawnedWagon and DoesEntityExist(spawnedWagon) then
            local rearCoords = getRearPosition(spawnedWagon)
            if rearCoords then
                local rearDistance = #(playerCoords - rearCoords)
                if rearDistance <= Config.Storage.interactDistance and not IsPedInAnyVehicle(playerPed, false) then
                    waitTime = 0
                    context = 'wagon-rear'
                    setTextUi(
                        context,
                        ('[%s] Open Storage  [%s] Wagon Actions'):format(Config.Controls.interact, Config.Controls.actions),
                        'box-open'
                    )

                    if IsControlJustReleased(0, interact) then
                        openStorage()
                    elseif IsControlJustReleased(0, actions) then
                        openWagonActions()
                    end
                end
            end
        end

        if not context then
            local dealer = Config.Dealer.coords
            local dealerDistance = #(playerCoords - vector3(dealer.x, dealer.y, dealer.z))
            if dealerDistance <= Config.Dealer.interactDistance then
                waitTime = 0
                context = 'wagon-dealer'
                setTextUi(context, ('[%s] Open Wagon Dealer'):format(Config.Controls.interact), 'horse-head')
                if IsControlJustReleased(0, interact) then
                    openDealerMenu()
                end
            end
        end

        if not context and textUiContext then
            closeTextUi()
        end

        Wait(waitTime)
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
    closeTextUi()
    deleteSpawnedWagon(true)
    removeBlipSafe(dealerBlip)
    for _, blip in pairs(storageBlips) do
        removeBlipSafe(blip)
    end
    storageBlips = {}
    if dealerPed and DoesEntityExist(dealerPed) then
        DeletePed(dealerPed)
    end
end)
