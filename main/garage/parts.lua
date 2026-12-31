-- What the garage offers. GTA's own tuning parts are left out: the game client does not accept them.
local Parts = {}

Parts.cars = {
    { id = 560, name = "Sultan", paintjobs = 3 },
    { id = 562, name = "Elegy", paintjobs = 3 },
    { id = 559, name = "Jester", paintjobs = 3 },
    { id = 558, name = "Uranus", paintjobs = 3 },
    { id = 565, name = "Flash", paintjobs = 3 },
    { id = 561, name = "Stratum", paintjobs = 3 },
    { id = 477, name = "ZR-350" }, { id = 429, name = "Banshee" }, { id = 541, name = "Bullet" }, { id = 411,
        name = "Infernus" },
}
Parts.colors = { { 0, "#111111" }, { 1, "#f5f5f5" }, { 3, "#c0202c" }, { 6, "#e8b52a" }, { 79, "#2a4a9c" }, { 86,
    "#2f7a3c" }, { 126, "#f08ab8" }, { 135, "#4a9fd8" },
    { 147, "#7a3fa0" }, { 158, "#d07a30" }, { 252, "#6f7a80" }, { 151, "#3fa36a" } }
Parts.neons = { { 0, "Off", "#333344" }, { 0x46EBFFFF, "Cyan", "#46ebff" }, { 0xFF46C8FF, "Pink", "#ff46c8" },
    { 0x7A5CFFFF, "Violet", "#7a5cff" },
    { 0x5AFF96FF, "Green", "#5aff96" }, { 0xFFC846FF, "Gold", "#ffc846" }, { 0xFF4646FF, "Red", "#ff4646" } }
Parts.setups = {
    { "Grip",     { traction = 0.90, tractionLoss = 0.95, tractionBias = 0.49 } },
    { "Balanced", { traction = 0.80, tractionLoss = 0.88, tractionBias = 0.50 } },
    { "Drift",    { traction = 0.68, tractionLoss = 0.76, tractionBias = 0.54 } },
}
Parts.brakes = { 0.0032, 0.0036, 0.0040, 0.0044, 0.0048 }
-- wheel width, wheel height
Parts.sizes = { { "Normal", 1, 1 }, { "Wide", 1.4, 1 }, { "Big and wide", 1.35, 1.12 } }
Parts.bodies = { { "Complete" }, { "No hood", "bonnet_dummy" }, { "No front bumper", "bump_front_dummy" },
    { "Race strip", "bonnet_dummy", "bump_front_dummy", "bump_rear_dummy" } }
Parts.steering = { 28, 31, 34, 37, 41 }

-- One number per choice, so it is easy to save and impossible to break: everything is checked against these limits.
Parts.fields = { "car", "paint", "size", "body", "color1", "color2", "neon", "setup", "steer" }
Parts.limit = { car = #Parts.cars, paint = 4, color1 = #Parts.colors, color2 = #Parts.colors, neon = #Parts.neons,
    setup = 3, steer = 5, size = #Parts.sizes, body = #Parts.bodies }
Parts.default = { car = 1, paint = 1, size = 1, body = 1, color1 = 5, color2 = 2, neon = 1, setup = 2, steer = 3 }

function Parts.clean(design)
    local out = {}
    for _, field in ipairs(Parts.fields) do
        local v = math.tointeger(tonumber(design and design[field]))
        out[field] = v and v >= 1 and v <= Parts.limit[field] and v or Parts.default[field]
    end
    local car = Parts.cars[out.car]
    if not car.paintjobs then out.paint = 1 end
    return out
end
return Parts
