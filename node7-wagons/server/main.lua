local Node7Core = exports['node7-core']:GetCoreObject()
local SpawnedBySource = {}

local function debugPrint(message)
    if Config.Debug then
        print(('[node7-wagons] %s'):format(tostring(message)))
    end
end

local function notify(source, message, notificationType)
    Node7Core.Functions.Notify(source, {
        title = 'NODE7 Wagons',
        description = tostring(message),
        type = notificationType or 'info',
        duration = 5000,
    })
end

local function getPlayer(source)
    local player = Node7Core.Functions.GetPlayer(tonumber(source))
    if not player or not player.PlayerData or not player.PlayerData.citizenid then
        return nil
    end
    return player
end

local function getCitizenId(source)
    local player = getPlayer(source)
    return player and player.PlayerData.citizenid or nil, player
end

local function safeJsonArray(value)
    if type(value) == 'table' then return value end
    if type(value) ~= 'string' or value == '' then return {} end
    local ok, decoded = pcall(json.decode, value)
    if not ok or type(decoded) ~= 'table' then return {} end
    return decoded
end

local function hasKey(keys, citizenid)
    for _, keyCitizenId in ipairs(keys or {}) do
        if tostring(keyCitizenId) == tostring(citizenid) then
            return true
        end
    end
    return false
end

local function findWagonConfig(model)
    for _, wagon in ipairs(Config.Wagons) do
        if wagon.model == model then return wagon end
    end
    return nil
end

local function sanitizeName(value)
    local name = tostring(value or '')
    name = name:gsub('[%c]', ''):gsub('^%s+', ''):gsub('%s+$', '')
    if #name > 32 then name = name:sub(1, 32) end
    return name
end

local function getEntityFromNetworkId(networkId)
    networkId = tonumber(networkId) or 0
    if networkId <= 0 then return nil end

    local ok, entity = pcall(NetworkGetEntityFromNetworkId, networkId)
    if not ok or not entity or entity == 0 or not DoesEntityExist(entity) then
        return nil
    end
    return entity
end

local function isPlayerNearEntity(source, networkId, maximumDistance)
    local entity = getEntityFromNetworkId(networkId)
    if not entity then return false end

    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end

    return #(GetEntityCoords(ped) - GetEntityCoords(entity)) <= maximumDistance
end

local function isEntityNearDealer(networkId, maximumDistance)
    local entity = getEntityFromNetworkId(networkId)
    if not entity then return false end

    local dealer = Config.Dealer.coords
    return #(GetEntityCoords(entity) - vector3(dealer.x, dealer.y, dealer.z)) <= maximumDistance
end

local function isPlayerNearDealer(source, maximumDistance)
    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end

    local dealer = Config.Dealer.coords
    return #(GetEntityCoords(ped) - vector3(dealer.x, dealer.y, dealer.z)) <= maximumDistance
end

local function isAtWagonStorage(source, networkId)
    local entity = getEntityFromNetworkId(networkId)
    if not entity then return false end

    local ped = GetPlayerPed(source)
    if not ped or ped == 0 then return false end

    local playerCoords = GetEntityCoords(ped)
    local wagonCoords = GetEntityCoords(entity)

    for _, location in ipairs(Config.StorageLocations or {}) do
        local coords = location.coords
        local point = vector3(coords.x, coords.y, coords.z)
        local playerMaximum = tonumber(location.serviceDistance) or tonumber(Config.Storage.locationServiceDistance) or 14.0
        local wagonMaximum = tonumber(location.serviceDistance) or tonumber(Config.Storage.locationServiceDistance) or 14.0

        if #(playerCoords - point) <= playerMaximum and #(wagonCoords - point) <= wagonMaximum then
            return true, location.name or 'Wagon Storage'
        end
    end

    return false
end

local function inventoryIdentifier(wagonid)
    return ('wagon-%s'):format(tostring(wagonid))
end

local function openWagonInventory(source, wagon)
    exports['node7-inventory']:OpenInventory(source, inventoryIdentifier(wagon.wagonid), {
        label = ('%s Storage'):format(wagon.name or 'Wagon'),
        maxweight = tonumber(wagon.weight) or 500000,
        slots = tonumber(wagon.storage) or 50,
    })
end

