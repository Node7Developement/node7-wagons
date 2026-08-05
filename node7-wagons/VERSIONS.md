# Version 1.3.6

- Added a direct rear **Put Away Wagon** `ox_target` action for the wagon owner.
- Put-away works without opening a menu and sends the normal NODE7 success/error notifications.
- Server validates ownership, stable wagon ID, model, network entity, and player distance before clearing the spawned mapping.
- Removed **Store Active Wagon** from the dealer management menu so putting away a live wagon is target-only.
- Existing marked wagon-yard storage targets remain available.

# Version 1.3.5

- Removed the incorrect `active = 1` requirement from live rear wagon interactions.
- Storage, lock, unlock, and lockpick now validate the physical networked wagon, stable wagon ID, configured model, database record, and player distance.
- The `active` database flag is now used only for selecting which owned wagon the J call spawns.
- Fixed false `This wagon is not active` notifications on the currently spawned wagon.
- Kept all physical wagon controls as direct `ox_target` actions.

# Version History

## 1.3.4

- Fixed rear ox_target lock/unlock and storage verification after the client/server spawn registration race.
- Recomputes the entity network ID when a target is selected instead of using a stale captured ID.
- Validates the physical wagon by replicated wagon ID, configured model, active database record, and player proximity.
- Synchronizes the current network ID back to the wagon record when the database mapping is missing or stale.
- Keeps locked storage blocked by the authoritative database lock state.

# Versions

## 1.3.2

- Removed the rear **Wagon Actions** menu entirely.
- Added separate rear `ox_target` actions for **Open Wagon Storage**, **Lock Wagon**, **Unlock Wagon**, and **Lockpick Wagon Storage**.
- The storage target remains available and the server returns a NODE7 notification when the wagon is locked or access is denied.
- The database is the single authoritative lock state checked immediately before opening `node7-inventory`.
- Lock and unlock now use explicit server states instead of an ambiguous toggle event.
- Locking a wagon immediately closes its stash for the player who currently has it open.
- Successful lockpicking grants temporary server-validated storage access without changing ownership or permanently unlocking the wagon.
- Removed remote shared-storage menu access; shared keys require using the physical rear target.

## 1.3.1

- Moved wagon storage to a direct rear `ox_target` action.
- Added temporary lockpick access through `node7-lockpick-minigame`.

## 1.3.0

- Added locked-storage validation and nearby NODE7 wagon discovery.

## 1.2.1

- Replaced unreliable wagon entity targeting with an optimized moving rear sphere.

## 1.2.0

- Replaced TextUI interaction loops with `ox_target`.
- Kept **J** as the active-wagon call control.

## 1.1.0

- Removed unsupported `SetNetworkIdCanMigrate` usage.
- Added active wagon calling and public wagon storage yards.

## 1.0.0

- Converted the supplied wagon resource to NODE7.


## 1.3.3

- Direct rear ox_target Lock Wagon / Unlock Wagon actions.
- Robust owner option visibility during player-data loading.
- Strict normalized server lock checks for storage and lockpicking.
