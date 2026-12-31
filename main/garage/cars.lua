-- Every player's own car: building it, parking it, and the garage screen.
local Config, Parts, Store, Hud = require("config"), require("garage.parts"), require("core.store"), require("ui.hud")
local Profile, Shop = require("core.profile"), require("garage.shop")
local Track = require("maps.neon_race")
local Cars = { VIEW = 21 }
local design, vehicle, lights, slot, open = {}, {}, {}, {}, {}
local trying, flames = {}, {}      -- trying: a look the player has not paid for yet

local function removeLights(id)
    for _, light in ipairs(lights[id] or {}) do if doesWorldLightExist(light) then destroyWorldLight(light) end end
    lights[id] = nil
end

-- Puts the chosen look and tuning on a vehicle. Also used for the bots. up: the upgrade levels.
function Cars.dress(car, d, up)
    up = up or {}
    setVehicleColor(car, Parts.colors[d.color1][1], Parts.colors[d.color2][1])
    if d.paint > 1 then setVehiclePaintjob(car, d.paint - 2) end
    local size = Parts.sizes[d.size]
    if d.size > 1 then
        for _, wheel in ipairs({ VEHICLE_COMPONENT_WHEEL_FRONT_LEFT, VEHICLE_COMPONENT_WHEEL_FRONT_RIGHT,
            VEHICLE_COMPONENT_WHEEL_REAR_LEFT, VEHICLE_COMPONENT_WHEEL_REAR_RIGHT }) do
            setVehicleComponentScale(car, wheel, size[2], size[3], size[3])
        end
    end
    for i = 2, #Parts.bodies[d.body] do
        local name = Parts.bodies[d.body][i]
        if doesVehicleComponentExist(car, name) then setVehicleComponentVisible(car, name, false) end
    end
    local handling = { brake = Parts.brakes[(up.brakes or 0) + 1], steering = Parts.steering[d.steer] }
    for key, value in pairs(Parts.setups[d.setup][2]) do handling[key] = value end
    handling.traction = handling.traction + 0.035 * (up.tires or 0)
    setVehicleHandling(car, handling)
end

-- Turbo flames behind the car.
function Cars.flame(id, ms)
    local old = flames[id]
    if old and isValidEffect(old) then destroyEffect(old) end
    local car = vehicle[id]
    local x, y, z = getVehicleCoordinates(car)
    local fx = createEffect(FX_NITRO, x, y, z, getVehicleDimension(car), 0)
    if not isValidEffect(fx) then return end
    flames[id] = fx
    attachEffectToVehicle(fx, car, 0, -2.3, -0.2)
    playEffect(fx, math.floor(ms))
end