local function createSchema()
    MySQL.query.await([[
        CREATE TABLE IF NOT EXISTS `node7_wagons` (
            `id` BIGINT UNSIGNED NOT NULL AUTO_INCREMENT,
            `citizenid` VARCHAR(50) NOT NULL,
            `wagonid` VARCHAR(16) NOT NULL,
            `model` VARCHAR(64) NOT NULL,
            `name` VARCHAR(64) NOT NULL,
            `storage` INT UNSIGNED NOT NULL DEFAULT 50,
            `weight` INT UNSIGNED NOT NULL DEFAULT 500000,
            `active` TINYINT(1) NOT NULL DEFAULT 0,
            `network_id` INT UNSIGNED NOT NULL DEFAULT 0,
            `locked` TINYINT(1) NOT NULL DEFAULT 0,
            `keys` LONGTEXT NOT NULL,
            `created_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
            `updated_at` TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
            PRIMARY KEY (`id`),
            UNIQUE KEY `node7_wagons_wagonid_unique` (`wagonid`),
            KEY `node7_wagons_citizenid_index` (`citizenid`),
            KEY `node7_wagons_active_index` (`citizenid`, `active`)
        ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci
    ]])

    MySQL.update.await('UPDATE `node7_wagons` SET `network_id` = 0')
end

local function generateWagonId()
    local characters = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789'

    for _ = 1, 20 do
        local id = {}
        for index = 1, 8 do
            local position = math.random(1, #characters)
            id[index] = characters:sub(position, position)
        end

        local candidate = table.concat(id)
        local exists = MySQL.scalar.await('SELECT 1 FROM `node7_wagons` WHERE `wagonid` = ? LIMIT 1', { candidate })
        if not exists then return candidate end
    end

    return ('W%s'):format(os.time())
end

CreateThread(function()
    while GetResourceState('oxmysql') ~= 'started' do Wait(250) end
    createSchema()
    print('[node7-wagons] Database ready.')
end)

RegisterNetEvent('node7-wagons:server:buy', function(name, model)
    local source = source
    local citizenid, player = getCitizenId(source)
    if not citizenid then return end
    if not isPlayerNearDealer(source, Config.Dealer.serviceDistance) then
        notify(source, 'You must be at the wagon dealer.', 'error')
        return
    end

    local wagonConfig = findWagonConfig(tostring(model or ''))
    local wagonName = sanitizeName(name)
    if not wagonConfig or wagonName == '' then
        notify(source, 'Invalid wagon purchase.', 'error')
        return
    end

    local ownedCount = tonumber(MySQL.scalar.await(
        'SELECT COUNT(*) FROM `node7_wagons` WHERE `citizenid` = ?',
        { citizenid }
    )) or 0

    if ownedCount >= Config.MaxOwnedWagons then
        notify(source, ('You can own a maximum of %s wagons.'):format(Config.MaxOwnedWagons), 'error')
        return
    end

    if (player.Functions.GetMoney('cash') or 0) < wagonConfig.price then
        notify(source, ('$%s cash is required.'):format(wagonConfig.price), 'error')
        return
    end

    local removed, removeError = player.Functions.RemoveMoney('cash', wagonConfig.price, 'node7-wagons-purchase')
    if not removed then
        notify(source, removeError or 'The payment could not be completed.', 'error')
        return
    end

    local wagonid = generateWagonId()
    local success = MySQL.transaction.await({
        {
            query = 'UPDATE `node7_wagons` SET `active` = 0 WHERE `citizenid` = ?',
            values = { citizenid },
        },
        {
            query = [[
                INSERT INTO `node7_wagons`
                    (`citizenid`, `wagonid`, `model`, `name`, `storage`, `weight`, `active`, `keys`)
                VALUES (?, ?, ?, ?, ?, ?, 1, ?)
            ]],
            values = {
                citizenid,
                wagonid,
                wagonConfig.model,
                wagonName,
                wagonConfig.storage,
                wagonConfig.weight,
                '[]',
            },
        },
    })

    if not success then
        player.Functions.AddMoney('cash', wagonConfig.price, 'node7-wagons-purchase-refund')
        notify(source, 'The wagon could not be saved. Your payment was refunded.', 'error')
        return
    end

    notify(source, ('You purchased %s. Press J anywhere to call it.'):format(wagonName), 'success')
end)

RegisterNetEvent('node7-wagons:server:requestOwned', function()
    local source = source
    local citizenid = getCitizenId(source)
    if not citizenid then return end

    local wagons = MySQL.query.await([[
        SELECT `wagonid`, `name`, `storage`, `weight`, `active`, `locked`
        FROM `node7_wagons`
        WHERE `citizenid` = ?
        ORDER BY `active` DESC, `created_at` ASC
    ]], { citizenid }) or {}

    TriggerClientEvent('node7-wagons:client:ownedList', source, wagons)
end)

RegisterNetEvent('node7-wagons:server:activate', function(data)
    local source = source
    local citizenid = getCitizenId(source)
    local wagonid = type(data) == 'table' and tostring(data.wagonid or '') or tostring(data or '')
    if not citizenid or wagonid == '' then return end

    local ownsWagon = MySQL.scalar.await(
        'SELECT 1 FROM `node7_wagons` WHERE `citizenid` = ? AND `wagonid` = ? LIMIT 1',
        { citizenid, wagonid }
    )
    if not ownsWagon then
        notify(source, 'That wagon does not belong to you.', 'error')
        return
    end

    local success = MySQL.transaction.await({
        {
            query = 'UPDATE `node7_wagons` SET `active` = 0, `network_id` = 0 WHERE `citizenid` = ?',
            values = { citizenid },
        },
        {
            query = 'UPDATE `node7_wagons` SET `active` = 1 WHERE `citizenid` = ? AND `wagonid` = ?',
            values = { citizenid, wagonid },
        },
    })

    if not success then
        notify(source, 'The active wagon could not be changed.', 'error')
        return
    end

    SpawnedBySource[source] = nil
    TriggerClientEvent('node7-wagons:client:forceReplace', source)
    notify(source, 'Active wagon updated. Press J anywhere to call it.', 'success')
end)

RegisterNetEvent('node7-wagons:server:spawnActive', function()
    local source = source
    local citizenid = getCitizenId(source)
    if not citizenid then return end

    local wagon = MySQL.single.await([[
        SELECT `citizenid`, `wagonid`, `model`, `name`, `storage`, `weight`, `locked`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid })

    if not wagon then
        notify(source, 'You do not have an active wagon.', 'error')
        return
    end

    TriggerClientEvent('node7-wagons:client:spawn', source, wagon)
end)

RegisterNetEvent('node7-wagons:server:registerSpawn', function(wagonid, networkId)
    local source = source
    local citizenid = getCitizenId(source)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if not citizenid or wagonid == '' or networkId <= 0 then return end

    local updated = MySQL.update.await([[
        UPDATE `node7_wagons`
        SET `network_id` = ?
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
    ]], { networkId, citizenid, wagonid })

    if updated and updated > 0 then
        SpawnedBySource[source] = { wagonid = wagonid, networkId = networkId }
    end
end)

RegisterNetEvent('node7-wagons:server:openStorage', function(wagonid, networkId)
    local source = source
    local citizenid = getCitizenId(source)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if not citizenid or wagonid == '' then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `name`, `storage`, `weight`, `network_id`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid, wagonid })

    if not wagon or tonumber(wagon.network_id) ~= networkId then
        notify(source, 'The wagon could not be verified.', 'error')
        return
    end

    if not isPlayerNearEntity(source, networkId, Config.Storage.serverDistance) then
        notify(source, 'Move to the rear of your wagon.', 'error')
        return
    end

    openWagonInventory(source, wagon)
end)

RegisterNetEvent('node7-wagons:server:toggleLock', function(data)
    local source = source
    local citizenid = getCitizenId(source)
    local wagonid = type(data) == 'table' and tostring(data.wagonid or '') or ''
    local networkId = type(data) == 'table' and tonumber(data.networkId) or 0
    if not citizenid or wagonid == '' then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `locked`, `network_id`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid, wagonid })

    if not wagon or tonumber(wagon.network_id) ~= networkId then return end
    if not isPlayerNearEntity(source, networkId, Config.Storage.serverDistance) then return end

    local locked = tonumber(wagon.locked) == 1
    local newValue = locked and 0 or 1
    MySQL.update.await('UPDATE `node7_wagons` SET `locked` = ? WHERE `citizenid` = ? AND `wagonid` = ?', {
        newValue,
        citizenid,
        wagonid,
    })

    TriggerClientEvent('node7-wagons:client:lockState', source, wagonid, newValue == 1)
end)

RegisterNetEvent('node7-wagons:server:store', function(wagonid, networkId)
    local source = source
    local citizenid = getCitizenId(source)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if not citizenid or wagonid == '' then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `network_id`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid, wagonid })

    if not wagon or tonumber(wagon.network_id) ~= networkId then
        notify(source, 'The wagon could not be verified.', 'error')
        return
    end

    local atStorage = isAtWagonStorage(source, networkId)
    if not atStorage then
        notify(source, 'Park the wagon inside a marked wagon storage yard before storing it.', 'error')
        return
    end

    MySQL.update.await('UPDATE `node7_wagons` SET `network_id` = 0 WHERE `citizenid` = ? AND `wagonid` = ?', {
        citizenid,
        wagonid,
    })
    SpawnedBySource[source] = nil
    TriggerClientEvent('node7-wagons:client:despawn', source, 'Your wagon was stored.')
end)

RegisterNetEvent('node7-wagons:server:sell', function(wagonid, networkId)
    local source = source
    local citizenid, player = getCitizenId(source)
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0
    if not citizenid or wagonid == '' then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `model`, `name`, `network_id`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid, wagonid })

    if not wagon or tonumber(wagon.network_id) ~= networkId then
        notify(source, 'The wagon could not be verified.', 'error')
        return
    end

    if not isPlayerNearDealer(source, Config.Dealer.serviceDistance) or not isEntityNearDealer(networkId, Config.Dealer.serviceDistance) then
        notify(source, 'Park the wagon beside the dealer before selling it.', 'error')
        return
    end

    local wagonConfig = findWagonConfig(wagon.model)
    if not wagonConfig then
        notify(source, 'The wagon price is not configured.', 'error')
        return
    end

    local salePrice = math.floor((wagonConfig.price * Config.SellPercent) + 0.5)
    local deleted = MySQL.update.await('DELETE FROM `node7_wagons` WHERE `citizenid` = ? AND `wagonid` = ?', {
        citizenid,
        wagonid,
    })

    if not deleted or deleted < 1 then
        notify(source, 'The wagon could not be sold.', 'error')
        return
    end

    exports['node7-inventory']:DeleteInventory(inventoryIdentifier(wagonid))
    MySQL.update.await('DELETE FROM `inventories` WHERE `identifier` = ?', { inventoryIdentifier(wagonid) })
    player.Functions.AddMoney('cash', salePrice, 'node7-wagons-sale')
    SpawnedBySource[source] = nil
    TriggerClientEvent('node7-wagons:client:despawn', source, ('You sold %s for $%s.'):format(wagon.name, salePrice))
end)

RegisterNetEvent('node7-wagons:server:shareKey', function(targetSource)
    local source = source
    local citizenid, player = getCitizenId(source)
    local targetCitizenid, targetPlayer = getCitizenId(tonumber(targetSource))
    if not citizenid or not targetCitizenid or not targetPlayer then
        notify(source, 'No online player was found with that server ID.', 'error')
        return
    end
    if citizenid == targetCitizenid then
        notify(source, 'You cannot share a wagon key with yourself.', 'error')
        return
    end
    if not isPlayerNearDealer(source, Config.Dealer.serviceDistance) then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `name`, `keys`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid })

    if not wagon then
        notify(source, 'You do not have an active wagon.', 'error')
        return
    end

    local keys = safeJsonArray(wagon.keys)
    if hasKey(keys, targetCitizenid) then
        notify(source, 'That character already has a wagon key.', 'error')
        return
    end

    keys[#keys + 1] = targetCitizenid
    MySQL.update.await('UPDATE `node7_wagons` SET `keys` = ? WHERE `citizenid` = ? AND `wagonid` = ?', {
        json.encode(keys),
        citizenid,
        wagon.wagonid,
    })

    local targetName = targetPlayer.Functions.GetName and targetPlayer.Functions.GetName() or targetCitizenid
    local ownerName = player.Functions.GetName and player.Functions.GetName() or citizenid
    notify(source, ('Wagon key shared with %s.'):format(targetName), 'success')
    notify(tonumber(targetSource), ('%s shared a key to %s with you.'):format(ownerName, wagon.name), 'success')
end)

RegisterNetEvent('node7-wagons:server:revokeKeys', function()
    local source = source
    local citizenid = getCitizenId(source)
    if not citizenid then return end
    if not isPlayerNearDealer(source, Config.Dealer.serviceDistance) then return end

    local updated = MySQL.update.await([[
        UPDATE `node7_wagons`
        SET `keys` = ?
        WHERE `citizenid` = ? AND `active` = 1
    ]], { '[]', citizenid })

    if not updated or updated < 1 then
        notify(source, 'You do not have an active wagon.', 'error')
        return
    end

    notify(source, 'All shared wagon keys were revoked.', 'success')
end)

RegisterNetEvent('node7-wagons:server:requestShared', function()
    local source = source
    local citizenid = getCitizenId(source)
    if not citizenid then return end

    local rows = MySQL.query.await([[
        SELECT `wagonid`, `name`, `storage`, `weight`, `locked`, `keys`, `citizenid`
        FROM `node7_wagons`
        WHERE `locked` = 0
    ]]) or {}

    local shared = {}
    for _, wagon in ipairs(rows) do
        local keys = safeJsonArray(wagon.keys)
        if hasKey(keys, citizenid) then
            local owner = Node7Core.Functions.GetPlayerByCitizenId(wagon.citizenid)
            local ownerName = owner and owner.Functions.GetName and owner.Functions.GetName() or wagon.citizenid
            shared[#shared + 1] = {
                wagonid = wagon.wagonid,
                name = wagon.name,
                storage = wagon.storage,
                weight = wagon.weight,
                ownerName = ownerName,
            }
        end
    end

    TriggerClientEvent('node7-wagons:client:sharedList', source, shared)
end)

RegisterNetEvent('node7-wagons:server:openShared', function(data)
    local source = source
    local citizenid = getCitizenId(source)
    local wagonid = type(data) == 'table' and tostring(data.wagonid or '') or tostring(data or '')
    if not citizenid or wagonid == '' then return end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `name`, `storage`, `weight`, `locked`, `keys`
        FROM `node7_wagons`
        WHERE `wagonid` = ?
        LIMIT 1
    ]], { wagonid })

    if not wagon or tonumber(wagon.locked) == 1 or not hasKey(safeJsonArray(wagon.keys), citizenid) then
        notify(source, 'You no longer have access to that wagon.', 'error')
        return
    end

    openWagonInventory(source, wagon)
end)

RegisterNetEvent('node7-wagons:server:trade', function(targetSource, wagonid, networkId)
    local source = source
    local citizenid = getCitizenId(source)
    local targetCitizenid, targetPlayer = getCitizenId(tonumber(targetSource))
    wagonid = tostring(wagonid or '')
    networkId = tonumber(networkId) or 0

    if not citizenid or not targetCitizenid or not targetPlayer then
        notify(source, 'No online player was found with that server ID.', 'error')
        return
    end
    if citizenid == targetCitizenid then
        notify(source, 'You cannot trade a wagon to yourself.', 'error')
        return
    end

    local wagon = MySQL.single.await([[
        SELECT `wagonid`, `name`, `network_id`
        FROM `node7_wagons`
        WHERE `citizenid` = ? AND `wagonid` = ? AND `active` = 1
        LIMIT 1
    ]], { citizenid, wagonid })

    if not wagon or tonumber(wagon.network_id) ~= networkId then
        notify(source, 'The wagon could not be verified.', 'error')
        return
    end

    if not isPlayerNearDealer(source, Config.Dealer.serviceDistance) or not isEntityNearDealer(networkId, Config.Dealer.serviceDistance) then
        notify(source, 'Park the wagon beside the dealer before trading it.', 'error')
        return
    end

    local targetCount = tonumber(MySQL.scalar.await(
        'SELECT COUNT(*) FROM `node7_wagons` WHERE `citizenid` = ?',
        { targetCitizenid }
    )) or 0
    if targetCount >= Config.MaxOwnedWagons then
        notify(source, 'The receiving character already owns the maximum number of wagons.', 'error')
        return
    end

    MySQL.update.await('UPDATE `node7_wagons` SET `active` = 0 WHERE `citizenid` = ?', { targetCitizenid })
    local updated = MySQL.update.await([[
        UPDATE `node7_wagons`
        SET `citizenid` = ?, `active` = 1, `network_id` = 0, `locked` = 0, `keys` = ?
        WHERE `citizenid` = ? AND `wagonid` = ?
    ]], { targetCitizenid, '[]', citizenid, wagonid })

    if not updated or updated < 1 then
        notify(source, 'The wagon trade failed.', 'error')
        return
    end

    SpawnedBySource[source] = nil
    TriggerClientEvent('node7-wagons:client:despawn', source, 'The wagon was traded successfully.')
    notify(tonumber(targetSource), ('You received %s. It is now your active wagon.'):format(wagon.name), 'success')
end)

AddEventHandler('playerDropped', function()
    local source = source
    local spawned = SpawnedBySource[source]
    SpawnedBySource[source] = nil

    if spawned then
        MySQL.update('UPDATE `node7_wagons` SET `network_id` = 0 WHERE `wagonid` = ?', { spawned.wagonid })
    end
end)

AddEventHandler('onResourceStop', function(resourceName)
    if resourceName ~= GetCurrentResourceName() then return end
    MySQL.update('UPDATE `node7_wagons` SET `network_id` = 0')
end)
