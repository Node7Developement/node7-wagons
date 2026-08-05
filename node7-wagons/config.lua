Config = {}

Config.Debug = false
Config.MaxOwnedWagons = 8
Config.SellPercent = 1.0

Config.Dealer = {
    model = 'U_M_M_BwmStablehand_01',
    coords = vector4(-1811.048, -556.9874, 155.98309, 253.00506),
    serviceDistance = 12.0,
    showBlip = true,
    blipName = 'Wagon Store',
    blipSprite = -1236452613,
}

Config.Storage = {
    serverDistance = 5.0,
    locationServiceDistance = 14.0,
    blipSprite = -1236452613,
    blipScale = 0.2,
}

Config.PutAway = {
    -- Direct rear ox_target put-away works anywhere for the wagon owner.
    -- The server still validates ownership, wagon identity, entity existence, and distance.
    serverDistance = 6.0,
}


Config.Target = {
    dealerDistance = 2.5,

    -- RedM wagon/cart entity raycasts are inconsistent with ox_target. The
    -- resource therefore maintains one lightweight moving sphere at the actual
    -- rear of the active wagon instead of registering the vehicle entity.
    wagonDistance = 3.0,
    wagonZoneRadius = 1.65,
    wagonRearFallback = -2.2,
    wagonRearExtra = 0.35,
    wagonRearHeight = 0.45,
    wagonZoneUpdateInterval = 700,
    wagonDiscoveryInterval = 1500,
    wagonScanDistance = 80.0,
    wagonZoneMoveThreshold = 0.65,
    wagonZoneHeadingThreshold = 8.0,
    drawWagonSprite = true,

    storageZoneRadius = 2.5,
    storageDistance = 3.0,
    drawStorageSprite = true,
}

Config.Call = {
    spawnDistance = 12.0,
    nearbyDistance = 50.0,
}


Config.Lockpick = {
    difficulty = 'normal',
    accessSeconds = 60,
    attemptTimeout = 90,
    cooldownSeconds = 10,
}

-- Public wagon yards. Players can store a spawned owned wagon at any of these
-- locations and manage which owned wagon is active.
Config.StorageLocations = {
    { name = 'Valentine Wagon Yard', coords = vector3(-365.63, 791.19, 116.18) },
    { name = 'Rhodes Wagon Yard', coords = vector3(1321.76, -1328.64, 77.88) },
    { name = 'Saint Denis Wagon Yard', coords = vector3(2502.52, -1442.04, 46.31) },
    { name = 'Blackwater Wagon Yard', coords = vector3(-873.62, -1369.64, 43.53) },
    { name = 'Strawberry Wagon Yard', coords = vector3(-1818.37, -568.24, 155.98) },
    { name = 'Emerald Ranch Wagon Yard', coords = vector3(1412.59, 268.71, 89.62) },
    { name = 'Annesburg Wagon Yard', coords = vector3(2934.84, 1285.66, 44.65) },
    { name = 'Van Horn Wagon Yard', coords = vector3(2966.18, 570.23, 44.49) },
    { name = 'Armadillo Wagon Yard', coords = vector3(-3708.07, -2565.33, -13.74) },
    { name = 'Tumbleweed Wagon Yard', coords = vector3(-5514.16, -3041.20, -2.39) },
}

Config.Controls = {
    call = 'J',
}

Config.Wagons = {
    { model = 'cart01', name = 'Cart 1', price = 25, storage = 150, weight = 500000 },
    { model = 'cart02', name = 'Cart 2', price = 50, storage = 225, weight = 500000 },
    { model = 'cart03', name = 'Cart 3', price = 75, storage = 275, weight = 500000 },
    { model = 'cart04', name = 'Cart 4', price = 120, storage = 350, weight = 500000 },
    { model = 'cart05', name = 'Cart 5', price = 200, storage = 450, weight = 500000 },
    { model = 'cart06', name = 'Cart 6', price = 350, storage = 525, weight = 500000 },
    { model = 'cart07', name = 'Cart 7', price = 600, storage = 650, weight = 500000 },
    { model = 'cart08', name = 'Cart 8', price = 1200, storage = 1000, weight = 1000000 },
    { model = 'coach2', name = 'Luxury Coach II', price = 2500, storage = 1200, weight = 2000000 },
    { model = 'coach3', name = 'Luxury Coach III', price = 5000, storage = 1400, weight = 2000000 },
    { model = 'coach4', name = 'Luxury Coach IV', price = 10000, storage = 1600, weight = 2500000 },
    { model = 'coach5', name = 'Luxury Coach V', price = 20000, storage = 1800, weight = 2500000 },
    { model = 'coach6', name = 'Luxury Coach VI', price = 50000, storage = 2000, weight = 3000000 },
}
