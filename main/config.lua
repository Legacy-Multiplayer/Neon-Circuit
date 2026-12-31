-- Everything you may want to change is here. Prices and rewards are in main/garage/shop.lua.
return {
    dimension = 1,          -- the shared city: paddock, garage and free drive
    loginDimension = 100,   -- players who are still logging in wait here, where nobody sees them
    roomDimension = 100,    -- room 1 races in 101, room 2 in 102, and so on
    rooms = 6,              -- how many rooms players can have open at the same time
    skin = 23,
    finishSeconds = 45,     -- time the others get after the winner finishes
    resultSeconds = 10,
    hour = 0, weather = 1,
    -- The bots for Easy, Medium and Hard: cornering, braking, acceleration (m/s2) and top speed (m/s).
    -- Lap times are about 54, 45 and 38 seconds.
    bots = { { corner = 15, brake = 10, pull = 7.5, top = 40 }, { corner = 23, brake = 13, pull = 9, top = 49 },
        { corner = 33, brake = 17, pull = 11.5, top = 58 } },
    botDrift = { 0.35, 0.6, 1 },                -- how much of a real drift score the bots get
    -- Crashes with bots: how hard a player pushes them (0 = not at all, 0.7 = real, 1 = wild), how easily they spin,
    -- and how late players see them, in seconds, on top of their ping.
    bump = { player = 0.75, spin = 0.45, delay = 0.13 },
    -- How bright the night is in game. The map's own light is already in its models.
    light = { ambientBrightness = 0.9, entityAmbientBrightness = 1.3, directionalBrightness = 0.5,
        ambientColor = 0x8C92C8FF, skyColor = 0x07071AFF, farClip = 700, fogStart = 420 },
}
