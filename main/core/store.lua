-- Everything the server remembers, in one SQLite file (resources/data/neon.sqlite) through the official Addon-SQLite.
-- The data of people who are online is kept in memory, so the game never waits; what changed is written a moment later,
-- in one transaction.
local Store = {}
local ROOT = "data"
local db, ready = nil, false
local players, records = {}, {}         -- players[key] = { name, password, stat, car, saved = { stat, car }, online }
local newRecords = {}
local whenReady = {}
local writing, retryAt = false, 0

local SCHEMA = {
    [[CREATE TABLE IF NOT EXISTS players (key TEXT PRIMARY KEY, name TEXT NOT NULL, password TEXT)]],
    [[CREATE TABLE IF NOT EXISTS player_data (player TEXT NOT NULL REFERENCES players(key) ON DELETE CASCADE, kind TEXT NOT NULL, field TEXT NOT NULL, value INTEGER NOT NULL, PRIMARY KEY (player, kind, field))]],
    [[CREATE TABLE IF NOT EXISTS records (name TEXT PRIMARY KEY, ms INTEGER NOT NULL)]],
}
local function problem(what, text) print("[Neon] Database: " .. what .. ": " .. tostring(text)) end
local function keyOf(name) return name:lower() end
local function copy(t) local out = {} for k, v in pairs(t) do out[k] = v end return out end
local function whole(v) return math.tointeger(math.floor(v)) end

