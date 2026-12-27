# rsg-hotwire documentation

> **For FiveM for GTA V Enhanced only.**

## Overview
Locks the cars the game makes itself (traffic and parked cars) and lets players steal the parked ones: lockpick, then wires. The server decides which car is open or started. The client keeps the locks in place and plays the two games.

## Requirements
rsg-core 2.24.2 or newer (Discord channel `hotwire`) and rsg-inventory (item `lockpick`). Optional: rsg-target (without it a prompt and the E key are used) and rsg-anpr.

## Which vehicles
- Street cars: entity population type 2 to 5, which the game gives to its own traffic. Vehicles made by a script have another type and are left alone, and so is everything with the state bag `rsg_owner`.
- A vehicle that a script made for an NPC and later let go counts as a street car from then on.
- `Config.OpenClasses` lists the vehicle classes that are not locked: bicycles, boats, helicopters, planes and trains.

## A street car
| State bag `rsg_hotwire` | Meaning |
|---|---|
| none | Locked. Lock status 2, set by the game that controls the car, twice a second |
| `open` | The lock was picked. Anybody gets in, but the engine stays off |
| `on` | The wires are connected. The car is never touched again |

- Parked means that nobody sits in it and it stands still. An abandoned car counts too.
- While the lock status has not reached the player's game yet, they are stopped at the door.
- Somebody who sits at the wheel of a locked street car without having opened it (put there by a script) has to connect the wires. When this resource has just started, the car they are driving is free.
- The trunk of a locked street car is closed as well (rsg-inventory checks the lock).
- When this resource stops, the cars that are still locked are opened.

## The games
`Config.Pick`: a marker on a bar, one hit for each pin; `Config.ClassPins` sets other numbers for vehicle classes. Every miss breaks one lockpick. Success keeps it.
`Config.Wires`: a row of `steps` keys to press within `seconds`. The letters shown are the player's own movement keys. A mistake costs a pause of `pause` milliseconds.
Both are drawn by the game, so no page takes the mouse and push-to-talk works.

## Configuration
`shared/config.lua`:
| Option | Purpose |
|---|---|
| `UseTarget` | rsg-target for the lock, or a prompt and the E key |
| `OpenClasses` | Vehicle classes that are never locked |
| `Pick`, `ClassPins` | The lock, the chance of an alarm on a miss, and of a call to the police on success |
| `Wires` | The wires, and the chance of an alarm on a mistake |
| `AlarmSeconds` | How long the car alarm sounds |
| `BlockedJobs` | Jobs that cannot break into cars while working |
| `Police` | Job, blip, how long it stays, and minutes on the rsg-anpr watch list |
| `LogStolen`, `LogReported` | Discord log switches |

## Exports
Server: `Release(entity)` frees a street car (open and ready to drive), `GetState(entity)` returns `open`, `on` or nil.
A resource that wants a player to use a car of the game's own traffic must call `Release` first.

## Other resources
- rsg-chopshop takes street cars; they now have to be picked and hotwired first.
- rsg-getaway: a hotwired street car works for the thief, a locked one does not.
- rsg-cartheft has its own lock and cars and is not changed.

## Database
None. Nothing to import. Nothing is kept after a restart.

## Security
- Distance, routing bucket, job, being alive, not being cuffed or jailed, the lockpick, an empty car and the seat at the wheel are checked on the server. Only street cars are accepted.
- The games run on the client. The server refuses a result that comes faster than a person can play. A cheat could still win every time, or unlock a car it controls itself.

## Notes
- Check in game: locked cars with a driver, motorcycles, the lock and wire animations, the alarm, the keys on the screen, the difficulty.
- Languages: en, de, el, es, fr, ja, nl, pl, pt-br, ro.

## Discord log
Uses the shared webhook system of rsg-core, channel `hotwire`. Set `set rsg_webhook_hotwire "https://discord.com/api/webhooks/..."` (or the default `set rsg_webhook`) in server.cfg. Nothing is sent until a webhook is set.
Events: `reported`, `stolen` (`Config.LogReported`, `Config.LogStolen`). Use `/webhooktest hotwire` to check it.

## 1.0.1: clear of the dashboard
The wires game is drawn above the car dashboard of rsg-hud. `height` in `Config.Wires` and `Config.Pick` moves the games up or down.

## 1.0.2: cuffed players
A cuffed or jailed player cannot pick a lock or connect the wires. The server checks this with rsg-police.

## Support
https://buymeacoffee.com/rexshack · https://rexshack.tebex.store
