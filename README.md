[README.md](https://github.com/user-attachments/files/30764951/README.md)
# node7-wagons








<img width="1042" height="977" alt="ownedwagonsssssssbitchhhhhhhh" src="https://github.com/user-attachments/assets/feec21df-22ec-4109-87b0-f8fe260af5f4" />



<img width="1918" height="999" alt="ownedwagonssss" src="https://github.com/user-attachments/assets/8580cfaa-278f-48cb-8099-5546d0b42ea6" />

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
- `node7-menu` is retained only for dealer and owned-wagon management screens; live wagon interactions never use it.
- `ox_target` provides dealer, wagon-rear, wagon-yard, and lockpick interactions.
- `node7-lockpick-minigame` handles locked-wagon break-in attempts.
- `ox_lib` provides confirmations and input dialogs.
- `oxmysql` provides independent wagon persistence through `node7_wagons`.

No `node7-core` files are modified.

## Interaction

- Use `ox_target` on the wagon dealer to open the NODE7 wagon menu.
- Press **J** anywhere to call the active wagon near the player.
- Use `ox_target` at the physical rear of the wagon for **Open Wagon Storage**, **Lock Wagon**, **Unlock Wagon**, **Put Away Wagon**, and **Lockpick Wagon Storage**. There is no rear wagon-actions menu.
- Owners can use the rear **Put Away Wagon** target anywhere. Marked wagon yards still provide storage and owned-wagon management targets.
- Storage interaction is server-validated against wagon ID, network ID, distance, ownership/shared keys, the authoritative database lock state, and temporary lockpick access.
- Locked storage cannot be opened by the owner or shared key holders until it is unlocked.
- Non-owners can target a locked wagon at the rear and complete the lockpick minigame for temporary storage access.

## Start order

```cfg
ensure ox_lib
ensure ox_target
ensure oxmysql
ensure node7-core
ensure node7-inventory
ensure node7-menu
ensure node7-lockpick-minigame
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


## Version 1.3.0

- Locked wagon storage is now blocked server-side for everyone, including the owner.
- Added rear **Lockpick Wagon Storage** targeting for non-owners.
- Integrated `node7-lockpick-minigame` using its callback export.
- Successful lockpicks grant temporary, server-authorized storage access without changing ownership or permanently unlocking the wagon.
- Added nearby networked NODE7 wagon discovery so other players can target spawned wagons and carts.
- Rear target zones update only on the existing optimized interval and only for NODE7 wagons within range.

## Version 1.3.2

- Rear live-wagon interactions are `ox_target` only.
- Removed the rear Wagon Actions menu.
- Locked storage is denied server-side before `node7-inventory` opens.
- Locking closes the wagon stash for its current opener.
- Lockpicking uses `node7-lockpick-minigame` and grants temporary access only.


## Version 1.3.3

- Rear **Lock Wagon** and **Unlock Wagon** controls are direct `ox_target` actions for the owner.
- Removed brittle client ownership gating by using the active wagon ID as a loading-safe ownership fallback.
- Normalized boolean, numeric, and string database lock values so a locked wagon can never be treated as unlocked.
- Storage remains a separate rear `ox_target` action and is rejected server-side while locked.
- Non-owners use the separate rear lockpick target; live wagon lock/storage controls do not use `node7-menu`.

## Version 1.3.4

Fixes stale wagon network-ID verification for rear ox_target storage, Lock Wagon, Unlock Wagon, and lockpicking. The selected entity's current network ID is now used and safely synchronized after the client/server registration race.

## Live wagon identity

Rear `ox_target` interactions do not depend on the `active` selection column. That flag only chooses the wagon spawned by the J call. Live storage, lock, unlock, and lockpick actions verify the physical networked wagon and its stable NODE7 wagon ID.

