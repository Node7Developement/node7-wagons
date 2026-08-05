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
