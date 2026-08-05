# NODE7 Wagons Recipe

Start in this order:

```cfg
ensure ox_lib
ensure ox_target
ensure oxmysql
ensure node7-core
ensure node7-inventory
ensure node7-menu
ensure node7-wagons
```

Import `recipe/node7-wagons.sql` or allow the resource to create the `node7_wagons` table on first start.

No NODE7 core modification is required. Wagon persistence remains owned by `node7-wagons` and inventory contents remain owned by `node7-inventory`.

`ox_target` is required for dealer, wagon, and storage-yard interactions.


Lockpick dependency:

```cfg
ensure node7-lockpick-minigame
ensure node7-wagons
```
