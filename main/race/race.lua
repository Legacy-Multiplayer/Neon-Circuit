-- Rooms made by players, and the races in them. Every room races in its own dimension, so several races can run at the
-- same time.
-- The server decides everything from car positions.
local Config, Cars, Bots, Hud, Store = require("config"), require("garage.cars"), require("race.bots"),
    require("ui.hud"), require("core.store")
local Profile, Shop, Drift = require("core.profile"), require("garage.shop"), require("race.drift")
local Track = require("maps.neon_race")
local GATES = #Track.gates
local now = getSystemTickCount
local Race = { present = {}, changed = function() end, closeMenu = function() end, openMenu = function() end }
local MODES = {
    { "Circuit", "circuit", "First over the line wins." },
    { "Drift Battle", "drift", "Most drift points wins. Slide through the corners!" },
    { "Knockout", "knockout", "The last cars of every lap are out." },
}
Race.options = {
    mode = MODES,
    level = { { "Easy" }, { "Medium" }, { "Hard" } },
    laps = { 1, 3, 5 },
    cars = { 2, 4, 8, 12, 16 },
    bots = { { "Fill with bots" }, { "Players only" } },
}
local O = Race.options
local rooms, member, solo, present = {}, {}, {}, Race.present
local lastTick, slowTick = 0, 0

local function tell(id, text, color) if not isPlayerNPC(id) then Hud.toast(id, text, color) end end
local function count(t) local n = 0 for _ in pairs(t) do n = n + 1 end return n end
local function gate(k) return Track.gates[k % GATES + 1] end
local function all(room, text, color) for _, id in ipairs(room.members) do tell(id, text, color) end end
local function each(room, name, ...) for _, id in ipairs(room.members) do Hud.call(id, name, ...) end end
local function racer(id) local room = member[id] return room and room.racers[id] or nil end

function Race.racer(id) return racer(id) end
function Race.room(id) return member[id] end
function Race.goal(id)
    local r = solo[id] or racer(id)
    if r and not r.finish and not r.ko then local g = gate(r.passed) return g.x, g.y end
end
function Race.isSolo(id) return solo[id] ~= nil end
function Race.isRacing(id) local r = racer(id) return r ~= nil and not r.ko end
function Race.where(id)
    local room = member[id]
    return Race.isRacing(id) and "Racing" or room and "Room " .. room.no or solo[id] and "Free drive"
        or Cars.inGarage(id) and "Garage" or "Paddock"
end
function Race.enter(id) present[id] = true Hud.call(id, "lobby", "") Race.changed() end

