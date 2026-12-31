-- Bot drivers. They follow the road, brake for corners and steer around slower cars.
-- The server moves them, so it also works out what a crash does to them: they lose speed, slide sideways, spin and
-- bounce off the barrier.
local Config, Parts, Cars = require("config"), require("garage.parts"), require("garage.cars")
local Bump = require("race.bump")
local Track = require("maps.neon_race")
local Bots = {}
local NAMES = { "Nova", "Blitz", "Echo", "Vega", "Rogue", "Pixel", "Turbo", "Ace", "Bolt", "Comet", "Dash", "Fuse",
    "Ghost", "Hawk", "Jet", "Karma",
    "Lynx", "Maze", "Nitro", "Onyx", "Piston", "Quake", "Raven", "Slick", "Torque", "Viper", "Wolf", "Zero" }
-- the server refuses a name that is in use, and several rooms can have bots at once
local taken = {}
local function freeName()
    local start = math.random(#NAMES)
    for round = 1, 10 do
        for i = 0, #NAMES - 1 do
            local name = "Bot " .. NAMES[(start + i - 1) % #NAMES + 1] .. (round > 1 and " " .. round or "")
            if not taken[name] then return name end
        end
    end
end
local LINE = Track.line
local STEP = Track.length / #LINE
local active, seed = {}, 0

local function node(i) return LINE[(i - 1) % #LINE + 1] end
-- position on the middle line, s metres after the finish line
local function at(s)
    local f = (s % Track.length) / STEP
    local i = math.floor(f)
    local a, b, t = node(i + 1), node(i + 2), f - i
    return a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t, a[3] + (b[3] - a[3]) * t
end
local function direction(s)
    local x0, y0, z0 = at(s - 4)
    local x1, y1, z1 = at(s + 4)
    local l = math.sqrt((x1 - x0) ^ 2 + (y1 - y0) ^ 2)
    return (x1 - x0) / l, (y1 - y0) / l, (z1 - z0) / l
end
local function turn(s)      -- how sharply the road bends here, in radians per metre
    local ax, ay = direction(s - 5)
    local bx, by = direction(s + 5)
    return math.atan(ax * by - ay * bx, ax * bx + ay * by) / 10
end
-- the highest speed at every point of the line, for each difficulty
local limits = {}
for level, bot in ipairs(Config.bots) do
    local limit = {}
    for i = 1, #LINE do limit[i] = math.sqrt(bot.corner / math.max(math.abs(turn((i - 1) * STEP)), 0.0035)) end
    -- brake in time
    for _ = 1, 2 do
        for i = #LINE, 1, -1 do
            limit[i] = math.min(limit[i], math.sqrt(limit[i % #LINE + 1] ^ 2 + 2 * bot.brake * STEP))
        end
    end
    limits[level] = limit
end

-- slide: drift through the corners and collect points for it, by the same rules as players
function Bots.add(room, dimension, k, grid, level, slide)
    seed = seed + 1
    local design = {}
    for field, max in pairs(Parts.limit) do design[field] = math.random(max) end
    design.neon, design.body = math.random(2, #Parts.neons), 1
    design = Parts.clean(design)
    local name = freeName()
    local id = createNPC(name, Config.skin, grid.x, grid.y, grid.z + 1, grid.h, { dimension = dimension })
    if not id or id < 0 or not doesNPCExist(id) then print("[Neon] No free place for a bot") return nil end
    local car = spawnVehicle(Parts.cars[design.car].id, grid.x, grid.y, grid.z + 0.7, grid.h, 1, 1, -1)
    if not isVehicleValid(car) then destroyNPC(id) return nil end
    setVehicleDimension(car, dimension)
    setVehicleIndestructible(car, true)
    Cars.dress(car, design)
    if not setPlayerVehicle(id, car, 0) then print("[Neon] Bot could not take its seat") end
    -- where the grid place is, measured along the middle line
    local best, s = math.huge, 0
    for i = 0, #LINE * 6 do
        local q = i * STEP / 6
        local x, y = at(q)
        local d = (x - grid.x) ^ 2 + (y - grid.y) ^ 2
        if d < best then best, s = d, q end
    end
    local x, y = at(s)
    taken[name] = true
    active[id] = { id = id, name = name, room = room, level = level, slide = slide, angle = 0, points = 0, car = car,
        lights = Cars.neon(car, design), s = s, v = 0,
        off = (y - grid.y) * grid.dx * -1 - (x - grid.x) * grid.dy * -1, lane = math.random(-30, 30) / 10,
        skill = math.random(93, 101) / 100, t = 0,
        -- crash: sideways speed, turned away from the road, turning speed, dazed until
        w = 0, yaw = 0, spin = 0, stun = 0, hits = 0, wait = {}, old = {} }
    return id, car
end

local clock = 0
local HISTORY = 20          -- ticks a bot remembers, to look back at what a player saw

local function clamp(v, lo, hi) return math.max(lo, math.min(hi, v)) end
local function pose(b)
    local x, y, z = at(b.s)
    local dx, dy, dz = direction(b.s)
    b.x, b.y, b.z, b.dx, b.dy, b.dz = x - dy * b.off, y + dx * b.off, z, dx, dy, dz
    b.h = (math.deg(math.atan(-dx, dy)) + b.angle + b.yaw) % 360
    b.vx, b.vy = dx * b.v - dy * b.w, dy * b.v + dx * b.w
end

-- Where the bot was some seconds ago, and its speed then.
local function before(b, ago)
    local t, old = clock - ago, b.old
    for i = #old, 1, -1 do
        if old[i][1] <= t or i == 1 then
            local p, q = old[i], old[i + 1]
            if not q or q[1] <= p[1] then return p[2], p[3], p[4], p[5], p[6] end
            local u = clamp((t - p[1]) / (q[1] - p[1]), 0, 1)
            return p[2] + (q[2] - p[2]) * u, p[3] + (q[3] - p[3]) * u, p[4] + ((q[4] - p[4] + 180) % 360 - 180) * u,
                p[5] + (q[5] - p[5]) * u, p[6] + (q[6] - p[6]) * u
        end
    end
    return b.x, b.y, b.h, b.vx, b.vy
end
function Bots.seen(id, ago) return before(active[id], ago) end

-- A push of (jx, jy) metres per second from a car that is (tx, ty) away.
local function hit(b, jx, jy, tx, ty)
    local power = math.sqrt(jx * jx + jy * jy)
    b.v = clamp(b.v + jx * b.dx + jy * b.dy, -8, 75)
    b.w = clamp(b.w - jx * b.dy + jy * b.dx, -14, 14)
    b.spin = clamp(b.spin + Bump.spin(b.h, tx, ty, jx, jy) * Config.bump.spin, -230, 230)
    if power > 1.5 then b.stun = math.max(b.stun, clock + math.min(1.4, power * 0.13)) end
    b.hits, b.last = b.hits + 1, power
end

local function botsTouch(a, b)
    local depth, nx, ny = Bump.touch(a.x, a.y, a.h, b.x, b.y, b.h, 0)
    if not depth then return end
    local half = math.min(depth, 0.6) / 2       -- out of each other
    a.s, a.off = a.s - half * (nx * a.dx + ny * a.dy), a.off - half * (-nx * a.dy + ny * a.dx)
    b.s, b.off = b.s + half * (nx * b.dx + ny * b.dy), b.off + half * (-nx * b.dy + ny * b.dx)
    local closing = (a.vx - b.vx) * nx + (a.vy - b.vy) * ny
    if closing <= 0.3 then return end
    local j, tx, ty = closing * 0.65, b.x - a.x, b.y - a.y
    hit(a, -nx * j, -ny * j, tx, ty)
    hit(b, nx * j, ny * j, -tx, -ty)
end

-- A player's own game has already stopped or pushed the player's car; here the bot gets its half. The player sees bots
-- a little late,
-- so their place is compared with where the bot was then.
local function playerTouch(b, p)
    if clock < (b.wait[p.id] or 0) then return end
    local _, _, _, bvx, bvy = before(b, p.lag)
    local closing, jump, exact, nx, ny = 0, 0, false, 0, 0
    for _, shift in ipairs({ 0, 0.04, -0.04, 0.08, -0.08 }) do
        local bx, by, bh = before(b, math.max(0, p.lag + shift))
        local depth, x, y = Bump.touch(p.x, p.y, p.h, bx, by, bh, shift == 0 and 0.1 or 0.3)
        if depth then
            exact = exact or shift == 0
            local rest, c, change = (p.vx - bvx) * x + (p.vy - bvy) * y, 0, 0
            for _, v in ipairs(p.old) do        -- the speed just before the crash, and how suddenly it changed
                -- both at the same moment, or a bend looks like a crash
                local _, _, _, vx, vy = before(b, p.lag + clock - v[3])
                local was = (v[1] - vx) * x + (v[2] - vy) * y
                c, change = math.max(c, was), math.max(change, was - rest)
            end
            -- near a corner of the car the boxes can overlap least along the wrong side: go by the side they really hit
            -- with
            if c > closing then closing, jump, nx, ny = c, change, x, y end
            if shift == 0 and c >= 0.4 then break end
        end
    end
    if closing < 0.4 or not (exact or jump > 0.6 + closing * 0.25) then return end
    b.wait[p.id] = clock + (closing > 2 and 0.35 or 0.2)
    local j = math.min(closing, 30) * Config.bump.player
    hit(b, nx * j, ny * j, p.x - b.x, p.y - b.y)
end

local people = {}
local function watch(list, dt)
    local now = {}
    for _, q in ipairs(list) do
        if isVehicleValid(q.car) then
            local p = people[q.id] or { id = q.id, old = {} }
            p.room, p.lag = q.room, Config.bump.delay + math.min(getPlayerPing(q.id) or 0, 400) / 1000
            p.x, p.y = getVehicleCoordinates(q.car)
            p.h = getVehicleRotation(q.car)
            local vx, vy = getVehicleVelocity(q.car)
            p.vx, p.vy = vx * 50, vy * 50
            p.old[#p.old + 1] = { p.vx, p.vy, clock }
            if #p.old > 5 then table.remove(p.old, 1) end
            now[q.id] = p
        end
    end
    people = now
end

-- The nearest car in front: change lanes for it, or stay behind it.
local function look(b, others, want)
    local gap, lat, speed = 16, 0, 0
    for _, o in ipairs(others) do
        if o ~= b then
            local x, y = o.x - b.x, o.y - b.y
            local ahead, side = x * b.dx + y * b.dy - 4.5, -x * b.dy + y * b.dx
            if ahead > -2 and ahead < gap and math.abs(side) < 2.4 then
                gap, lat, speed = ahead, side, o.vx * b.dx + o.vy * b.dy
            end
        end
    end
    if gap >= 16 or b.v < speed - 1 then return want, 1.2 end
    local mine = b.off + lat
    b.lane = mine > 0 and math.max(-5.5, mine - 3) or math.min(5.5, mine + 3)
    if gap < 1 + math.max(0, b.v - speed) * 0.35 then want = math.min(want, math.max(4, speed)) end
    return want, 3.2
end

-- list: the players who are racing, as { id, car, room }
function Bots.drive(dt, list)
    clock = clock + dt
    watch(list or {}, dt)
    local rooms = {}
    for id, b in pairs(active) do
        if doesNPCExist(id) and isVehicleValid(b.car) then
            rooms[b.room] = rooms[b.room] or { bots = {}, all = {} }
            local r = rooms[b.room]
            pose(b)
            if b.go then r.bots[#r.bots + 1] = b end
            r.all[#r.all + 1] = b
        end
    end
    for _, p in pairs(people) do if rooms[p.room] then local r = rooms[p.room] r.all[#r.all + 1] = p end end
    for no, r in pairs(rooms) do
        for i, b in ipairs(r.bots) do
            for k = i + 1, #r.bots do botsTouch(b, r.bots[k]) end
            for _, p in pairs(people) do if p.room == no then playerTouch(b, p) end end
        end
        for _, b in ipairs(r.bots) do
            local bot, stunned = Config.bots[b.level], clock < b.stun
            local want = math.min(limits[b.level][math.floor((b.s % Track.length) / STEP) + 1], bot.top) * b.skill
            if b.done then want = math.min(want, 14) end
            local rate
            want, rate = look(b, r.all, want)
            if math.abs(b.yaw) > 40 then want = math.min(want, 9) end
            local was = b.v
            if stunned then b.v = b.v - clamp(b.v, -5 * dt, 5 * dt)         -- rolls on without gas
            else
                b.v = b.v < want and math.min(want, b.v + bot.pull * b.skill * dt) or math.max(want,
                    b.v - (bot.brake + 2) * dt)
            end
            b.s, b.t = b.s + b.v * dt, b.t + dt
            if b.t > 6 then b.t, b.lane = 0, math.random(-35, 35) / 10 end
            -- sideways: the tyres stop a slide, then the driver steers back to a lane
            b.off = b.off + b.w * dt
            b.w = b.w - clamp(b.w, -9 * dt, 9 * dt)
            if stunned then
                b.lane = clamp(b.off, -5.5, 5.5)
            elseif math.abs(b.w) < 0.5 then
                b.off = b.off + clamp(b.lane - b.off, -rate * dt, rate * dt)
            end
            local edge = Track.halfWidth - 1.1 - 1.2 * math.abs(math.sin(math.rad(b.yaw)))
            if math.abs(b.off) > edge then
                if b.off * b.w > 0 then
                    if math.abs(b.w) > 2 then b.v, b.spin = b.v * 0.85, b.spin - b.w * 4 end
                    b.w = -b.w * 0.35
                end
                b.off = clamp(b.off, -edge, edge)
            end
            -- a spin dies out and the driver turns the nose back to the road
            b.yaw = (b.yaw + b.spin * dt + 180) % 360 - 180
            b.spin = b.spin * math.exp(-2.6 * dt)
            if not stunned then b.yaw = b.yaw - clamp(b.yaw * 3.5 * dt, -110 * dt, 110 * dt) end
            local bend = turn(b.s)
            if b.slide then
                local aim = clamp(math.deg(bend * 30), -32, 32)
                b.angle = b.angle + clamp(aim - b.angle, -70 * dt, 70 * dt)
                local angle = math.abs(b.angle)
                if angle > 13 and b.v > 11 and not b.done and math.abs(b.yaw) < 20 then
                    b.points = b.points + b.v * 3.6 * angle * 0.04 * 1.5 * Config.botDrift[b.level] * dt
                end
            end
            pose(b)
            b.old[#b.old + 1] = { clock, b.x, b.y, b.h, b.vx, b.vy }
            if #b.old > HISTORY then table.remove(b.old, 1) end
            local ok = driveNPC(b.id, b.x, b.y, b.z + 0.55, b.h, b.vx / 50, b.vy / 50, b.dz * b.v / 50,
                { steer = clamp(-bend * 18 + b.yaw / 40, -1, 1), throttle = not stunned and b.v >= was and 1 or 0,
                    brake = b.v < was - 0.05, yawRate = clamp(math.deg(bend * b.v) + b.spin, -300, 300) })
            if not ok and not b.warned then b.warned = true print("[Neon] Bot " .. b.id .. " cannot drive") end
        end
    end
end

function Bots.go(room) for _, b in pairs(active) do if b.room == room then b.go = true end end end
function Bots.points(id, before) return active[id] and math.floor(active[id].points) or before or 0 end
Bots.active = active
function Bots.finished(id) if active[id] then active[id].done = true end end
function Bots.position(id)
    local b = active[id]
    if b then
        local x, y, z = at(b.s)
        local dx, dy = direction(b.s)
        return x - dy * b.off, y + dx * b.off, z
    end
end
function Bots.remove(id)
    local b = active[id]
    if not b then return end
    for _, light in ipairs(b.lights) do if doesWorldLightExist(light) then destroyWorldLight(light) end end
    if doesNPCExist(id) then removePlayerVehicle(id) destroyNPC(id) end
    if isVehicleValid(b.car) then removeVehicle(b.car) end
    taken[b.name], active[id] = nil, nil
end
function Bots.clear(room)
    local ids = {}
    for id, b in pairs(active) do if b.room == room then ids[#ids + 1] = id end end
    for _, id in ipairs(ids) do Bots.remove(id) end
end
return Bots
