# node7-wagons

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
- `node7-menu` provides the dealer, owned-wagon, shared-wagon, and wagon-action menus.
- `ox_target` provides dealer, wagon-rear, and wagon-yard interactions.
- `ox_lib` provides confirmations and input dialogs.
- `oxmysql` provides independent wagon persistence through `node7_wagons`.

No `node7-core` files are modified.

## Interaction

- Use `ox_target` on the wagon dealer to open the NODE7 wagon menu.
- Press **J** anywhere to call the active wagon near the player.
- Use `ox_target` at the physical rear of the spawned wagon to open storage or wagon actions.
- Use `ox_target` at any marked wagon yard to store the nearby active wagon or manage owned wagons.
- Storage interaction is server-validated against ownership, active wagon ID, network ID, and distance.

## Start order

```cfg
ensure ox_lib
ensure ox_target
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


## Version 1.2.0

- Replaced dealer, rear-wagon, and wagon-yard TextUI polling with `ox_target`.
- Kept **J** as the anywhere active-wagon call control.
- Fixed the wagon remaining unmountable after unlocking by removing the sticky door-lock state and using reversible RedM lock natives.
- Added explicit owner unlock cleanup for failed mount tasks.
- Added target cleanup for despawn, storage, active-wagon replacement, and resource shutdown.
- Reduced client interaction polling to the existing J-key call check only.

## Wagon targeting

The active wagon uses one moving `ox_target` sphere positioned at the physical rear of the model. This avoids unreliable RedM vehicle raycasts and supports carts, coaches, and wagons. The zone updates only after meaningful movement or heading changes.