function Cars.neon(car, d)
    local color, made = Parts.neons[d.neon][1], {}
    if color == 0 then return made end
    for _, y in ipairs({ 1.3, -1.3 }) do
        local x0, y0, z0 = getVehicleCoordinates(car)
        local light = createWorldLight(LIGHT_POINT, x0, y0, z0, color, 5, Config.dimension, 0)
        if doesWorldLightExist(light) then
            attachWorldLightToVehicle(light, car, 0, y, -0.45)
            made[#made + 1] = light
        end
    end
    return made
end

function Cars.vehicle(id) return vehicle[id] end
function Cars.design(id) return design[id] end
function Cars.inGarage(id) return open[id] == true end

function Cars.remove(id)
    removeLights(id)
    if flames[id] and isValidEffect(flames[id]) then destroyEffect(flames[id]) end
    flames[id] = nil
    if vehicle[id] and isVehicleValid(vehicle[id]) then removeVehicle(vehicle[id]) end
    vehicle[id] = nil
end

-- (Re)builds the car where it stands, or on the player's parking place. A new car is simpler and safer than taking old
-- parts off one by one.
function Cars.build(id, atSlot)
    local place = Track.slots[slot[id]]
    local x, y, z, h = place.x, place.y, place.z + 0.7, place.h
    local seated = false
    if vehicle[id] and isVehicleValid(vehicle[id]) then
        seated = isPlayerInVehicle(id, vehicle[id])
        if not atSlot then
            x, y, z = getVehicleCoordinates(vehicle[id])
            h = getVehicleRotation(vehicle[id])
            z = z + 0.1
        end
    end
    if seated then removePlayerVehicle(id) end
    Cars.remove(id)
    local d = trying[id] and trying[id].design or design[id]
    local car = spawnVehicle(Parts.cars[d.car].id, x, y, z, h, 1, 1, -1)
    if not isVehicleValid(car) then print("[Neon] Could not create a car for player " .. id) return nil end
    vehicle[id] = car
    setVehicleDimension(car, Config.dimension)
    setVehicleIndestructible(car, true)
    setVehiclePlate(car, "NEON " .. id)
    local up = {}
    for _, name in ipairs(Profile.upgrades) do up[name] = Profile.upgrade(id, d.car, name) end
    Cars.dress(car, d, up)
    lights[id] = Cars.neon(car, d)
    if seated then setPlayerVehicle(id, car, 0) end
    return car
end

function Cars.name(id) return design[id] and Parts.cars[design[id].car].name or "" end

-- Takes the player and the car to another dimension (a race room, or back to the city). Its lights go along.
function Cars.moveTo(id, dimension)
    if isPlayerInAnyVehicle(id) then removePlayerVehicle(id) end
    if vehicle[id] and isVehicleValid(vehicle[id]) then setVehicleDimension(vehicle[id], dimension) end
    setPlayerDimension(id, dimension)
end

function Cars.join(id)
    local used = {}
    for _, s in pairs(slot) do used[s] = true end
    for s = 1, #Track.slots do if not used[s] then slot[id] = s break end end
    if not slot[id] then return false end
    design[id] = Parts.clean(Store.loadCar(getPlayerName(id)))
    for _, field in ipairs(Parts.fields) do                  -- only what is really owned
        if Profile.price(id, design[id].car, field, design[id][field]) > 0 then design[id][field] = 1 end
    end
    design[id] = Parts.clean(design[id])
    return Cars.build(id, true) ~= nil
end

function Cars.leave(id)
    Cars.remove(id)
    design[id], slot[id], open[id], trying[id] = nil, nil, nil, nil
end

-- Parks the car and puts its owner beside it.
function Cars.park(id)
    local place, car = Track.slots[slot[id]], vehicle[id]
    Cars.moveTo(id, Config.dimension)
    if car and isVehicleValid(car) then
        setVehicleFrozen(car, false)
        setVehicleVelocity(car, 0, 0, 0)
        setVehicleCoordinates(car, place.x, place.y, place.z + 0.7)
        setVehicleRotation(car, place.h)
        repairVehicle(car)
    end
    setPlayerCoordinates(id, place.x, place.y - 5, place.z + 1.05)
end

---------------------------------------------------------------- garage screen
local PRICED = { "car", "paint", "size", "body", "neon" }
local function show(id, note)
    local try = trying[id]
    local d, chosen, prices, ups = try and try.design or design[id], {}, {}, {}
    for i, field in ipairs(Parts.fields) do chosen[i] = d[field] end
    for i, field in ipairs(PRICED) do
        prices[i] = {}
        for v = 1, Parts.limit[field] do prices[i][v] = Profile.price(id, d.car, field, v) end
    end
    for i, name in ipairs(Profile.upgrades) do
        local l = Profile.upgrade(id, design[id].car, name)
        ups[i] = { l, Shop.upgrades[name][l + 1] or 0 }
    end
    executeWebViewJS(id, Cars.VIEW, "show(" .. Hud.quote(chosen) .. "," .. Hud.quote(prices) .. "," .. Hud.quote(ups)
        .. "," .. Profile.get(id).money .. "," .. (try and try.price or 0) .. "," .. Hud.quote(note or "") .. ")")
end

local function lists()
    local cars, colors, neons, setups, sizes, bodies = {}, {}, {}, {}, {}, {}
    for i, c in ipairs(Parts.cars) do cars[i] = { c.name, c.paintjobs ~= nil } end
    for i, c in ipairs(Parts.colors) do colors[i] = c[2] end
    for i, n in ipairs(Parts.neons) do neons[i] = n[3] end
    for i, s in ipairs(Parts.setups) do setups[i] = s[1] end
    for i, v in ipairs(Parts.sizes) do sizes[i] = v[1] end
    for i, v in ipairs(Parts.bodies) do bodies[i] = v[1] end
    return Hud.quote(cars) .. "," .. Hud.quote(colors) .. "," .. Hud.quote(neons) .. "," .. Hud.quote(setups) .. ","
        .. Hud.quote(sizes) .. "," .. Hud.quote(bodies)
end

local function look(id)
    setPlayerCameraController(id, { mode = CAMERA_CONTROLLER_ORBIT, entityType = CAMERA_ENTITY_VEHICLE,
        entityId = vehicle[id], distance = 6.5, yaw = 40, pitch = 14, orbitSpeed = 14, targetX = 0, targetY = 0,
        targetZ = 0.2, smoothness = 6, collision = true })
end

function Cars.openGarage(id)
    if open[id] or not vehicle[id] then return end
    open[id] = true
    if isPlayerInAnyVehicle(id) then removePlayerVehicle(id) end
    Cars.park(id)
    setPlayerControllable(id, false)
    look(id)
    if isPlayerNPC(id) then return end
    createWebView(id, Cars.VIEW, "asset://web/garage.html", 0, 0, 1, 1, true, 10)
    setWebViewFocus(id, Cars.VIEW, true, false, false)
    togglePlayerCursor(id, true)
    Hud.cover(id, Cars.VIEW)
    executeWebViewJS(id, Cars.VIEW, "setup(" .. lists() .. ")")
    show(id)
end

function Cars.closeGarage(id)
    if not open[id] then return end
    open[id] = nil
    if trying[id] then trying[id] = nil Cars.build(id, true) end
    Store.saveCar(getPlayerName(id), design[id], Parts.fields)
    resetPlayerCameraController(id)
    resetPlayerCamera(id)
    setPlayerControllable(id, true)
    if isPlayerNPC(id) then return end
    setWebViewFocus(id, Cars.VIEW, false, false, true)
    togglePlayerCursor(id, false)
    destroyWebView(id, Cars.VIEW)
    Hud.cover(id, nil)
end

-- A click arrives as the button's id, for example "neon-4". Only known fields and numbers inside the limits change
-- anything.
function Cars.click(id, element)
    if not open[id] then return end
    if element == "close" then return Cars.closeGarage(id) end
    if element == "buy" then
        local try = trying[id]
        if not try then return end
        local price = Profile.price(id, try.design.car, try.field, try.design[try.field])
        if not Profile.pay(id, price) then return show(id, "Not enough money. Race, drift or do the daily tasks!") end
        Profile.own(id, try.design.car, try.field, try.design[try.field])
        design[id], trying[id] = try.design, nil
        Store.saveCar(getPlayerName(id), design[id], Parts.fields)
        Profile.show(id)
        return show(id, "Bought!")
    end
    local upgrade = tostring(element):match("^up%-(%a+)$")
    if upgrade then
        if not Shop.upgrades[upgrade] then return end
        trying[id] = nil
        local ok, why = Profile.buyUpgrade(id, design[id].car, upgrade)
        if Cars.build(id, true) then look(id) end
        return show(id, ok and "Upgrade fitted!" or why)
    end
    local field, value = tostring(element):match("^(%w+)%-(%d+)$")
    value = math.tointeger(tonumber(value))
    if not field or not Parts.limit[field] or value < 1 or value > Parts.limit[field] then return end
    local wanted = {}
    for k, v in pairs(design[id]) do wanted[k] = v end
    wanted[field] = value
    if field == "car" then wanted.paint = 1 end        -- a paintjob belongs to one car
    wanted = Parts.clean(wanted)
    local price = Profile.price(id, wanted.car, field, wanted[field])
    if price > 0 then
        trying[id] = { design = wanted, field = field, price = price }
    else
        design[id], trying[id] = wanted, nil
    end
    if Cars.build(id, true) then look(id) end
    show(id)
end

addEventHandler("onPlayerInterfaceClick", function(id, view, element)
    if view == Cars.VIEW then Cars.click(id, element) end
end)
return Cars
