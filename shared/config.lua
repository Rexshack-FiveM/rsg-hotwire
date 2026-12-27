Config = {}

Config.UseTarget = true      -- rsg-target for the lock; without it a prompt and the E key are used

-- Vehicle classes that stay open, as in the normal game.
-- 13: bicycles, 14: boats, 15: helicopters, 16: planes, 21: trains.
Config.OpenClasses = { 13, 14, 15, 16, 21 }

-- The lock. Press E while the marker is in the light part of the bar, once for each pin. A miss breaks the lockpick.
Config.Pick = {
    item = 'lockpick',
    distance = 2.5,          -- metres from the car
    height = 0.82,           -- where the bar is on the screen (0: top, 1: bottom)
    pins = 3,
    zone = 0.18,             -- width of the light part (0 to 1)
    seconds = 1.5,           -- the marker goes from one end to the other in this time
    faster = 0.85,           -- times this for every next pin
    alarm = 25,              -- percent chance that a miss sets off the car alarm and the police are told
    alert = 25,              -- percent chance that somebody sees it and calls the police when the lock opens
}
-- Vehicle classes with another number of pins. 6: sports, 7: super cars, 18: police, ambulance and fire engines.
Config.ClassPins = { [6] = 4, [7] = 5, [18] = 5 }

-- The wires. A row of keys appears on the screen (the movement keys, W A S D): press them from left to right before the time is up.
Config.Wires = {
    height = 0.55,           -- where the keys are on the screen (0: top, 1: bottom); the car dashboard of rsg-hud starts at about 0.69
    steps = 6,               -- keys in a row
    seconds = 6,             -- time for the whole row
    alarm = 20,              -- percent chance that a mistake sets off the car alarm and the police are told
    pause = 1500,            -- milliseconds before the next try after a mistake
}
Config.AlarmSeconds = 30

Config.BlockedJobs = { 'police', 'ambulance' } -- whoever is working one of these cannot break into cars

-- The police hear of a reported theft: the car, the plate and the area. Every car is reported once.
Config.Police = {
    job = 'police',
    blip = { sprite = 225, colour = 47, scale = 1.0 }, -- where it was stolen, on their map; false for none
    seconds = 120,           -- how long the blip stays
    anpr = 20,               -- minutes on the watch list of rsg-anpr, when that runs (0: never)
}

-- Discord log (rsg-core webhook channel "hotwire").
Config.LogStolen = false     -- a street car that was hotwired
Config.LogReported = true    -- a theft the police were told about
