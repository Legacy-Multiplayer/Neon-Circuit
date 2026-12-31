-- The city. The official IPL-Loader registers the models (resources/maps/neon.ide) and places them (neon.ipl), once for
-- every dimension.
-- This script only looks after the players: it holds them until the floor is there and catches anyone who falls.
local IPL = require("IPL")
local Map = require("maps.neon")
local City = {}
local SETTLE_MS, LIMIT_MS = 4000, 60000
local O = { x = Map.origin[1], y = Map.origin[2], z = Map.origin[3] }
local FILES = "resources/maps/" .. Map.name
local models, maps, standing = {}, {}, 0
local waiting, inside = {}, {}

function City.load(dimensions)
    local catalogue, problem = IPL.registerIDE(FILES .. ".ide", { assetPath = "maps/" .. Map.name,
        firstModelId = Map.models[1].id })
    assert(catalogue, problem)
    for i, definition in ipairs(catalogue.definitions) do models[i] = catalogue.models[definition.id] end
    for _, dimension in ipairs(dimensions) do
        local map
        map, problem = IPL.load(FILES .. ".ipl", { ide = catalogue, dimension = dimension })
        assert(map, problem)
        maps[#maps + 1] = map
        assert(map:spawn(function(_, ok, why)
            if not ok then return print("[Neon] Map in dimension " .. dimension .. " failed: " .. tostring(why)) end
            standing = standing + 1
            if standing == #dimensions then
                print("[Neon] Map ready: " .. #models .. " models in " .. standing .. " dimensions")
            end
        end))
    end
end
function City.ready() return #maps > 0 and standing == #maps end
City.maps = maps

function City.position(place)
    local p = assert(Map.places[place], "no place called " .. tostring(place))
    return O.x + p[1], O.y + p[2], O.z + (p[3] or 0) + 1.05
end

-- Freezes a spawned player until the models are in. whenReady(id) runs once.
function City.enter(id, place, whenReady)
    setPlayerControllable(id, false)
    setPlayerCoordinates(id, City.position(place))
    local t = getSystemTickCount()
    inside[id], waiting[id] = place, { place = place, loaded = 0, changed = t, limit = t + LIMIT_MS, done = whenReady }
end
function City.move(id, place)
    inside[id] = place
    setPlayerCoordinates(id, City.position(place))
end
function City.leave(id) waiting[id], inside[id] = nil, nil end

local function tick()
    local t = getSystemTickCount()
    for id, w in pairs(waiting) do
        local loaded = 0
        for _, model in ipairs(models) do
            if getPlayerCustomModelState(id, model) == MODEL.STATE_LOADED then
                loaded = loaded + 1
            end
        end
        if loaded > w.loaded then w.loaded, w.changed = loaded, t end
        -- the client's report is only a hint: also go on when nothing new arrives for a while, or at the time limit
        if City.ready() and (loaded == #models or (w.loaded > 0 and t - w.changed > SETTLE_MS) or t > w.limit) then
            waiting[id] = nil
            setPlayerCoordinates(id, City.position(w.place))
            setPlayerControllable(id, true)
            if w.done then w.done(id) end
        end
    end
    for id, place in pairs(inside) do
        local _, _, z = getPlayerCoordinates(id)
        if z and not waiting[id] and z < O.z - 6 then setPlayerCoordinates(id, City.position(place)) end
    end
end
function City.start() createTimer(tick, 500, true) end
function City.stop() for _, map in ipairs(maps) do map:destroy() end end
return City
