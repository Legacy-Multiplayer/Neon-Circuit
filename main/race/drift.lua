-- Drift points and the two power upgrades (engine and turbo), worked out from how the car moves.
local Hud, Profile, Shop, Cars = require("ui.hud"), require("core.profile"), require("garage.shop"),
    require("garage.cars")
local Drift = {}
local state = {}
local now = getSystemTickCount

function Drift.stop(id) state[id] = nil Hud.call(id, "drift", 0, 1) Hud.call(id, "turbo", -1) end
function Drift.start(id) state[id] = { combo = 0, time = 0, total = 0, last = 0, ready = 0 } end
function Drift.total(id) return state[id] and math.floor(state[id].total) or 0 end

local function bank(id, s)
    local points = math.floor(s.combo * s.mult)
    s.combo, s.time = 0, 0
    Hud.call(id, "drift", 0, 1)
    if points < 50 then return end
    s.total = s.total + points
    Hud.call(id, "banked", points)
    Profile.reward(id, points * Shop.driftPerPoint, points / 40)
    Profile.task(id, "drift", points)
end

function Drift.turbo(id)
    local s, car = state[id], Cars.vehicle(id)
    if not s or s.held or not car or not isPlayerInVehicle(id, car) or isVehicleFrozen(car) then return false end
    local l, t = Profile.upgrade(id, Cars.design(id).car, "turbo"), now()
    if l == 0 then Hud.toast(id, "No turbo yet. Buy one in the garage (G).", 0xFFC846FF) return false end
    if t < s.ready then return false end
    s.boost, s.ready = t + 1500 + 250 * l, t + 14000 - 1000 * l
    s.power = 0.0022 + 0.0006 * l
    Cars.flame(id, s.boost - t)
    Hud.call(id, "turbo", s.ready - t)
    Profile.task(id, "turbo", 1)
    return true
end

-- Called 20 times a second for everyone on the track.
function Drift.tick(id, dt, slow)
    local s, car = state[id], Cars.vehicle(id)
    if not s or not car or not isVehicleValid(car) or not isPlayerInVehicle(id, car) then return end
    local vx, vy = getVehicleVelocity(car)
    local v = math.sqrt(vx * vx + vy * vy)
    local kmh, h = v * 180, math.rad(getVehicleRotation(car))
    local forward = v > 0.001 and (vx * -math.sin(h) + vy * math.cos(h)) / v or 0
    local t = now()
    -- power: small pushes along the way the car already goes, only with the gas down
    if forward > 0.8 and kmh > 12 and kmh < 290 then
        local push = 0
        if getPlayerKeyStates(id) & KEYS.SPRINT ~= 0 then
            push = Profile.upgrade(id, Cars.design(id).car, "engine") * 0.0004
        end
        if s.boost and t < s.boost then push = push + s.power end
        if push > 0 then local k = push * dt / 0.05 / v applyVehicleImpulse(car, vx * k, vy * k, 0) end
    end
    local angle = math.deg(math.acos(math.max(-1, math.min(1, forward))))
    -- hit something
    if kmh < (s.kmh or 0) * 0.6 and s.combo > 0 then s.combo, s.time = 0, 0 Hud.call(id, "lost") end
    s.kmh = kmh
    if kmh > 40 and angle > 13 and angle < 95 then
        s.time, s.last = s.time + dt, t
        s.mult = math.min(3, 1 + math.floor(s.time / 1.5) * 0.5)
        s.combo = s.combo + kmh * math.min(angle, 50) * 0.04 * dt
        if slow then Hud.call(id, "drift", math.floor(s.combo), s.mult) end
    elseif s.combo > 0 and t - s.last > 900 then bank(id, s) end
end
return Drift
