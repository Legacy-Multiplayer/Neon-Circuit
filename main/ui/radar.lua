-- Feeds our own minimap: where you are, who else is there and the next gate. The page draws the track itself.
local Hud, Race, Cars, Bots = require("ui.hud"), require("race.race"), require("garage.cars"), require("race.bots")
local O = require("maps.neon").origin
local Radar = {}
local last, slow = {}, 0
local PLAYER, BOT = 1, 2

local function spot(id)
    local car = Cars.vehicle(id)
    if car and isVehicleValid(car) and isPlayerInVehicle(id, car) then
        local x, y = getVehicleCoordinates(car)
        return x, y, (getVehicleRotation(car))
    end
    local x, y = getPlayerCoordinates(id)
    return x, y, getPlayerHeading(id)
end
local function round(v) return math.floor(v + 0.5) end

-- everybody you can meet: the cars of your race, or the people in the city
local function others(id, where)
    local out = {}
    local function add(who, x, y, kind)
        if x then out[#out + 1] = { who, round(x - O[1]), round(y - O[2]), kind } end
    end
    if Race.isRacing(id) then
        for who, r in pairs(Race.room(id).racers) do
            if r.bot then local x, y = Bots.position(who) add(who, x, y, BOT)
            elseif who ~= id and not r.ko and where[who] then add(who, where[who][1], where[who][2], PLAYER) end
        end
    else
        for who, p in pairs(where) do if who ~= id and not Race.isRacing(who) then add(who, p[1], p[2], PLAYER) end end
    end
    table.sort(out, function(a, b) return a[1] < b[1] end)
    return out
end

local function tick()
    slow = (slow + 1) % 3
    local where = {}
    for id in pairs(Race.present) do local x, y, h = spot(id) if x then where[id] = { x, y, h or 0 } end end
    for id, p in pairs(where) do
        if not Hud.covered(id) and (slow == 0 or Race.isRacing(id) or Race.isSolo(id)) then
            local gx, gy = Race.goal(id)
            local goal = gx and { round(gx - O[1]), round(gy - O[2]) } or {}
            local call = "map(" .. string.format("%.1f,%.1f,%.1f,", p[1] - O[1], p[2] - O[2], p[3])
                .. Hud.quote(goal) .. "," .. Hud.quote(others(id, where)) .. ")"
            if call ~= last[id] then last[id] = call executeWebViewJS(id, Hud.VIEW, call) end
        end
    end
end
function Radar.leave(id) last[id] = nil end
function Radar.start() createTimer(tick, 100, true) end
return Radar
