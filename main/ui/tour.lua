-- The camera flight over the track behind the login screen. Every shot moves in one long glide; the page goes dark for
-- a moment between two shots.
local Map = require("maps.neon")
local Tour = {}
local O = Map.origin
-- time in ms, camera from, camera to, looking from, looking to (metres from the middle of the map)
local SHOTS = {
    -- start and grandstand
    { 9000, { -125, -121.5, 12.66 }, { -36, -121, 5.94 }, { -40, -119, 6.81 }, { 60, -118, 7.07 } },
    { 8000, { 150, -32, 9.12 }, { 110, -33.5, 8.25 }, { 100, -20, 7.67 }, { 92, 20, 9.02 } },           -- hairpin
    -- over the roofs
    { 10000, { -130, -70, 96 }, { 40, -20, 88 }, { 10, 60, 11.26 }, { 120, 70, 10.38 } },
    { 8500, { 172, 128, 7.47 }, { 100, 132, 6.32 }, { 110, 131, 6 }, { 30, 120, 6.82 } },               -- tunnel
    { 8500, { -21.5, 92, 10.51 }, { -20.5, 48, 7.28 }, { -21, 40, 7.19 }, { -40, 18, 5.96 } },          -- inner streets
    { 8500, { -95, 34, 4.2 }, { -97.5, 92, 9.45 }, { -96, 80, 6.92 }, { -120, 140, 13.26 } },           -- north bend
    -- under the flyover
    { 9000, { 20, -121, 4.8 }, { 118, -118.5, 7.88 }, { 80, -119, 7.37 }, { 172, -100, 8.64 } },
}
local DIP = 450         -- how long before the next shot the page starts to go dark
local flying = {}       -- a new table for each flight, so timers of an old one do nothing

local function glide(move, id, a, b, ms)
    return move(id, O[1] + a[1], O[2] + a[2], O[3] + a[3], O[1] + b[1], O[2] + b[2], O[3] + b[3], ms, 2)
end

-- dark(id): called just before each change of shot
function Tour.start(id, dark)
    local flight = { shot = 0 }
    flying[id] = flight
    local function nextShot()
        if flying[id] ~= flight then return end
        flight.shot = flight.shot % #SHOTS + 1
        local s = SHOTS[flight.shot]
        glide(interpolateCameraPosition, id, s[2], s[3], s[1])
        glide(interpolateCameraTarget, id, s[4], s[5], s[1])
        createTimer(function() if flying[id] == flight then dark(id) end end, s[1] - DIP, false)
        createTimer(nextShot, s[1] - 50, false)
    end
    createTimer(nextShot, 300, false)       -- a moment after the spawn, or the game takes the camera back
end

function Tour.stop(id)
    if not flying[id] then return end
    flying[id] = nil
    resetPlayerCamera(id)
end
function Tour.leave(id) flying[id] = nil end
function Tour.isFlying(id) return flying[id] ~= nil end
Tour.shots = SHOTS
return Tour
