-- Our own list of players (hold TAB). The page keeps the newest list, so it opens at once.
local Hud, Race, Cars, Store, Profile = require("ui.hud"), require("race.race"), require("garage.cars"),
    require("core.store"), require("core.profile")
local Board = {}
local last = {}

local function rows()
    local list, records = {}, Store.records()
    for id in pairs(Race.present) do
        local name = getPlayerName(id)
        local best = records[name]
        list[#list + 1] = { id, name, Profile.level(id), Profile.title(id), Cars.name(id), Race.where(id), best
            and Hud.time(best) or "-", getPlayerPing(id) or 0 }
    end
    table.sort(list, function(a, b) if a[3] ~= b[3] then return a[3] > b[3] end return a[1] < b[1] end)
    return list
end

local function tick()
    if next(Race.present) == nil then return end
    local call = "players(" .. Hud.quote(rows()) .. ")"
    for id in pairs(Race.present) do
        if last[id] ~= call then
            last[id] = call
            executeWebViewJS(id, Hud.VIEW, call)
        end
    end
end
function Board.join(id)
    Hud.call(id, "me", id)
    bindWebViewKey(id, Hud.VIEW, "TAB", "tab(true)", "tab(false)")
    tick()
end
function Board.leave(id) last[id] = nil end
function Board.start() createTimer(tick, 2000, true) end
return Board
