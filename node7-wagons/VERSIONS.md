# 1.2.1

- Replaced unreliable RedM wagon/cart local-entity targeting with a moving rear ox_target sphere.
- Rear target position now uses each wagon model's dimensions with a safe fallback.
- Target zone only rebuilds after meaningful movement or rotation for lower client overhead.
- Storage and wagon-action options now work consistently across carts, coaches, and wagons.

# Versions

## 1.0.0

- Renamed and converted `st-wagons` to `node7-wagons`.
- Removed RSG Core, RSG Inventory, RSG Menu, BLN Notify, and ox_target dependencies.
- Added NODE7 core money, player, citizen ID, and notification integration.
- Added NODE7 menu dealer, purchase, owned-wagon, shared-wagon, and rear action menus.
- Added ox_lib TextUI at the physical rear of the owned wagon.
- Added persistent node7-inventory storage under `wagon-<wagonid>`.
- Added server-side ownership, distance, active-wagon, and network-entity validation.
- Added independent `node7_wagons` persistence and recipe package files.

## 1.1.0
- Removed unsupported SetNetworkIdCanMigrate call.
- Fixed active wagon selection relay.
- Added anywhere wagon calling and ten storage yards.


## 1.2.0
- Replaced TextUI interaction loops with ox_target entity and sphere-zone interactions.
- Kept J as the active wagon call control.
- Reworked physical lock handling so unlocking restores wagon/cart mounting.
- Added target registration and cleanup for spawned wagons, the dealer, and storage yards.
- Added ox_target to the manifest and recipe start order.
