-- The main menu (M): rooms, the room you are in, rankings and daily tasks.
local Config, Hud, Race, Cars, Store, Profile = require("config"), require("ui.hud"), require("race.race"),
    require("garage.cars"), require("core.store"), require("core.profile")
local Menu = { VIEW = 22 }
local open, draft = {}, {}

local function js(id, name, ...) if open[id] then Hud.js(id, Menu.VIEW, name, ...) end end
local function choices(list)
    local out = {}
    for i, v in ipairs(list) do out[i] = type(v) == "table" and v[1] or v end
    return out
end

function Menu.refresh(id)
    if not open[id] then return end
    js(id, "rooms", Race.rooms())
    js(id, "room", Race.roomInfo(id))
    local d = draft[id]
    js(id, "draft", { d.mode, d.level, d.laps, d.cars, d.bots })
    local top, people = {}, {}
    for i, row in ipairs(Store.top(10)) do top[i] = { row.name, Hud.time(row.ms) } end
    for who in pairs(Race.present) do
        people[#people + 1] = { getPlayerName(who), Profile.level(who), Profile.title(who), Race.where(who) }
    end
    table.sort(people, function(a, b) return a[2] > b[2] end)
    js(id, "ranking", top, people)
    js(id, "tasks", Profile.tasks(id))
end
local function refreshAll() for id in pairs(open) do Menu.refresh(id) end end

function Menu.isOpen(id) return open[id] == true end
function Menu.open(id)
    if open[id] or Race.isRacing(id) then return end
    if Race.isSolo(id) then Race.quit(id) end
    Cars.closeGarage(id)
    open[id] = true
    draft[id] = draft[id] or { mode = 1, level = 2, laps = 2, cars = 2, bots = 1 }
    createWebView(id, Menu.VIEW, "asset://web/menu.html", 0, 0, 1, 1, true, 12)
    setWebViewFocus(id, Menu.VIEW, true, false, false)
    togglePlayerCursor(id, true)
    Hud.cover(id, Menu.VIEW)
    local o = Race.options
    js(id, "setup", getPlayerName(id), choices(o.mode), choices(o.level), choices(o.laps), choices(o.cars),
        choices(o.bots))
    Menu.refresh(id)
end
function Menu.close(id)
    if not open[id] then return end
    open[id] = nil
    setWebViewFocus(id, Menu.VIEW, false, false, true)
    togglePlayerCursor(id, false)
    destroyWebView(id, Menu.VIEW)
    Hud.cover(id, nil)
end
function Menu.leave(id) open[id], draft[id] = nil, nil end

function Menu.click(id, element)
    if not open[id] then return end
    element = tostring(element)
    if element == "close" then return Menu.close(id) end
    if element == "garage" then Menu.close(id) return Cars.openGarage(id) end
    if element == "drive" then Menu.close(id) return Race.solo(id) end
    local ok, why = true, nil
    if element == "quick" then ok, why = Race.quick(id)
    elseif element == "create" then ok, why = Race.create(id, draft[id])
    elseif element == "start" then ok, why = Race.begin(id)
    elseif element == "leave" then Race.leaveRoom(id)
    else
        local what, field, n = element:match("^(%a+)%-(%a*)%-?(%d+)$")
        n = math.tointeger(tonumber(n))
        if what == "join" then ok, why = Race.join(id, n)
        elseif what == "new" and Race.options[field] and Race.options[field][n] then draft[id][field] = n
        elseif what == "set" and Race.options[field] and Race.options[field][n] then ok, why = Race.set(id, field, n)
        else return end
    end
    if not ok and why then js(id, "problem", why) end
    Menu.refresh(id)
end
addEventHandler("onPlayerInterfaceClick", function(id, view, element)
    if view == Menu.VIEW then Menu.click(id, element) end
end)
Race.changed = refreshAll
Race.closeMenu, Race.openMenu = Menu.close, Menu.open
return Menu