---------------------------------------------------------------- writing
-- Adds what changed for one player to the list; returns what to mark as saved afterwards.
local function changes(key, p, list)
    if p.new then
        list[#list + 1] = { sql = "INSERT INTO players (key, name, password) VALUES (?, ?, ?) ON CONFLICT(key) DO UPDATE SET name = excluded.name, password = excluded.password", parameters = table.pack(key, p.name, p.password) }
    end
    local kept = {}
    for _, kind in ipairs({ "stat", "car" }) do
        local rows, now, old = {}, p[kind], p.saved[kind]
        kept[kind] = copy(now)
        for field, value in pairs(now) do if old[field] ~= value then rows[#rows + 1] = { field, value } end end
        for from = 1, #rows, 40 do
            local marks, values = {}, {}
            for i = from, math.min(from + 39, #rows) do
                marks[#marks + 1] = "(?, ?, ?, ?)"
                for _, v in ipairs({ key, kind, rows[i][1], rows[i][2] }) do values[#values + 1] = v end
            end
            list[#list + 1] = { sql = "INSERT INTO player_data (player, kind, field, value) VALUES "
                .. table.concat(marks, ", ")
                .. " ON CONFLICT(player, kind, field) DO UPDATE SET value = excluded.value", parameters = values }
        end
        for field in pairs(old) do
            if now[field] == nil then
                list[#list + 1] = { sql = "DELETE FROM player_data WHERE player = ? AND kind = ? AND field = ?",
                    parameters = { key, kind, field } }
            end
        end
    end
    return kept
end

local function flush()
    if not ready or writing or getSystemTickCount() < retryAt then return end
    local list, done, laps = {}, {}, {}
    for key, p in pairs(players) do
        if p.loaded and (p.changed or p.new) and #list < 60 then
            local part = {}
            local kept = changes(key, p, part)
            if #list == 0 or #list + #part <= 120 then       -- one player's changes always go together
                for _, s in ipairs(part) do list[#list + 1] = s end
                done[#done + 1] = { p, kept, p.new, p.told }
                p.changed, p.new, p.told = nil, nil, nil
            end
        end
    end
    for name, ms in pairs(newRecords) do
        if #list >= 126 then break end
        list[#list + 1] = { sql = "INSERT INTO records (name, ms) VALUES (?, ?) ON CONFLICT(name) DO UPDATE SET ms = excluded.ms WHERE excluded.ms < records.ms", parameters = { name, ms } }
        laps[name], newRecords[name] = ms, nil
    end
    if #list > 0 then
        writing = true
        local function finished(ok, _, why)
            writing = false
            if not ok then
                problem("saving failed, trying again", why)
                retryAt = getSystemTickCount() + 2000
                for name, ms in pairs(laps) do newRecords[name] = math.min(newRecords[name] or ms, ms) end
            end
            for _, d in ipairs(done) do
                local p = d[1]
                if ok then p.saved = d[2] else p.changed, p.new = true, p.new or d[3] end
                if d[4] then d[4](ok) end
            end
        end
        local queued, why = transactionDatabase(db, list, finished)
        if not queued then finished(false, nil, why) end
    end
    for key, p in pairs(players) do
        if not p.online and p.loaded and not p.changed and not p.new and not writing then
            players[key] = nil
        end
    end
end

---------------------------------------------------------------- opening
local function failStart(why) problem("cannot start, nobody can log in", why) end
local function loadRecords(after)
    local ok, why = queryDatabase(db, "SELECT name, ms FROM records WHERE name > ? ORDER BY name LIMIT 500",
        { after }, function(good, rows, err)
        if not good then return failStart(err) end
        for _, row in ipairs(rows) do records[row.name] = row.ms end
        if #rows == 500 then return loadRecords(rows[500].name) end
        ready = true
        print("[Neon] Database ready")
        for _, fn in ipairs(whenReady) do fn() end
        whenReady = {}
    end)
    if not ok then failStart(why) end
end
function Store.start()
    if not doesDirectoryExist(ROOT) then createDirectory(ROOT) end
    local why
    db, why = openDatabase(ROOT .. "/neon.sqlite")
    if not db then return failStart(why) end
    local list = {}
    for i, sql in ipairs(SCHEMA) do list[i] = { sql = sql } end
    local ok, no = transactionDatabase(db, list, function(good, _, err)
        if good then
            loadRecords("")
        else
            failStart(err)
        end
    end)
    if not ok then return failStart(no) end
    createTimer(flush, 100, true)
end

---------------------------------------------------------------- players
-- Loads everything about a player; done(true) when it is in memory. Call Store.release when the player leaves.
function Store.prepare(name, done)
    if not ready then whenReady[#whenReady + 1] = function() Store.prepare(name, done) end return end
    local key = keyOf(name)
    local p = players[key]
    if p and p.loaded then p.online = true return done(true) end
    if p then p.online = true p.waiting[#p.waiting + 1] = done return end
    p = { name = name, stat = {}, car = {}, saved = { stat = {}, car = {} }, online = true, waiting = { done } }
    players[key] = p
    local function finish(ok, why)
        if not ok then problem("loading " .. name .. " failed", why) players[key] = nil end
        p.loaded = ok
        for _, fn in ipairs(p.waiting) do fn(ok) end
    end
    local function data(field)      -- in parts, because one answer has at most 1024 values
        local ok, why = queryDatabase(db,
            "SELECT kind || ':' || field AS id, value FROM player_data WHERE player = ? AND kind || ':' || field > ? ORDER BY id LIMIT 500", { key, field }, function(good, rows, err)
            if not good then return finish(false, err) end
            for _, row in ipairs(rows) do
                local kind, f = row.id:match("^(%a+):(.+)$")
                if p[kind] then p[kind][f], p.saved[kind][f] = row.value, row.value end
            end
            if #rows == 500 then return data(rows[500].id) end
            finish(true)
        end)
        if not ok then finish(false, why) end
    end
    local ok, why = queryDatabase(db, "SELECT name, password FROM players WHERE key = ? LIMIT 1", { key },
        function(good, rows, err)
        if not good then return finish(false, err) end
        if rows[1] then p.password = rows[1].password return data("") end
        finish(true)
    end)
    if not ok then finish(false, why) end
end
function Store.release(name) local p = players[keyOf(name)] if p then p.online = false end end

function Store.password(name) return players[keyOf(name)].password end
-- done(ok) comes when the account is really in the database.
function Store.setPassword(name, hash, done)
    local p = players[keyOf(name)]
    p.password, p.new, p.told = hash, true, done
end

local function put(name, kind, values)
    local p = players[keyOf(name)]
    if not p then return problem("not saved, " .. name .. " is not loaded", kind) end
    local now = {}
    for k, v in pairs(values) do now[k] = whole(v) end
    p[kind], p.changed = now, true
end
function Store.stats(name) return copy(players[keyOf(name)].stat) end
function Store.saveStats(name, values) put(name, "stat", values) end
function Store.loadCar(name) return copy(players[keyOf(name)].car) end
function Store.saveCar(name, design, fields)
    local values = {}
    for _, field in ipairs(fields) do values[field] = design[field] end
    put(name, "car", values)
end

---------------------------------------------------------------- lap records
function Store.records() return records end
-- Returns true for a personal best, and true again when it is also the track record.
function Store.lap(name, ms)
    local best = math.huge
    for _, v in pairs(records) do best = math.min(best, v) end
    if records[name] and records[name] <= ms then return false, false end
    records[name], newRecords[name] = ms, ms
    return true, ms < best
end
function Store.top(count)
    local list = {}
    for name, ms in pairs(records) do list[#list + 1] = { name = name, ms = ms } end
    table.sort(list, function(a, b) return a.ms < b.ms end)
    while #list > count do list[#list] = nil end
    return list
end
return Store
