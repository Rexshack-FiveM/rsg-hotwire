# rsg-hotwire

> **For FiveM for GTA V Enhanced only.** Not tested on a live server.

Every NPC car is locked. A parked one can be opened with a lockpick and started by connecting the wires.

1. **Get lockpicks.** YouTool sells them, and the workbench makes them from scrap metal.
2. **Pick the lock.** Stand at a parked, empty car and use the target (hold Left Alt), option "Pick the lock". A marker runs along a bar: press `E` while it is in the light part, once for each pin. Most cars have 3 pins, sports cars 4, super cars and emergency vehicles 5. A miss breaks the lockpick and can set off the alarm. `X` stops.
3. **Connect the wires.** Sit at the wheel and press `E`. Press the six keys on the screen (the movement keys) from left to right within 6 seconds. A mistake can set off the alarm; just try again. After that the car drives like any other and stays open.

**Cars with somebody in them stay locked.** They cannot be opened with a lockpick, and the driver cannot be pulled out.

Player cars, job cars and cars of other resources (car theft orders, heists, races, garages) are not touched. Bicycles, boats, helicopters and planes stay open, as in the normal game.

## Install
1. Requires rsg-core 2.24.2 or newer (Discord channel) and rsg-inventory (the item `lockpick`, which it already has). rsg-target and rsg-anpr are used when they run.
2. Add `ensure rsg-hotwire` to server.cfg after rsg-core and rsg-inventory.
3. No tables and no new items.

Settings: `shared/config.lua`. Language: `setr rsg_locale "en"` (en, de, el, es, fr, ja, nl, pl, pt-br, ro).

See DOCS.md for details.

## Police
When an alarm goes off or somebody sees the theft, everybody working as police gets the car, the plate, the area and a blip for 2 minutes. With rsg-anpr the plate is on the watch list for 20 minutes. Whoever is working as police or medic cannot break into cars.

## Discord log
Uses the shared webhook system of rsg-core, channel `hotwire`. Set `set rsg_webhook_hotwire "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Logged: thefts the police were told about (`Config.LogReported`) and, off by default, every hotwired car (`Config.LogStolen`).

## 1.0.1: clear of the dashboard
The wires game is drawn above the car dashboard of rsg-hud. `height` in `Config.Wires` and `Config.Pick` moves the games up or down.

## 1.0.2: cuffed players
A cuffed or jailed player cannot pick a lock or connect the wires. The server checks this with rsg-police.

## Support
- https://buymeacoffee.com/rexshack
- https://rexshack.tebex.store

## License
Copyright (C) 2026 RexShack. Released under the [GNU General Public License v3.0](LICENSE) (GPLv3).
