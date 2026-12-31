-- Neon Circuit: a night street race with a tuning garage. Settings are in main/config.lua.
local Config = require("config")
local City = require("core.city")
local Store, Cars, Race, Hud = require("core.store"), require("garage.cars"), require("race.race"), require("ui.hud")
local Profile, Drift = require("core.profile"), require("race.drift")
local Login, Menu = require("ui.login"), require("ui.menu")
local Tour, Radar, Board = require("ui.tour"), require("ui.radar"), require("ui.board")
local Voice = require("core.voice")
local ready, loaded, logged = {}, {}, {}

local function help(id)
    Hud.toast(id, "Hold TAB to see the players, the map and all keys.", 0xFFD21FFF)
end

addEventHandler("onMainScriptInit", function()
    math.randomseed(getSystemTickCount())
    local files = { "common.css", "common.js" }
    for _, page in ipairs({ "hud", "garage", "menu", "login" }) do
        for _, kind in ipairs({ ".html", ".css", ".js" }) do files[#files + 1] = page .. kind end
    end
    for _, file in ipairs(files) do
        assert(registerAsset("web/" .. file, false) > 0, "assets/web/" .. file .. " is missing")
    end
    Store.start()
    local copies = { Config.loginDimension }
    for no = 1, Config.rooms do copies[#copies + 1] = Config.roomDimension + no end
    City.load({ Config.dimension, table.unpack(copies) })
    City.start()
    setWorldTime(Config.hour)
    setWorldWeather(Config.weather)
    assert(setDimensionEnvironmentSettings(Config.dimension, Config.light), "bad light settings")
    for _, dimension in ipairs(copies) do assert(setDimensionEnvironmentSettings(dimension, Config.light)) end
    Race.start()
    Radar.start()
    Board.start()
    Voice.start()
    setScoreboardEnabled(-1, false)     -- ours is in ui/board.lua
end)
addEventHandler("onMainScriptExit", City.stop)

-- The game starts for a player when the city is there and the password was right, in any order.
local function arrive(id)
    if ready[id] or not loaded[id] or not logged[id] then return end
    ready[id] = true
    Tour.stop(id)
    setPlayerDimension(id, Config.dimension)
    City.move(id, "paddock")
    -- when the ground is there
    createTimer(function()
        if ready[id] and not Cars.inGarage(id) then setPlayerControllable(id, true) end
    end, 1500, false)
    Profile.join(id)
    if not Cars.join(id) then
        Hud.toast(id, "All parking places are taken; you can watch from the paddock.", 0xFFD21FFF)
    end
    Race.enter(id)
    Board.join(id)
    Voice.join(id)
    -- only now: a password may have a T in it
    for _, chat in ipairs({ VKEY_T, VKEY_F6 }) do toggleKey(id, chat, false) end
    help(id)
    Menu.open(id)
    local function key(name, action) bindKey(id, name, "down", function(p) if ready[p] then action(p) end end) end
    key("m", function(p) if Menu.isOpen(p) then Menu.close(p) else Menu.open(p) end end)
    key("g", function(p)
        if Race.isRacing(p) then return end
        if Race.isSolo(p) then Race.quit(p) end
        Menu.close(p)
        if Cars.inGarage(p) then Cars.closeGarage(p) else Cars.openGarage(p) end
    end)
    key("k", function(p) Race.solo(p) end)
    key("r", function(p) Race.reset(p) end)
    local asked = 0
    key("l", function(p)
        if Race.isSolo(p) then return Race.quit(p) end
        if not Race.isRacing(p) then
            if Race.room(p) then Race.quit(p) Hud.toast(p, "You left the room.", 0xFFD21FFF) end
            return
        end
        if getSystemTickCount() - asked < 3000 then asked = 0 return Race.quit(p) end
        asked = getSystemTickCount()
        Hud.toast(p, "Press L again to leave the race.", 0xFFD21FFF)
    end)
    key("n", function(p) Drift.turbo(p) end)
end

-- Everything the game itself draws is off: chat, radar, health, money and so on. Our own pages take their place.
local function bare(id)
    togglePlayerHud(id, { [HUD_RADAR] = false, [HUD_HEALTH] = false, [HUD_ARMOUR] = false, [HUD_WEAPON] = false,
        [HUD_AMMO] = false, [HUD_MONEY] = false, [HUD_WANTED] = false, [HUD_CROSSHAIR] = false, [HUD_CHAT] = false })
end
addEventHandler("onPlayerText", function() return false end)

addEventHandler("onPlayerConnect", function(id)
    if isPlayerNPC(id) then return end
    bare(id)
    local x, y, z = City.position("paddock")
    setPlayerSpawnData(id, Config.skin, x, y, z, 0, 0, 0, 0, 0, 0, 0)
    setPlayerDimension(id, Config.dimension)
    spawnPlayer(id)
end)

addEventHandler("onPlayerSpawn", function(id)
    if isPlayerNPC(id) then return end
    setPlayerTime(id, Config.hour, 0)
    setPlayerWeather(id, Config.weather)
    resetPlayerCamera(id)
    if ready[id] then return City.move(id, "paddock") end
    if Login.waiting(id) or logged[id] then return end
    Hud.open(id)
    bare(id)
    if not Login.open(id, function(who)
        logged[who] = true
        if not loaded[who] then Hud.call(who, "lobby", "Loading the city...") end
        arrive(who)
    end) then return end
    -- until the password is right the player waits in another dimension while the camera flies over the track
    City.enter(id, "west", function(who)
        loaded[who] = true
        setPlayerControllable(who, false)
        Login.page(who, "reveal")
        arrive(who)
    end)
    setPlayerDimension(id, Config.loginDimension)
    Tour.start(id, function(who) Login.page(who, "dip") end)
end)

addEventHandler("onPlayerDisconnect", function(id)
    City.leave(id)
    Race.leave(id)
    Cars.leave(id)
    Profile.leave(id)
    Menu.leave(id)
    Login.leave(id)
    Tour.leave(id)
    Radar.leave(id)
    Board.leave(id)
    Hud.leave(id)
    ready[id], loaded[id], logged[id] = nil, nil, nil
end)

local function command(name, action, aliases)
    registerCommand(name, function(id, params)
        if not ready[id] then return Hud.toast(id, "Log in first and wait for the city to load.", 0xFFFFFFFF) end
        action(id, params)
    end, aliases)
end
command("race", function(id) Menu.open(id) end)
command("menu", function(id) Menu.open(id) end)
command("leave", function(id) Race.quit(id) end)
command("reset", function(id) Race.reset(id) end)
command("help", help)
command("drive", function(id) Race.solo(id) end)
command("turbo", function(id) Drift.turbo(id) end)
command("garage", function(id)
    if Race.isRacing(id) then return Hud.toast(id, "Not during a race. Press L to leave it first.", 0xFFD21FFF) end
    if Race.isSolo(id) then Race.quit(id) end
    Menu.close(id)
    Cars.openGarage(id)
end)
command("top", function(id)
    local list = Store.top(5)
    if #list == 0 then return Hud.toast(id, "No lap records yet. Be the first!", 0xFFFFFFFF) end
    for i, row in ipairs(list) do Hud.toast(id, i .. ". " .. row.name .. "  " .. Hud.time(row.ms), 0xFFC846FF) end
end)
