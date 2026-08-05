[README.md](https://github.com/user-attachments/files/30753902/README.md)
# node7-wagons




<img width="1912" height="1074" alt="storageownedwagons" src="https://github.com/user-attachments/assets/edfc0df1-cac1-4563-8ad3-930397d96518" />




NODE7 wagon ownership, purchasing, persistent storage, locking, shared keys, trading, selling, and dealer management for RedM.

Converted from the supplied `st-wagons` package for the NODE7 framework. The original top-level runtime structure is retained:

```text
node7-wagons/
├── fxmanifest.lua
├── config.lua
├── playerwagons.sql
├── client/main.lua
├── server/main.lua
└── ST-IMAGES/
```

## Integrations

- `node7-core` provides player data, citizen IDs, money, and notifications.
- `node7-inventory` provides persistent `wagon-<wagonid>` storage.
- `node7-menu` provides the dealer, owned-wagon, shared-wagon, and rear action menus.
- `ox_lib` provides the dealer/rear TextUI, confirmations, and input dialogs.
- `oxmysql` provides independent wagon persistence through `node7_wagons`.

No `node7-core` files are modified.

## Interaction

- Approach the wagon dealer and press **E** to open the NODE7 wagon menu.
- Press **J** anywhere to call the active wagon.
- Walk to the physical rear of your owned wagon:
  - **E** opens persistent `node7-inventory` storage.
  - **G** opens wagon actions in `node7-menu`.
- Storage interaction is server-validated against ownership, active wagon ID, network ID, and distance.

## Start order

```cfg
ensure ox_lib
ensure oxmysql
ensure node7-core
ensure node7-inventory
ensure node7-menu
ensure node7-wagons
```

The resource creates `node7_wagons` automatically. `playerwagons.sql` and `recipe/node7-wagons.sql` are included for recipe/manual imports.

## Upstream attribution

The supplied source identifies `st-wagons` as an ST-Resources adaptation of `jp-wagons` by JackP. This NODE7 conversion preserves that attribution and does not claim ownership of upstream work.


## Version 1.1.0

- Fixed RedM runtime error caused by the unavailable `SetNetworkIdCanMigrate` Lua global.
- Active-wagon selection now uses a client relay before the server event, matching `node7-menu` argument handling.
- Active wagons can be called from anywhere and spawn near the player.
- Added marked wagon storage yards in Valentine, Rhodes, Saint Denis, Blackwater, Strawberry, Emerald Ranch, Annesburg, Van Horn, Armadillo, and Tumbleweed.
- Spawned wagons can be stored at any configured wagon yard.
- Owned-wagon management is available at every storage yard.
