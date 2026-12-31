-- Money, level, garage ownership, upgrades and daily tasks of each player. Kept by name in the database
-- (core/store.lua).
local Shop, Store, Hud = require("garage.shop"), require("core.store"), require("ui.hud")
local Profile = { upgrades = { "engine", "tires", "brakes", "turbo" } }
local data, names = {}, {}
local TITLES = { "Rookie", "Street Racer", "Night Rider", "Drift Hunter", "City Legend", "Neon King" }

-- a new day starts at midnight, Philippine time
local function day() return math.floor(os.time() / 86400 + 8 / 24) end
local function level(xp) return math.floor(math.sqrt(xp / 250)) + 1 end
function Profile.today()
    local out, n, d = {}, #Shop.tasks, day()
    for i = 0, 2 do out[i + 1] = Shop.tasks[(d + i * 2) % n + 1] end
    return out
end
function Profile.get(id) return data[id] end
function Profile.level(id) return level(data[id].xp) end
function Profile.title(id) return TITLES[math.min(#TITLES, (Profile.level(id) - 1) // 4 + 1)] end

local function save(id)
    Store.saveStats(names[id], data[id])
end

function Profile.tasks(id)
    local p, tasks = data[id], {}
    for i, t in ipairs(Profile.today()) do
        tasks[i] = { t.text, math.min(p["t_" .. t.key] or 0, t.goal), t.goal, t.reward }
    end
    return tasks
end

function Profile.show(id)
    local p = data[id]
    if not p then return end
    setPlayerMoney(id, p.money)
    setPlayerScore(id, level(p.xp))
    local l, tasks = level(p.xp), Profile.tasks(id)
    local from, to = 250 * (l - 1) ^ 2, 250 * l ^ 2
    Hud.call(id, "profile", l, Profile.title(id), math.floor((p.xp - from) / (to - from) * 100), p.money, tasks)
end

local function say(id, text, color) Hud.toast(id, text, color or 0x5AFF96FF) end

function Profile.reward(id, money, xp, why)
    local p = data[id]
    if not p then return end
    local before = level(p.xp)
    p.money, p.xp = p.money + math.floor(money), p.xp + math.floor(xp or 0)
    if why then say(id, "+$" .. math.floor(money) .. "  " .. why) end
    for l = before + 1, level(p.xp) do
        p.money = p.money + l * Shop.levelUp
        say(id, "LEVEL " .. l .. "!  +$" .. l * Shop.levelUp .. "  (" .. Profile.title(id) .. ")", 0xFFC846FF)
        Hud.call(id, "levelUp", l)
    end
    save(id) Profile.show(id)
end

function Profile.task(id, key, amount)
    local p = data[id]
    if not p then return end
    for _, t in ipairs(Profile.today()) do
        if t.key == key then
            local k = "t_" .. key
            local before = p[k] or 0
            p[k] = before + math.floor(amount)
            if before < t.goal and p[k] >= t.goal then
                Profile.reward(id, t.reward, 100, "Daily task done: " .. t.text)
            else
                Profile.show(id)
            end
        end
    end
end

function Profile.join(id)
    names[id] = getPlayerName(id)
    local p = Store.stats(names[id])
    p.money, p.xp = p.money or Shop.startMoney, p.xp or 0
    data[id] = p
    local d = day()
    if p.day ~= d then
        p.streak = p.day == d - 1 and (p.streak or 0) + 1 or 1
        p.day = d
        for _, t in ipairs(Shop.tasks) do p["t_" .. t.key] = nil end
        Profile.reward(id, Shop.login * math.min(p.streak, 7), 20, "Login bonus, day " .. p.streak .. " in a row")
    end
    save(id) Profile.show(id)
end
function Profile.leave(id) if data[id] then save(id) data[id], names[id] = nil, nil end end

-- What has to be paid for one garage choice; 0 when it is free or already owned.
local function key(car, field, value)
    if field == "car" then return "o_car" .. value end
    if field == "paint" then return "o_paint" .. car .. "x" .. value end
    return "o_" .. field .. value
end
function Profile.price(id, car, field, value)
    local list = field == "car" and Shop.cars or Shop[field]
    if type(list) ~= "table" or not list[value] or data[id][key(car, field, value)] then return 0 end
    return list[value]
end
function Profile.pay(id, amount)
    if data[id].money < amount then return false end
    data[id].money = data[id].money - amount
    return true
end
function Profile.own(id, car, field, value) data[id][key(car, field, value)] = 1 save(id) end
function Profile.upgrade(id, car, name) return data[id] and data[id]["u_" .. name .. car] or 0 end
function Profile.buyUpgrade(id, car, name)
    local l = Profile.upgrade(id, car, name)
    local price = Shop.upgrades[name] and Shop.upgrades[name][l + 1]
    if not price then return false, "Already at the highest level." end
    if not Profile.pay(id, price) then return false, "You need $" .. price .. "." end
    data[id]["u_" .. name .. car] = l + 1
    save(id) Profile.task(id, "upgrade", 1) Profile.show(id)
    return true
end
return Profile