---------------------------------------------------------------- rooms
local STATE = { waiting = "Waiting", grid = "Starting", running = "Racing", results = "Results" }
function Race.rooms()
    local out = {}
    for no = 1, Config.rooms do
        local r = rooms[no]
        if r then
            out[#out + 1] = { no, getPlayerName(r.members[1]), O.mode[r.set.mode][1], O.level[r.set.level][1],
                O.laps[r.set.laps], #r.members, O.cars[r.set.cars], r.set.bots == 1, STATE[r.state] }
        end
    end
    return out
end
function Race.roomInfo(id)
    local r = member[id]
    if not r then return "" end
    local names, s = {}, r.set
    for i, who in ipairs(r.members) do names[i] = { getPlayerName(who), Profile.level(who), Cars.name(who) } end
    return { r.no, r.members[1] == id, STATE[r.state], { s.mode, s.level, s.laps, s.cars, s.bots }, names }
end

local function free(id)
    if not present[id] or not Cars.vehicle(id) then return false, "You have no car: all parking places are taken." end
    if member[id] then return false, "You are already in a room." end
    return true
end
local function stopSolo(id) if solo[id] then Race.quit(id) end end

function Race.create(id, set)
    local ok, why = free(id)
    if not ok then return false, why end
    for no = 1, Config.rooms do
        if not rooms[no] then
            stopSolo(id)
            local copy = {}
            for field, list in pairs(O) do copy[field] = list[set[field]] and set[field] or 1 end
            rooms[no] = { no = no, dim = Config.roomDimension + no, state = "waiting", members = { id }, racers = {},
                set = copy }
            member[id] = rooms[no]
            Hud.call(id, "room", no)
            for who in pairs(present) do
                if not Race.isRacing(who) and who ~= id then
                    tell(who, getPlayerName(id) .. " made room " .. no .. " (" .. O.mode[copy.mode][1] .. ", "
                        .. O.level[copy.level][1] .. "). Press M to join.", 0xFFD21FFF)
                end
            end
            Race.changed()
            return true
        end
    end
    return false, "All " .. Config.rooms .. " rooms are in use. Join one of them."
end

function Race.join(id, no)
    local ok, why = free(id)
    if not ok then return false, why end
    local room = rooms[no]
    if not room then return false, "That room is gone." end
    if room.state ~= "waiting" then return false, "That race is still running. Try again when it is over." end
    if #room.members >= O.cars[room.set.cars] then return false, "That room is full." end
    stopSolo(id)
    room.members[#room.members + 1], member[id] = id, room
    Hud.call(id, "room", no)
    all(room, getPlayerName(id) .. " joined the room.", 0xFFD21FFF)
    Race.changed()
    return true
end

function Race.set(id, field, value)
    local room = member[id]
    if not room or room.members[1] ~= id then return false, "Only the host can change this." end
    if room.state ~= "waiting" then return false, "Wait until the race is over." end
    if field == "cars" and O.cars[value] < #room.members then
        return false, "There are already " .. #room.members .. " players here."
    end
    room.set[field] = value
    Race.changed()
    return true
end

-- One click: join somebody who is waiting, or start at once against bots.
function Race.quick(id)
    local ok, why = free(id)
    if not ok then return false, why end
    for no = 1, Config.rooms do
        local r = rooms[no]
        if r and r.state == "waiting" and #r.members < O.cars[r.set.cars] then return Race.join(id, no) end
    end
    ok, why = Race.create(id, { mode = 1, level = 2, laps = 2, cars = 2, bots = 1 })
    if not ok then return false, why end
    return Race.begin(id)
end

local function toPaddock(id)
    if not present[id] then return end
    Drift.stop(id)
    clearPlayerRaceCheckpoint(id)
    setPlayerControllable(id, true)
    Cars.park(id)
    Hud.call(id, "lobby", "")
end

function Race.leaveRoom(id)
    local room = member[id]
    if not room then return end
    local raced = Race.isRacing(id)
    member[id], room.racers[id] = nil, nil
    Hud.call(id, "room", 0)
    for i, who in ipairs(room.members) do if who == id then table.remove(room.members, i) break end end
    if raced then toPaddock(id) end
    if #room.members == 0 then
        Bots.clear(room.no)
        rooms[room.no] = nil
    else
        all(room, getPlayerName(id) .. " left. Host: " .. getPlayerName(room.members[1]), 0xFFD21FFF)
    end
    Race.changed()
end

---------------------------------------------------------------- racing
local function showGate(r, room)
    if r.bot then return end
    local last = room and r.passed == room.laps * GATES
    local g, n = gate(r.passed), gate(r.passed + 1)
    setPlayerRaceCheckpoint(r.id, last and 1 or 0, g.x, g.y, g.z + 1, n.x, n.y, n.z + 1, 9)
end
local function place(r, spot)
    setVehicleFrozen(r.car, true)
    setVehicleVelocity(r.car, 0, 0, 0)
    setVehicleCoordinates(r.car, spot.x, spot.y, spot.z + 0.7)
    setVehicleRotation(r.car, spot.h)
end

function Race.begin(id)
    local room = member[id]
    if not room then return false, "You are not in a room." end
    if room.members[1] ~= id then return false, "Only the host can start the race." end
    if room.state ~= "waiting" then return false, "This race has already started." end
    local set, list = room.set, {}
    for i, who in ipairs(room.members) do list[i] = who end
    local mode = MODES[set.mode][2]
    local bots = set.bots == 1 and math.max(0, O.cars[set.cars] - #list) or 0
    if #list + bots < 2 then return false, "You need at least 2 cars. Turn the bots on or wait for a player." end
    for i = #list, 2, -1 do local j = math.random(i) list[i], list[j] = list[j], list[i] end
    room.racers, room.mode = {}, mode
    local k = 0
    for b = 1, bots do                                       -- bots stand in front, so people have someone to chase
        local bot, car = Bots.add(room.no, room.dim, b, Track.grid[k + 1], set.level, mode == "drift")
        if bot then
            k = k + 1
            room.racers[bot] = { id = bot, car = car, bot = true, name = getPlayerName(bot), passed = 0, lap = 0,
                grid = k }
        end
    end
    for _, who in ipairs(list) do
        Race.closeMenu(who) Cars.closeGarage(who) stopSolo(who)
        local car = Cars.vehicle(who)
        if car and isVehicleValid(car) then
            k = k + 1
            local r = { id = who, car = car, name = getPlayerName(who), passed = 0, lap = 0, grid = k }
            room.racers[who] = r
            repairVehicle(car)
            Cars.moveTo(who, room.dim)
            place(r, Track.grid[k])
            if not setPlayerVehicle(who, car, 0) then print("[Neon] Player " .. who .. " could not be seated") end
            setPlayerControllable(who, true)
            Drift.start(who)
        end
    end
    local cars = count(room.racers)
    room.out = math.max(1, math.ceil((cars - 1) / 4))                 -- how many cars a knockout lap removes
    room.laps = mode == "knockout" and math.max(1, math.ceil((cars - 1) / room.out)) or O.laps[set.laps]
    for _, r in pairs(room.racers) do showGate(r, room) end
    room.state, room.startAt, room.shown, room.endsAt, room.lastCall = "grid", now() + 7000, nil, nil, false
    for who, r in pairs(room.racers) do
        if not r.bot then
            Hud.call(who, "race", room.laps, MODES[set.mode][1] .. " - " .. O.level[set.level][1], MODES[set.mode][3])
        end
    end
    Race.changed()
    return true
end

function Race.order(room)
    local list = {}
    for _, r in pairs(room.racers) do
        list[#list + 1] = r
        r.points = r.bot and Bots.points(r.id, r.points) or not r.bot and not r.ko and Drift.total(r.id) or r.points
            or 0
    end
    table.sort(list, function(a, b)
        if room.mode == "drift" and a.points ~= b.points then return a.points > b.points end
        if a.finish or b.finish then return (a.finish or math.huge) < (b.finish or math.huge) end
        if a.ko or b.ko then
            if a.ko and b.ko then if a.ko ~= b.ko then return a.ko > b.ko end return a.grid < b.grid end
            return b.ko ~= nil
        end
        if a.passed ~= b.passed then return a.passed > b.passed end
        if a.dist and b.dist and a.dist ~= b.dist then return a.dist < b.dist end
        return a.grid < b.grid
    end)
    return list
end

-- After a race everybody goes back to the paddock but stays in the room, ready for the next one.
local function finishRoom(room)
    local people = {}
    for id, r in pairs(room.racers) do if not r.bot and not r.ko then people[#people + 1] = id end end
    room.racers, room.state = {}, "waiting"
    Bots.clear(room.no)
    for _, id in ipairs(people) do toPaddock(id) end
    for _, id in ipairs(room.members) do
        Hud.call(id, "lobby", "")
        if not Cars.inGarage(id) then Race.openMenu(id) end
    end
    Race.changed()
end

local function results(room)
    room.state, room.clockAt = "results", now() + Config.resultSeconds * 1000
    local rows, list = {}, Race.order(room)
    for i, r in ipairs(list) do
        local pay = 0
        if not r.bot and (r.finish or r.ko) then
            pay = math.floor(Shop.place[math.min(i, #Shop.place)] * Shop.level[room.set.level])
            Profile.reward(r.id, pay, Shop.xp[math.min(i, #Shop.xp)] * Shop.level[room.set.level],
                MODES[room.set.mode][1] .. ": place " .. i)
            Profile.task(r.id, "race", 1)
            if i <= 2 then Profile.task(r.id, "podium", 1) end
        end
        local result = room.mode == "drift" and r.points .. " points" or r.finish and Hud.time(r.finish) or r.ko
            and "knocked out" or room.mode == "knockout" and "survived" or "did not finish"
        rows[i] = { r.name, result, r.best and Hud.time(r.best) or "-", pay > 0 and "$" .. pay or "-" }
    end
    for _, id in ipairs(room.members) do
        Race.closeMenu(id)
        if not Cars.inGarage(id) then
            Hud.call(id, "results", rows, MODES[room.set.mode][1] .. " - " .. O.level[room.set.level][1],
                getPlayerName(id))
        end
    end
    if rows[1] then all(room, "Winner: " .. rows[1][1] .. " (" .. rows[1][2] .. ")", 0xFFD21FFF) end
    for id, r in pairs(room.racers) do if not r.bot then clearPlayerRaceCheckpoint(id) end end
    Race.changed()
end

local function lapDone(r, at)
    local ms = at - r.lapStart
    r.lapStart = at
    if not r.best or ms < r.best then r.best = ms end
    if r.bot then return end
    Profile.reward(r.id, Shop.lap, 25)
    Profile.task(r.id, "laps", 1)
    local personal, record = Store.lap(r.name, math.floor(ms + 0.5))
    Hud.call(r.id, "lap", ms, r.best)
    if record then
        Profile.reward(r.id, Shop.record, 100, "New track record!")
        for id in pairs(present) do tell(id, "New track record: " .. r.name .. ", " .. Hud.time(ms), 0xFFD21FFF) end
    elseif personal then tell(r.id, "Personal best: " .. Hud.time(ms), 0x4CD97BFF) end
end

-- Did the car drive through its next gate since the last look? Works out the exact moment in between, so lap times are
-- fair.
local function follow(r, t, room)
    local x, y, z
    if r.bot then x, y, z = Bots.position(r.id) else x, y, z = getVehicleCoordinates(r.car) end
    if not x then return end
    local g = gate(r.passed)
    local along = (x - g.x) * g.dx + (y - g.y) * g.dy
    local across = (x - g.x) * -g.dy + (y - g.y) * g.dx
    r.dist = math.sqrt((x - g.x) ^ 2 + (y - g.y) ^ 2)
    if r.gate == r.passed and r.along and r.along < 0 and along >= 0 and along - r.along < 25
        and math.abs(across) < Track.halfWidth + 2 then
        local at = r.time + (t - r.time) * (-r.along / (along - r.along)) - (room and room.startAt or 0)
        r.passed = r.passed + 1
        if (r.passed - 1) % GATES == 0 then
            if r.passed > 1 then lapDone(r, at) else r.lapStart = room and 0 or at end
            r.lap = r.lap + 1
            if room and r.passed > room.laps * GATES then
                r.finish = at
                if r.bot then
                    Bots.finished(r.id)
                else
                    clearPlayerRaceCheckpoint(r.id)
                    playPlayerSound(r.id, 1057, 0, 0, 0)
                    Hud.call(r.id, "finish", at)
                end
                all(room, r.name .. " finished: " .. Hud.time(at), 0x4CD97BFF)
                if not room.endsAt then room.endsAt = t + Config.finishSeconds * 1000 end
                return
            end
            if room then Hud.call(r.id, "setLap", r.lap) else Hud.call(r.id, "soloLap") end
        end
        showGate(r, room)
        g = gate(r.passed)
        along = (x - g.x) * g.dx + (y - g.y) * g.dy
        r.dist = math.sqrt((x - g.x) ^ 2 + (y - g.y) ^ 2)
    end
    r.along, r.time, r.gate = along, t, r.passed
    if not r.bot and z < g.z - 25 then Race.reset(r.id, true) end
end

function Race.reset(id, forced)
    local r, room = solo[id] or racer(id), member[id]
    if not r or r.finish or r.ko or (not r.solo and room.state ~= "running") then return end
    local t = now()
    if not forced and r.resetAt and t - r.resetAt < 4000 then
        return tell(id, "Wait a moment before the next reset.")
    end
    r.resetAt, r.along = t, nil
    place(r, r.passed == 0 and Track.grid[r.grid] or gate(r.passed - 1))
    repairVehicle(r.car)
    if not isPlayerInVehicle(id, r.car) then setPlayerVehicle(id, r.car, 0) end
    createTimer(function()
        if (solo[id] == r or racer(id) == r) and isVehicleValid(r.car) then
            setVehicleFrozen(r.car, false)
        end
    end, 1000, false)
end

-- Free driving in the shared city. Laps, records and drift points all count.
function Race.solo(id)
    if solo[id] or not present[id] then return end
    if member[id] then return tell(id, "You are in a room. Leave it first (M).", 0xFFD21FFF) end
    Cars.closeGarage(id) Race.closeMenu(id)
    local car = Cars.vehicle(id)
    if not car then return tell(id, "Your car is not ready yet.") end
    local n = count(solo) % #Track.grid + 1
    local r = { id = id, car = car, solo = true, name = getPlayerName(id), passed = 0, lap = 0, grid = n }
    solo[id] = r
    repairVehicle(car)
    place(r, Track.grid[n])
    setPlayerVehicle(id, car, 0)
    setVehicleFrozen(car, false)
    Drift.start(id)
    showGate(r)
    Hud.call(id, "solo")
    Race.changed()
end

function Race.quit(id)
    if solo[id] then solo[id] = nil toPaddock(id) Race.changed() else Race.leaveRoom(id) end
end
function Race.leave(id)
    present[id] = nil
    Race.leaveRoom(id)
    solo[id] = nil
    Drift.stop(id)
    Race.changed()
end

local function anyoneLeft(room)
    for _, r in pairs(room.racers) do if not r.bot and not r.ko then return true end end
    return false
end

-- Knockout: when enough cars have finished a lap, the ones still missing are out.
local function knockout(room, t)
    local alive, slowest = 0, math.huge
    for _, r in pairs(room.racers) do if not r.ko then alive = alive + 1 slowest = math.min(slowest, r.lap) end end
    if slowest < 1 or alive < 2 then return end
    local behind = {}
    for _, r in pairs(room.racers) do
        if not r.ko and not r.finish and r.lap == slowest then behind[#behind + 1] = r end
    end
    if #behind == 0 or #behind > math.min(room.out, alive - 1) then return end
    for _, r in ipairs(behind) do
        r.ko = t
        all(room, r.name .. " is knocked out!", 0xFF4B3EFF)
        if r.bot then Bots.remove(r.id) else toPaddock(r.id) Hud.call(r.id, "banner", "Knocked out") end
    end
end

-- Nobody may walk on the track: whoever gets out is put back.
local function keepSeated(r, t)
    if isPlayerInVehicle(r.id, r.car) then r.out = nil return end
    r.out = r.out or t
    if t - r.out > 1500 then r.out = nil setPlayerVehicle(r.id, r.car, 0) end
end
local function speed(car)
    local vx, vy, vz = getVehicleVelocity(car)
    return math.floor(math.sqrt(vx * vx + vy * vy + vz * vz) * 180 + 0.5)
end

local function roomTick(room, t, dt, slow)
    if room.state == "waiting" then return end
    if room.state == "results" then if t >= room.clockAt then finishRoom(room) end return end
    if room.state == "grid" then
        if not anyoneLeft(room) then return finishRoom(room) end
        local left = math.ceil((room.startAt - t) / 1000)
        if left ~= room.shown and left <= 3 and left > 0 then
            room.shown = left
            for id, r in pairs(room.racers) do
                if not r.bot then
                    Hud.call(id, "count", tostring(left))
                    playPlayerSound(id, 1056, 0, 0, 0)
                end
            end
        end
        if t >= room.startAt then
            room.startAt, room.state = t, "running"
            for id, r in pairs(room.racers) do
                if not r.bot then
                    setVehicleFrozen(r.car, false)
                    Hud.call(id, "go")
                    playPlayerSound(id, 1057, 0, 0, 0)
                end
            end
            Bots.go(room.no)
            Race.changed()
        end
        return
    end
    for _, r in pairs(room.racers) do
        if not r.finish and not r.ko then
            follow(r, t, room)
            if not r.bot then Drift.tick(r.id, dt, slow) end
        end
    end
    if room.mode == "knockout" then knockout(room, t) end
    if not anyoneLeft(room) then return results(room) end
    local people, bots = false, false
    for _, r in pairs(room.racers) do
        if not r.finish and not r.ko then
            if r.bot then
                bots = true
            else
                people = true
            end
        end
    end
    -- bots only get a few seconds more
    if not people and bots and not room.lastCall then
        room.lastCall = true
        room.endsAt = math.min(room.endsAt or math.huge, t + 8000)
    end
    if not (people or bots) or (room.endsAt and t >= room.endsAt) then return results(room) end
    if not slow then return end
    local order, rows = Race.order(room), {}
    for i, r in ipairs(order) do
        if i <= 8 then
            rows[i] = { r.name, r.ko and "out" or room.mode == "drift" and tostring(r.points) or "" }
        end
    end
    for i, r in ipairs(order) do
        if not r.bot and not r.ko then
            Hud.call(r.id, "drive", i, #order, speed(r.car), rows)
            if not r.finish then keepSeated(r, t) end
        end
    end
end

local function tick()
    local t = now()
    local dt = math.min(0.25, (t - lastTick) / 1000)
    lastTick = t
    local slow = t - slowTick >= 200
    if slow then slowTick = t end
    local people = {}
    for no = 1, Config.rooms do
        if rooms[no] and rooms[no].state ~= "grid" then
            for id, r in pairs(rooms[no].racers) do
                if not r.bot and not r.ko then
                    people[#people + 1] = { id = id, car = r.car, room = no }
                end
            end
        end
    end
    Bots.drive(dt, people)
    for id, r in pairs(solo) do
        follow(r, t)
        Drift.tick(id, dt, slow)
        if slow then Hud.call(id, "speed", speed(r.car)) keepSeated(r, t) end
    end
    for no = 1, Config.rooms do if rooms[no] then roomTick(rooms[no], t, dt, slow) end end
end
function Race.start() lastTick = now() createTimer(tick, 50, true) end
return Race
